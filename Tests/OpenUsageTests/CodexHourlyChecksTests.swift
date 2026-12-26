import XCTest
import os
@testable import OpenUsage

/// The reset-credit list and the renewal date are asked for at most once an hour in the background; the
/// limits are still read on every refresh.
@MainActor
final class CodexHourlyChecksTests: XCTestCase {
    nonisolated private static let start = OpenUsageISO8601.date(from: "2026-12-26T12:00:00.000Z")!

    private struct Server: Sendable {
        var plan = "pro"
        var usageCount: Int? = 1
        var credits = 1
        var creditExpiry = start.addingTimeInterval(86_400)
        var renewsAt = start.addingTimeInterval(20 * 86_400)
        var extrasStatus = 200
        var gate: Gate?
    }

    /// Holds answers back until opened, to finish requests out of order.
    private final class Gate: Sendable {
        private let state = OSAllocatedUnfairLock(initialState: (open: false, waiting: 0))
        var waiting: Int { state.withLock { $0.waiting } }
        func open() { state.withLock { $0.open = true } }
        func wait() async throws {
            state.withLock { $0.waiting += 1 }
            while !state.withLock({ $0.open }) { try await Task.sleep(for: .milliseconds(1)) }
        }
    }

    private let clock = TestClock(start)
    private let server = OSAllocatedUnfairLock(initialState: Server())
    private let files = FakeFiles(["/codex/auth.json": auth(token: "token-a")])
    private lazy var http = RoutingHTTPClient { [server] request in
        let state = server.withLock { $0 }
        if request.url != CodexUsageClient.usageURL { try await state.gate?.wait() }
        switch request.url {
        case CodexUsageClient.usageURL:
            let count = state.usageCount.map { #","rate_limit_reset_credits":{"available_count":\#($0)}"# } ?? ""
            return Self.json(#"{"plan_type":"\#(state.plan)","rate_limit":{"primary_window":{"used_percent":40,"reset_at":1800000000,"limit_window_seconds":18000}}\#(count)}"#)
        case CodexUsageClient.resetCreditsURL:
            let expiry = OpenUsageISO8601.string(from: state.creditExpiry)
            let credits = Array(repeating: #"{"id":"credit-1","status":"available","expires_at":"\#(expiry)"}"#, count: state.credits).joined(separator: ",")
            return Self.json(#"{"available_count":\#(state.credits),"credits":[\#(credits)]}"#, status: state.extrasStatus)
        case CodexUsageClient.consumeResetCreditURL:
            server.withLock { $0.usageCount = 0; $0.credits = 0 }
            return Self.json(#"{"code":"reset"}"#)
        case CodexUsageClient.accountCheckURL:
            let renewsAt = OpenUsageISO8601.string(from: state.renewsAt)
            return Self.json(#"{"accounts":{"default":{"entitlement":{"has_active_subscription":true,"renews_at":"\#(renewsAt)"}}}}"#,
                             status: state.extrasStatus)
        default:
            return HTTPResponse(statusCode: 404, headers: [:], body: Data())
        }
    }
    private lazy var provider = CodexProvider(
        authStore: CodexAuthStore(environment: FakeEnvironment(), files: files, keychain: FakeKeychain(),
                                  configDir: "/codex", now: { [clock] in clock.now }),
        usageClient: CodexUsageClient(http: http),
        logUsageScanner: CodexLogFixture.scanner(home: nil),
        piUsageScanner: CodexLogFixture.noPi(),
        now: { [clock] in clock.now },
        pricing: { TestPricing.bundled }
    )

    func testBackgroundRefreshesAskForTheExtrasHourly() async {
        var snapshots: [ProviderSnapshot] = []
        for _ in 0..<36 {
            snapshots.append(await provider.refresh())
            advance(minutes: 5)
        }

        XCTAssertEqual(requests(CodexUsageClient.usageURL), 36)
        XCTAssertEqual(requests(CodexUsageClient.resetCreditsURL), 3)
        XCTAssertEqual(requests(CodexUsageClient.accountCheckURL), 3)
        XCTAssertEqual(Set(snapshots.map(\.lines)).count, 1)
        XCTAssertEqual(Set(snapshots.map(\.renewal)), [SubscriptionRenewal(date: Self.start.addingTimeInterval(20 * 86_400), status: .renews)])
    }

    func testManualRefreshAlwaysAsks() async {
        _ = await provider.refresh()
        server.withLock { $0.renewsAt = Self.start.addingTimeInterval(9 * 86_400) }
        let manual = await ProviderRefreshContext.$isManual.withValue(true) { await provider.refresh() }

        assertExtras(2)
        XCTAssertEqual(manual.renewal?.date, Self.start.addingTimeInterval(9 * 86_400))
    }

    func testClaimShowsTheNewCountAtOnce() async throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "CodexHourlyChecks.\(UUID().uuidString)"))
        let store = WidgetDataStore(
            registry: WidgetRegistry.from([provider]), providers: [provider],
            cache: ProviderSnapshotCache(userDefaults: defaults, now: { [clock] in clock.now }), defaults: defaults,
            now: { [clock] in clock.now }
        )
        await store.refreshAll()
        XCTAssertEqual(expiries(try XCTUnwrap(store.snapshots["codex"]))?.count, 1)

        let outcome = await CodexResetClaimService(
            authStore: provider.authStore, usageClient: provider.usageClient,
            refreshAfterClaim: { await ResetClaimRefresh.run(dataStore: store, providerID: "codex", tag: "codex") }
        ).claim(creditExpiringAt: Self.start.addingTimeInterval(86_400), redeemRequestID: "claim-1")

        XCTAssertEqual(outcome, .success)
        XCTAssertEqual(expiries(try XCTUnwrap(store.snapshots["codex"]))?.count, 0)
    }

    func testFailedManualRefreshLeavesNothingHeld() async {
        _ = await provider.refresh()
        server.withLock { $0.extrasStatus = 500 }
        _ = await ProviderRefreshContext.$isManual.withValue(true) { await provider.refresh() }
        server.withLock { $0.extrasStatus = 200 }
        _ = await provider.refresh()

        assertExtras(3)
    }

    func testCreditListBehindTheUsageAnswerIsNotHeld() async {
        server.withLock { $0.usageCount = 0 }
        _ = await provider.refresh()
        server.withLock { $0.credits = 0 }
        let snapshot = await provider.refresh()

        XCTAssertEqual(requests(CodexUsageClient.resetCreditsURL), 2)
        XCTAssertEqual(expiries(snapshot)?.count, 0)
    }

    func testChangedCountInTheUsageAnswerRefetchesTheCredits() async {
        _ = await provider.refresh()
        server.withLock { $0.usageCount = 2; $0.credits = 2 }
        let snapshot = await provider.refresh()

        XCTAssertEqual(requests(CodexUsageClient.resetCreditsURL), 2)
        XCTAssertEqual(requests(CodexUsageClient.accountCheckURL), 1)
        XCTAssertEqual(expiries(snapshot)?.count, 2)
    }

    func testUsageAnswerWithoutACountAsksEveryTime() async {
        server.withLock { $0.usageCount = nil }
        _ = await provider.refresh()
        _ = await provider.refresh()

        XCTAssertEqual(requests(CodexUsageClient.resetCreditsURL), 2)
    }

    func testPassedExpiryAndPassedRenewalAreNotHeld() async {
        server.withLock {
            $0.creditExpiry = Self.start.addingTimeInterval(60)
            $0.renewsAt = Self.start.addingTimeInterval(60)
        }
        _ = await provider.refresh()
        advance(minutes: 5)
        _ = await provider.refresh()

        assertExtras(2)
    }

    func testBothExtrasAreAskedTogether() async throws {
        let gate = Gate()
        server.withLock { $0.gate = gate }
        let refresh = Task { await provider.refresh() }
        try await waitUntil { gate.waiting == 2 }
        gate.open()

        let first = await refresh.value
        let held = await provider.refresh()
        assertExtras(1)
        XCTAssertEqual(held.lines, first.lines)
        XCTAssertEqual(held.renewal, first.renewal)
    }

    func testLateAnswerFromAnOlderRefreshIsNotHeld() async throws {
        let gate = Gate()
        server.withLock { $0.gate = gate }
        let older = Task { await provider.refresh() }
        try await waitUntil { gate.waiting == 2 }
        let newDate = Self.start.addingTimeInterval(9 * 86_400)
        server.withLock { $0.gate = nil; $0.renewsAt = newDate; $0.creditExpiry = newDate }
        _ = await provider.refresh()
        gate.open()
        _ = await older.value

        let snapshot = await provider.refresh()
        assertExtras(2)
        XCTAssertEqual(snapshot.renewal?.date, newDate)
        XCTAssertEqual(expiries(snapshot), [newDate])
    }

    func testPlanChangeRefetchesTheRenewal() async {
        _ = await provider.refresh()
        server.withLock { $0.plan = "plus" }
        _ = await provider.refresh()

        XCTAssertEqual(requests(CodexUsageClient.accountCheckURL), 2)
        XCTAssertEqual(requests(CodexUsageClient.resetCreditsURL), 1)
    }

    func testAnotherLoginNeverSeesTheHeldAnswers() async {
        _ = await provider.refresh()
        files.files["/codex/auth.json"] = Self.auth(token: "token-b")
        _ = await provider.refresh()

        assertExtras(2)
        XCTAssertEqual(http.requests.last?.headers["Authorization"], "Bearer token-b")
    }

    func testFailedExtrasAreRetriedOnTheNextRefresh() async {
        server.withLock { $0.extrasStatus = 500 }
        let failed = await provider.refresh()
        server.withLock { $0.extrasStatus = 200 }
        let recovered = await provider.refresh()

        assertExtras(2)
        XCTAssertNil(failed.renewal)
        XCTAssertNotNil(recovered.renewal)
        XCTAssertEqual(expiries(recovered)?.count, 1)
    }

    func testClockMovedBackDoesNotStretchTheHour() async {
        _ = await provider.refresh()
        clock.set(Self.start.addingTimeInterval(-86_400))
        _ = await provider.refresh()

        assertExtras(2)
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<5_000 where !condition() { try await Task.sleep(for: .milliseconds(1)) }
        XCTAssertTrue(condition())
    }

    private func assertExtras(_ count: Int, line: UInt = #line) {
        XCTAssertEqual(requests(CodexUsageClient.resetCreditsURL), count, line: line)
        XCTAssertEqual(requests(CodexUsageClient.accountCheckURL), count, line: line)
    }

    private func requests(_ url: URL) -> Int { http.requests.count { $0.url == url } }

    private func advance(minutes: Double) { clock.set(clock.now.addingTimeInterval(minutes * 60)) }

    private func expiries(_ snapshot: ProviderSnapshot) -> [Date]? {
        guard case .values(_, _, _, let expiries, _, _) = snapshot.line(label: "Rate Limit Resets") else { return nil }
        return expiries
    }

    nonisolated private static func auth(token: String) -> String {
        #"{"tokens":{"access_token":"\#(token)","account_id":"acct"}}"#
    }

    nonisolated private static func json(_ body: String, status: Int = 200) -> HTTPResponse {
        HTTPResponse(statusCode: status, headers: [:], body: Data(body.utf8))
    }
}
