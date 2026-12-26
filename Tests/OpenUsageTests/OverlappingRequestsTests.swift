import XCTest
@testable import OpenUsage

/// Requests that don't need each other's answer are in flight together, so slow ones don't add up. Ones that
/// depend on an earlier answer, or on its token, still wait for it.
@MainActor
final class OverlappingRequestsTests: XCTestCase {
    private nonisolated static let now = Date(timeIntervalSince1970: 1_800_000_000)
    private nonisolated static let credits = URL(string: OpenRouterUsageClient.creditsURL)!
    private nonisolated static let key = URL(string: OpenRouterUsageClient.keyURL)!

    private nonisolated static let cursorUsage = #"{"enabled":true,"planUsage":{"limit":40000,"remaining":32000,"totalPercentUsed":20,"autoPercentUsed":5,"apiPercentUsed":6}}"#
    private nonisolated static let codexUsage = #"{"plan_type":"pro","rate_limit":{"primary_window":{"used_percent":42,"limit_window_seconds":18000}}}"#

    func testOpenRouterAsksBothEndpointsTogether() async {
        let http = MeetingClient([[Self.credits, Self.key]], [
            Self.credits: .ok(#"{"data":{"total_credits":100,"total_usage":40}}"#),
            Self.key: .ok(#"{"data":{"is_free_tier":false,"usage_daily":1}}"#)
        ])
        let snapshot = await openRouter(http).refresh()
        http.assertMet()
        XCTAssertEqual(snapshot.line(label: "Balance") != nil, true)
        XCTAssertEqual(snapshot.line(label: "Today") != nil, true)
    }

    /// Which answer arrives first must not decide which error is shown.
    func testOpenRouterErrorDoesNotDependOnTheAnswerOrder() async {
        for slow in [Self.credits, Self.key] {
            let http = MeetingClient([], [Self.credits: .status(500), Self.key: .status(502)], slow: slow)
            let snapshot = await openRouter(http).refresh()
            XCTAssertEqual(snapshot.lines, ProviderSnapshot.error(
                provider: snapshotProvider, error: OpenRouterUsageError.requestFailed(500)
            ).lines)
        }
    }

    func testZAIAsksForQuotaAndPlanTogether() async {
        let http = MeetingClient([[ZAIUsageClient.quotaURL, ZAIUsageClient.subscriptionURL]], [
            ZAIUsageClient.quotaURL: .ok(#"{"success":true,"data":{"limits":[{"type":"TOKENS_LIMIT","unit":3,"number":5,"percentage":42}]}}"#)
        ])
        let snapshot = await ZAIProvider(
            authStore: ZAIAuthStore(files: FakeFiles(), environment: FakeEnvironment(["ZAI_API_KEY": "key"])),
            usageClient: ZAIUsageClient(http: http), now: { Self.now }
        ).refresh()
        http.assertMet()
        XCTAssertNotNil(snapshot.line(label: "Session"))
    }

    func testOllamaAsksForBalanceAndPlanTogether() async {
        let http = MeetingClient(count: 2)
        _ = await OllamaProvider(
            authStore: OllamaAuthStore(files: FakeFiles([OllamaAuthStore.keyPath: testPrivateKeyPEM])),
            usageClient: OllamaUsageClient(http: http, now: { Self.now }), now: { Self.now }
        ).refresh()
        http.assertMet()
    }

    func testCodexAsksForItsExtrasTogetherWithTheRenewedToken() async {
        let extras: Set = [CodexUsageClient.resetCreditsURL, CodexUsageClient.accountCheckURL]
        let http = MeetingClient([extras], [
            CodexUsageClient.refreshURL: .ok(#"{"access_token":"new"}"#),
            CodexUsageClient.usageURL: .ok(Self.codexUsage)
        ], rejecting: "Bearer old", at: CodexUsageClient.usageURL)
        let snapshot = await codex(http).refresh()
        http.assertMet()
        XCTAssertNotNil(snapshot.line(label: "Session"))
        XCTAssertEqual(
            http.requests.prefix(3).map(\.url),
            [CodexUsageClient.usageURL, CodexUsageClient.refreshURL, CodexUsageClient.usageURL]
        )
        for request in http.requests where extras.contains(request.url) {
            XCTAssertEqual(request.headers["Authorization"], "Bearer new")
        }
        XCTAssertEqual(http.requests.count, 5)
    }

    func testCodexAsksForNoExtrasWhenUsageFails() async {
        for status in [429, 500] {
            let http = MeetingClient([], [CodexUsageClient.usageURL: .status(status)])
            let snapshot = await codex(http).refresh()
            XCTAssertEqual(http.requests.map(\.url), [CodexUsageClient.usageURL])
            XCTAssertTrue(snapshot.lines.contains(where: \.isError))
        }
    }

    func testCursorAsksForItsExtrasTogether() async {
        for isMerged in [false, true] {
            let extras: Set = isMerged
                ? [CursorUsageClient.complatCreditBalanceURL, CursorUsageClient.usageStatusURL, CursorUsageClient.usageEventsURL]
                : [CursorUsageClient.creditsURL, CursorUsageClient.stripeURL, CursorUsageClient.grokBotUsageURL,
                   CursorUsageClient.usageEventsURL]
            let http = MeetingClient([extras], [
                CursorUsageClient.usageURL: .ok(Self.cursorUsage),
                CursorUsageClient.planURL: .ok(#"{"isMerged":\#(isMerged),"planInfo":{"planName":"Pro"}}"#),
                CursorUsageClient.creditsURL: .ok(#"{"hasCreditGrants":true,"totalCents":1000,"usedCents":100}"#),
                CursorUsageClient.complatCreditBalanceURL: .ok(#"{"usdRemainingCents":500}"#)
            ])
            let snapshot = await cursor(http).refresh()
            http.assertMet()
            XCTAssertEqual(http.requests.prefix(2).map(\.url), [CursorUsageClient.usageURL, CursorUsageClient.planURL])
            XCTAssertNotNil(snapshot.line(label: "Credits"))
        }
    }

    func testCursorAsksForNoExtrasWhenThereIsNoPlan() async {
        let http = MeetingClient([], [
            CursorUsageClient.usageURL: .ok(#"{"enabled":false}"#),
            CursorUsageClient.planURL: .ok(#"{"planInfo":{"planName":"Pro"}}"#)
        ])
        let snapshot = await cursor(http).refresh()
        XCTAssertEqual(http.requests.map(\.url), [CursorUsageClient.usageURL, CursorUsageClient.planURL])
        XCTAssertTrue(snapshot.lines.contains(where: \.isError))
    }

    // MARK: - Fixture

    private var snapshotProvider: Provider { OpenRouterProvider().provider }

    private func openRouter(_ http: MeetingClient) -> OpenRouterProvider {
        OpenRouterProvider(
            authStore: OpenRouterAuthStore(files: FakeFiles(), environment: FakeEnvironment(["OPENROUTER_API_KEY": "key"])),
            usageClient: OpenRouterUsageClient(http: http), now: { Self.now }
        )
    }

    private func codex(_ http: MeetingClient) -> CodexProvider {
        CodexProvider.isolated(
            authStore: CodexAuthStore(
                environment: FakeEnvironment(["CODEX_HOME": "/tmp/codex"]),
                files: FakeFiles(["/tmp/codex/auth.json": #"{"tokens":{"access_token":"old","refresh_token":"r"},"last_refresh":"2027-01-14T00:00:00Z"}"#]),
                keychain: FakeKeychain(), now: { Self.now }
            ),
            usageClient: CodexUsageClient(http: http), now: { Self.now }
        )
    }

    private func cursor(_ http: MeetingClient) -> CursorProvider {
        CursorProvider(
            authStore: CursorAuthStore(
                sqlite: KeyValueSQLite(values: [CursorAuthStore.accessTokenKey: makeCursorJWT()]), keychain: FakeKeychain()
            ),
            usageClient: CursorUsageClient(http: http), now: { Self.now }, pricing: { TestPricing.bundled },
            usageHistoryStore: CursorUsageHistoryStore(
                directory: FileManager.default.temporaryDirectory.appendingPathComponent("overlap-\(UUID().uuidString)")
            )
        )
    }
}

/// Holds back the answer to every request of a group until the whole group has been sent. Requests sent one
/// after another never meet; they are released after a few seconds and `assertMet` fails.
private final class MeetingClient: HTTPClient, @unchecked Sendable {
    enum Answer {
        case ok(String)
        case status(Int)
    }

    private let lock = NSLock()
    private let groups: [Set<URL>]
    private let count: Int?
    private let answers: [URL: Answer]
    private let slow: URL?
    private let rejected: (header: String, url: URL)?
    private var sent: [HTTPRequest] = []
    private var missed = false

    init(
        _ groups: [Set<URL>] = [], _ answers: [URL: Answer] = [:], count: Int? = nil, slow: URL? = nil,
        rejecting header: String? = nil, at url: URL? = nil
    ) {
        self.groups = groups
        self.answers = answers
        self.count = count
        self.slow = slow
        if let header, let url { rejected = (header, url) } else { rejected = nil }
    }

    var requests: [HTTPRequest] { lock.withLock { sent } }

    func assertMet(line: UInt = #line) {
        XCTAssertFalse(lock.withLock { missed }, "the requests were sent one after another", line: line)
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        lock.withLock { sent.append(request) }
        let deadline = ContinuousClock.now + .seconds(3)
        while !hasMet(request.url) {
            guard ContinuousClock.now < deadline else {
                lock.withLock { missed = true }
                break
            }
            try await Task.sleep(for: .milliseconds(2))
        }
        if request.url == slow { try await Task.sleep(for: .milliseconds(50)) }
        if let rejected, rejected.url == request.url, request.headers["Authorization"] == rejected.header {
            return HTTPResponse(statusCode: 401, headers: [:], body: Data())
        }
        switch answers[request.url] ?? .status(503) {
        case .ok(let json): return HTTPResponse(statusCode: 200, headers: [:], body: Data(json.utf8))
        case .status(let code): return HTTPResponse(statusCode: code, headers: [:], body: Data())
        }
    }

    private func hasMet(_ url: URL) -> Bool {
        lock.withLock {
            if let count { return sent.count >= count }
            guard let group = groups.first(where: { $0.contains(url) }) else { return true }
            return group.isSubset(of: sent.map(\.url))
        }
    }
}
