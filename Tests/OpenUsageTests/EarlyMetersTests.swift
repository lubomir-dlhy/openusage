import XCTest
@testable import OpenUsage

/// Meters a provider already answered with show while the rest of its refresh still runs, and stay out of
/// everything that must only ever see a finished refresh.
@MainActor
final class EarlyMetersStoreTests: XCTestCase {
    func testMetersShowBeforeTheRefreshEndsWithoutTouchingTheSnapshot() async {
        let fixture = Fixture()
        await fixture.seed()
        let seeded = fixture.store.snapshots["test"]

        let refresh = fixture.start(meters: [Self.session(42)])
        await waitUntil { fixture.used("Session") == 42 }

        XCTAssertEqual(fixture.used("Session"), 42)
        XCTAssertEqual(fixture.used("Weekly"), 10, "a row still loading keeps its last value")
        XCTAssertEqual(fixture.store.refreshingProviderIDs, ["test"], "the spinner says the rest is still loading")
        XCTAssertEqual(fixture.store.snapshots["test"], seeded)
        XCTAssertEqual(fixture.store.localSnapshots["test"], seeded)
        XCTAssertEqual(fixture.cache.loadSnapshots(providerIDs: ["test"])["test"], seeded)
        XCTAssertEqual(fixture.store.data(for: fixture.descriptors[0], includingEarlyMeters: false).used, 10)

        fixture.runtime.finish(with: Self.snapshot([Self.session(43), Self.weekly(44)]))
        _ = await refresh.value
        XCTAssertEqual(fixture.used("Session"), 43)
        XCTAssertEqual(fixture.used("Weekly"), 44)
    }

    func testAlertsIgnoreMetersOfAnUnfinishedRefresh() async {
        let settings = NotificationSettingsStore(defaults: makeDefaults())
        settings.underTenPercent = true
        var posts = 0
        let fixture = Fixture(settings: settings) { posts += 1 }
        await fixture.seed()
        await fixture.store.evaluateNotifications()

        let refresh = fixture.start(meters: [Self.session(97)])
        await waitUntil { fixture.used("Session") == 97 }
        await fixture.store.evaluateNotifications()
        XCTAssertEqual(posts, 0)

        fixture.runtime.finish(with: Self.snapshot([Self.session(97), Self.weekly(10)]))
        _ = await refresh.value
        await fixture.store.evaluateNotifications()
        XCTAssertEqual(posts, 1)
    }

    func testAFailedRefreshGoesBackToTheLastGoodValues() async {
        let fixture = Fixture()
        await fixture.seed()
        let refresh = fixture.start(meters: [Self.session(42)])
        await waitUntil { fixture.used("Session") == 42 }

        fixture.runtime.finish(with: ProviderSnapshot.error(provider: fixture.runtime.provider, message: "broken"))

        let outcome = await refresh.value
        XCTAssertEqual(outcome, .failed)
        XCTAssertEqual(fixture.used("Session"), 10)
    }

    func testMetersOfARefreshThatTimedOutAreDroppedAndLateOnesIgnored() async {
        let fixture = Fixture(timeout: 0.05)
        await fixture.seed()
        let refresh = fixture.start(meters: [Self.session(42)])
        let outcome = await refresh.value
        XCTAssertEqual(outcome, .failed)
        XCTAssertEqual(fixture.used("Session"), 10)

        fixture.runtime.metersOnFinish = [Self.session(99)]
        fixture.runtime.finish(with: Self.snapshot([Self.session(99), Self.weekly(99)]))
        await waitUntil { fixture.runtime.finished == 2 }
        try? await Task.sleep(for: .milliseconds(20))
        XCTAssertEqual(fixture.used("Session"), 10)
    }

    func testAFastRefreshNeverShowsEarlyMeters() async {
        let fixture = Fixture(delay: .seconds(30))
        await fixture.seed()
        let refresh = fixture.start(meters: [Self.session(42)])
        await waitUntil { fixture.runtime.isWaiting }
        XCTAssertEqual(fixture.used("Session"), 10)

        fixture.runtime.finish(with: Self.snapshot([Self.session(43), Self.weekly(44)]))
        _ = await refresh.value
        XCTAssertEqual(fixture.used("Session"), 43)
    }

    func testWithdrawnMetersDisappearAtOnce() async {
        let fixture = Fixture()
        await fixture.seed()
        let refresh = fixture.start(meters: [Self.session(42)])
        await waitUntil { fixture.used("Session") == 42 }

        fixture.runtime.show?([])
        XCTAssertEqual(fixture.used("Session"), 10)

        fixture.runtime.finish(with: Self.snapshot([Self.session(43), Self.weekly(44)]))
        _ = await refresh.value
    }

    /// Batch refreshes group their snapshot rebuilds; the early value must hand over to the finished one
    /// without the old number coming back in between.
    func testBatchRefreshNeverFallsBackToTheOldNumber() async {
        let fixture = Fixture(includesSlowNeighbor: true)
        await fixture.seed()
        fixture.neighbor.blocks = true
        fixture.runtime.prepare(meters: [Self.session(42)])
        let batch = Task { await fixture.store.refreshAll(force: true) }
        await waitUntil { fixture.used("Session") == 42 && fixture.neighbor.isWaiting }

        fixture.runtime.finish(with: Self.snapshot([Self.session(42), Self.weekly(44)]))
        await waitUntil { !fixture.store.refreshingProviderIDs.contains("test") }

        XCTAssertEqual(fixture.used("Session"), 42)
        XCTAssertEqual(fixture.used("Weekly"), 44)
        fixture.neighbor.finish(with: Self.snapshot([], id: "neighbor"))
        await batch.value
    }

    // MARK: - Fixture

    static func session(_ used: Double) -> MetricLine {
        .progress(label: "Session", used: used, limit: 100, format: .percent)
    }

    static func weekly(_ used: Double) -> MetricLine {
        .progress(label: "Weekly", used: used, limit: 100, format: .percent)
    }

    static func snapshot(_ lines: [MetricLine], id: String = "test") -> ProviderSnapshot {
        ProviderSnapshot(providerID: id, displayName: id, lines: lines)
    }

    private func waitUntil(_ condition: @MainActor () -> Bool, line: UInt = #line) async {
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while !condition() {
            guard ContinuousClock.now < deadline else { return XCTFail("timed out waiting", line: line) }
            try? await Task.sleep(for: .milliseconds(1))
        }
    }

    @MainActor
    private final class Fixture {
        let runtime = SteppedRuntime(id: "test")
        let neighbor = SteppedRuntime(id: "neighbor")
        let descriptors = ["Session", "Weekly"].map { label in
            WidgetDescriptor(
                id: "test.\(label)", providerID: "test", metricLabel: label,
                sample: WidgetData(title: label, icon: .providerMark("codex"), kind: .percent, used: 0, limit: 100)
            )
        }
        let cache: ProviderSnapshotCache
        let store: WidgetDataStore

        init(
            delay: Duration = .zero, timeout: TimeInterval = 60, includesSlowNeighbor: Bool = false,
            settings: NotificationSettingsStore? = nil, onPost: @escaping @MainActor () -> Void = {}
        ) {
            let defaults = makeDefaults()
            cache = ProviderSnapshotCache(userDefaults: defaults, storageKey: "snapshots")
            let runtimes = includesSlowNeighbor ? [runtime, neighbor] : [runtime]
            var notificationSettings: (@MainActor () -> NotificationSettingsStore)?
            if let settings { notificationSettings = { settings } }
            store = WidgetDataStore(
                registry: WidgetRegistry(providers: runtimes.map(\.provider), descriptors: descriptors),
                providers: runtimes, cache: cache, defaults: defaults,
                providerRefreshTimeout: timeout, earlyMetersDelay: delay,
                notificationSettings: notificationSettings,
                postNotification: { _, _, _, _ in onPost(); return true }
            )
        }

        func seed() async {
            runtime.blocks = false
            runtime.result = EarlyMetersStoreTests.snapshot([session(10), weekly(10)])
            await store.refreshAll(force: true)
        }

        func start(meters: [MetricLine]) -> Task<WidgetDataStore.RefreshOutcome, Never> {
            runtime.prepare(meters: meters)
            return Task { await store.refresh(providerID: "test", force: true) }
        }

        func used(_ label: String) -> Double {
            store.data(for: descriptors.first { $0.metricLabel == label }!).used
        }
    }

    /// Hands over its meters, then waits for the test to finish the refresh. Ignores cancellation, like a
    /// provider stuck in work that can't be cancelled.
    @MainActor
    private final class SteppedRuntime: ProviderRuntime {
        let provider: Provider
        let widgetDescriptors: [WidgetDescriptor] = []
        var blocks = false
        var result: ProviderSnapshot
        var metersOnFinish: [MetricLine]?
        private var meters: [MetricLine] = []
        private(set) var show: (@MainActor @Sendable ([MetricLine]) -> Void)?
        private(set) var finished = 0
        private var continuation: CheckedContinuation<Void, Never>?
        var isWaiting: Bool { continuation != nil }

        init(id: String) {
            provider = Provider(id: id, displayName: id, icon: .providerMark("codex"))
            result = EarlyMetersStoreTests.snapshot([], id: id)
        }

        func prepare(meters: [MetricLine]) {
            blocks = true
            self.meters = meters
        }

        func refresh() async -> ProviderSnapshot {
            defer { finished += 1 }
            guard blocks else { return result }
            show = ProviderRefreshContext.onMeters
            if !meters.isEmpty { ProviderRefreshContext.showMeters(meters) }
            await withCheckedContinuation { continuation = $0 }
            if let metersOnFinish { ProviderRefreshContext.showMeters(metersOnFinish) }
            return result
        }

        func finish(with snapshot: ProviderSnapshot) {
            result = snapshot
            continuation?.resume()
            continuation = nil
        }
    }
}

/// Each provider hands over its main meters after its main request, before any optional one, and only with
/// values its finished snapshot repeats exactly.
@MainActor
final class EarlyMetersProviderTests: XCTestCase {
    func testCodex() async {
        let http = client([
            (CodexUsageClient.usageURL, #"{"plan_type":"pro","rate_limit":{"primary_window":{"used_percent":42,"limit_window_seconds":18000}},"rate_limit_reset_credits":{"available_count":2}}"#),
            (CodexUsageClient.resetCreditsURL, #"{"available_count":1,"credits":[{"status":"available","expires_at":"2099-01-01T00:00:00Z"}]}"#)
        ])
        await verify(CodexProvider.isolated(
            authStore: CodexAuthStore(
                environment: FakeEnvironment(["CODEX_HOME": "/tmp/codex"]),
                files: FakeFiles(["/tmp/codex/auth.json": #"{"tokens":{"access_token":"token"}}"#]), keychain: FakeKeychain()
            ),
            usageClient: CodexUsageClient(http: http), now: { Self.now }
        ), http, label: "Session", after: [CodexUsageClient.usageURL], of: 3)
    }

    func testClaude() async {
        let files = FakeFiles([Self.claudePath: Self.claudeLogin("token")])
        let http = claudeClient { _ in }
        let calls = await verify(claude(files, http), http, label: "Session", after: [Self.claudeUsageURL], of: 3)
        XCTAssertEqual(calls.count, 1)
    }

    /// Another login replaced the one the meters came from: they must go, not wait for the reload.
    func testClaudeWithdrawsMetersWhenTheLoginChanges() async {
        let files = FakeFiles([Self.claudePath: Self.claudeLogin("token")])
        let http = claudeClient { request in
            if request.isClaudeResetGrantsCheck { files.files[Self.claudePath] = Self.claudeLogin("other") }
        }
        let calls = await shown(by: claude(files, http), http).calls.map { $0.lines.isEmpty }
        XCTAssertEqual(calls, [false, true, false])
    }

    func testCursor() async {
        for isMerged in [false, true] {
            let http = client([
                (CursorUsageClient.usageURL, #"{"enabled":true,"planUsage":{"limit":40000,"remaining":32000,"totalPercentUsed":20,"autoPercentUsed":5,"apiPercentUsed":6}}"#),
                (CursorUsageClient.planURL, #"{"isMerged":\#(isMerged),"planInfo":{"planName":"Pro"}}"#),
                (CursorUsageClient.creditsURL, #"{"hasCreditGrants":true,"totalCents":1000,"usedCents":100}"#),
                (CursorUsageClient.complatCreditBalanceURL, #"{"usdRemainingCents":500}"#)
            ])
            await verify(CursorProvider(
                authStore: CursorAuthStore(
                    sqlite: KeyValueSQLite(values: [CursorAuthStore.accessTokenKey: makeCursorJWT()]), keychain: FakeKeychain()
                ),
                usageClient: CursorUsageClient(http: http), now: { Self.now }, pricing: { TestPricing.bundled },
                usageHistoryStore: CursorUsageHistoryStore(directory: Self.missingDirectory)
            ), http, label: "Total usage", after: [CursorUsageClient.usageURL, CursorUsageClient.planURL])
        }
    }

    func testGrok() async {
        let http = client([
            (GrokUsageClient.creditsConfigURL, String(decoding: GrokCreditsFixtures.capturedResponseBody, as: UTF8.self)),
            (GrokUsageClient.settingsURL, #"{"subscription_tier_display":"SuperGrok"}"#)
        ])
        await verify(GrokProvider(
            authStore: GrokAuthStore(
                files: FakeFiles([GrokAuthStore.authPath: #"{"k::c":{"key":"token","expires_at":"2099-01-01T00:00:00Z"}}"#]),
                now: { Self.now }
            ),
            usageClient: GrokUsageClient(httpClient: http),
            logUsageScanner: GrokLogUsageScanner(
                environment: FakeEnvironment(), homeDirectory: { Self.missingDirectory },
                incrementalScanner: IncrementalJSONLScanner()
            ),
            now: { Self.now }, pricing: { TestPricing.bundled }
        ), http, label: "Weekly limit", after: [GrokUsageClient.creditsConfigURL], of: 2)
    }

    func testOpenRouter() async {
        let credits = URL(string: "https://openrouter.ai/api/v1/credits")!
        let http = client([(credits, #"{"data":{"total_credits":100,"total_usage":40}}"#)])
        await verify(OpenRouterProvider(
            authStore: OpenRouterAuthStore(files: FakeFiles(), environment: FakeEnvironment(["OPENROUTER_API_KEY": "key"])),
            usageClient: OpenRouterUsageClient(http: http), now: { Self.now }
        ), http, label: "Credits", after: [credits], overlapping: [URL(string: OpenRouterUsageClient.keyURL)!], of: 2)
    }

    func testZAI() async {
        let http = client([
            (ZAIUsageClient.quotaURL, #"{"success":true,"data":{"limits":[{"type":"TOKENS_LIMIT","unit":3,"number":5,"percentage":42}]}}"#)
        ])
        await verify(ZAIProvider(
            authStore: ZAIAuthStore(files: FakeFiles(), environment: FakeEnvironment(["ZAI_API_KEY": "key"])),
            usageClient: ZAIUsageClient(http: http), now: { Self.now }
        ), http, label: "Session", after: [ZAIUsageClient.quotaURL], overlapping: [ZAIUsageClient.subscriptionURL], of: 2)
    }

    func testCopilotSeatWithOrganizations() async {
        let usage = URL(string: CopilotUsageClient.usageURL)!
        let http = client([
            (usage, #"{"copilot_plan":"business","token_based_billing":true,"quota_snapshots":{"premium_interactions":{"entitlement":0,"credits_used":42}}}"#),
            (URL(string: CopilotOrgBillingClient.userOrgsURL)!, #"[{"login":"acme"}]"#),
            (CopilotOrgBillingClient.usageSummaryURL(org: "acme")!, #"{"usageItems":[{"product":"Copilot","sku":"copilot_ai_unit","unitType":"ai-units","grossQuantity":7}]}"#)
        ])
        await verify(CopilotProvider(
            authStore: CopilotAuthStore(
                files: FakeFiles([CopilotAuthStore.editorAppsPath: #"{"github.com":{"oauth_token":"token"}}"#]),
                keychain: FakeKeychain()
            ),
            usageClient: CopilotUsageClient(http: http), orgBillingClient: CopilotOrgBillingClient(http: http),
            defaults: makeDefaults(), now: { Self.now }
        ), http, label: "Credits", after: [usage], of: 3)
    }

    func testAntigravityCloud() async {
        let hosts = AntigravityUsageClient.quotaSummaryURLs.map { URL(string: $0 + AntigravityUsageClient.quotaSummaryPath)! }
        let http = client([(hosts[0], AntigravityPortFixture.summary)])
        let login = Data(#"{"token":{"access_token":"token","expiry":"2099-01-01T00:00:00Z"}}"#.utf8).base64EncodedString()
        await verify(AntigravityPortFixture.provider(
            ports: [], http: http, keychain: FakeKeychain("go-keyring-base64:" + login)
        ), http, label: "Session", after: hosts, of: 4)
    }

    func testAntigravityLanguageServer() async {
        let service = "https://127.0.0.1:5001/\(AntigravityUsageClient.lsService)"
        let summary = URL(string: "\(service)/RetrieveUserQuotaSummary")!
        let http = client([(summary, AntigravityPortFixture.summary)])
        await verify(
            AntigravityPortFixture.provider(ports: [5001], http: http), http, label: "Session", after: [summary], of: 2
        )
    }

    // MARK: - Fixture

    private typealias Call = (lines: [MetricLine], sent: [URL])

    private nonisolated static let now = Date(timeIntervalSince1970: 1_800_000_000)
    private nonisolated static let claudePath = "/tmp/claude/.credentials.json"
    private nonisolated static let claudeUsageURL = URL(string: "https://api.anthropic.com/api/oauth/usage")!
    private nonisolated static let missingDirectory = FileManager.default.temporaryDirectory
        .appendingPathComponent("early-meters-\(UUID().uuidString)")

    private nonisolated static func claudeLogin(_ token: String) -> String {
        #"{"claudeAiOauth":{"accessToken":"\#(token)","subscriptionType":"pro","scopes":["user:profile"]}}"#
    }

    private func claude(_ files: FakeFiles, _ http: RoutingHTTPClient) -> ClaudeProvider {
        ClaudeProvider(
            authStore: ClaudeAuthStore(
                environment: FakeEnvironment(["CLAUDE_CONFIG_DIR": "/tmp/claude"]), files: files,
                keychain: FakeKeychain(), now: { Self.now }
            ),
            usageClient: ClaudeUsageClient(httpClient: http), logUsageScanner: ClaudeLogFixture.scanner(home: nil),
            allowsUnattributedPiUsage: false, now: { Self.now }, pricing: { TestPricing.bundled }
        )
    }

    private func claudeClient(_ onRequest: @escaping @Sendable (HTTPRequest) -> Void) -> RoutingHTTPClient {
        RoutingHTTPClient { request in
            onRequest(request)
            guard request.isClaudeUsagePoll else { return HTTPResponse(statusCode: 503, headers: [:], body: Data()) }
            return HTTPResponse(statusCode: 200, headers: [:], body: Data(#"{"five_hour":{"utilization":42}}"#.utf8))
        }
    }

    private func client(_ routes: [(URL, String)]) -> RoutingHTTPClient {
        RoutingHTTPClient { request in
            guard let body = routes.first(where: { $0.0 == request.url })?.1 else {
                return HTTPResponse(statusCode: 503, headers: [:], body: Data())
            }
            return HTTPResponse(statusCode: 200, headers: [:], body: Data(body.utf8))
        }
    }

    private func shown(
        by provider: ProviderRuntime, _ http: RoutingHTTPClient
    ) async -> (calls: [Call], snapshot: ProviderSnapshot) {
        var calls: [Call] = []
        let snapshot = await ProviderRefreshContext.$onMeters.withValue({ calls.append(($0, http.requests.map(\.url))) }) {
            await provider.refresh()
        }
        return (calls, snapshot)
    }

    @discardableResult
    private func verify(
        _ provider: ProviderRuntime, _ http: RoutingHTTPClient, label: String, after sent: [URL],
        overlapping: Set<URL> = [], of total: Int? = nil, line: UInt = #line
    ) async -> [Call] {
        let (calls, snapshot) = await shown(by: provider, http)
        XCTAssertEqual(calls.first?.sent.filter { !overlapping.contains($0) }, sent, "only the main request may come first", line: line)
        XCTAssertTrue(calls.first?.lines.contains { $0.label == label } == true, line: line)
        for meter in calls.flatMap(\.lines) {
            XCTAssertEqual(snapshot.line(label: meter.label), meter, line: line)
        }
        if let total { XCTAssertEqual(http.requests.count, total, line: line) }
        return calls
    }
}

@MainActor
private func makeDefaults() -> UserDefaults {
    UserDefaults(suiteName: "EarlyMetersTests.\(UUID().uuidString)")!
}
