import XCTest
@testable import OpenUsage

/// A language-server port can accept connections and never answer. It must not hold up the ports after it
/// or the Cloud Code fallback, and must not change which answer is used.
@MainActor
final class AntigravitySilentPortTests: XCTestCase {
    func testASilentPortDoesNotHoldUpTheNextOne() async {
        let cancelled = expectation(description: "the silent request is dropped once another port answered")
        let http = RoutingHTTPClient { request in
            guard request.url.port == 5002 else {
                do {
                    try await Task.sleep(for: .seconds(2))
                } catch {
                    if request.url.scheme == "https" { cancelled.fulfill() }
                    throw error
                }
                return AntigravityPortFixture.notFound
            }
            return AntigravityPortFixture.answer(request, summary: true)
        }

        let snapshot = await AntigravityPortFixture.provider(
            ports: [5001, 5002], http: http, patience: .milliseconds(10)
        ).refresh()

        XCTAssertEqual(used(snapshot), 25)
        XCTAssertEqual(snapshot.plan, "Pro")
        XCTAssertTrue(http.requests.allSatisfy { $0.url.host == "127.0.0.1" })
        await fulfillment(of: [cancelled], timeout: 5)
    }

    func testAnAnsweringPortIsTheOnlyOneAsked() async {
        let http = RoutingHTTPClient { AntigravityPortFixture.answer($0, summary: true) }
        let snapshot = await AntigravityPortFixture.provider(ports: [5001, 5002], http: http).refresh()

        XCTAssertEqual(used(snapshot), 25)
        XCTAssertEqual(http.requests.map(Self.name), ["https:5001 RetrieveUserQuotaSummary", "https:5001 GetUserStatus"])
    }

    /// Ports that fail at once are asked one after another, in the same order as ever, without waiting.
    func testFailingPortsAreAskedInOrderBeforeCloudCode() async {
        let http = RoutingHTTPClient { request in
            guard request.url.host != "127.0.0.1" else { throw URLError(.timedOut) }
            return AntigravityPortFixture.answer(request, summary: true)
        }
        let login = Data(#"{"token":{"access_token":"token","expiry":"2099-01-01T00:00:00Z"}}"#.utf8).base64EncodedString()
        let snapshot = await AntigravityPortFixture.provider(
            ports: [5001, 5002], http: http, keychain: FakeKeychain("go-keyring-base64:" + login)
        ).refresh()

        XCTAssertEqual(used(snapshot), 25)
        XCTAssertEqual(http.requests.prefix(8).map(Self.name), ["https:5001", "http:5001", "https:5002", "http:5002"].flatMap {
            ["\($0) RetrieveUserQuotaSummary", "\($0) GetUserStatus"]
        })
        XCTAssertTrue(http.requests.dropFirst(8).allSatisfy { $0.url.host != "127.0.0.1" })
    }

    func testALegacyAnswerWaitsForTheSummaryOfAnEarlierPort() async {
        let legacyAnswered = Gate()
        let http = RoutingHTTPClient { request in
            guard request.url.port == 5001, request.url.scheme == "https" else {
                if request.url.lastPathComponent == "GetUserStatus" { await legacyAnswered.open() }
                return AntigravityPortFixture.answer(request, summary: false)
            }
            for _ in 0..<200 where await !legacyAnswered.isOpen { try await Task.sleep(for: .milliseconds(10)) }
            try await Task.sleep(for: .milliseconds(50))
            return AntigravityPortFixture.answer(request, summary: true)
        }
        let snapshot = await AntigravityPortFixture.provider(
            ports: [5001], http: http, patience: .milliseconds(10)
        ).refresh()

        XCTAssertEqual(used(snapshot), 25, "the legacy answer would read 50")
        let wasAsked = await legacyAnswered.isOpen
        XCTAssertTrue(wasAsked)
    }

    func testALegacyAnswerIsUsedOnceTheEarlierPortGaveUp() async {
        let http = RoutingHTTPClient { request in
            if request.url.port == 5001 {
                try await Task.sleep(for: .milliseconds(50))
                throw URLError(.timedOut)
            }
            return AntigravityPortFixture.answer(request, summary: false)
        }
        let snapshot = await AntigravityPortFixture.provider(
            ports: [5001, 5002], http: http, patience: .milliseconds(10)
        ).refresh()

        XCTAssertEqual(used(snapshot), 50)
        XCTAssertEqual(snapshot.plan, "Pro")
        XCTAssertTrue(http.requests.allSatisfy { $0.url.host == "127.0.0.1" })
    }

    private nonisolated static func name(_ request: HTTPRequest) -> String {
        "\(request.url.scheme!):\(request.url.port!) \(request.url.lastPathComponent)"
    }

    private func used(_ snapshot: ProviderSnapshot) -> Double? {
        guard case .progress(_, let used, _, _, _, _, _)? = snapshot.line(label: "Session") else { return nil }
        return used
    }

    private actor Gate {
        private(set) var isOpen = false
        func open() { isOpen = true }
    }
}

enum AntigravityPortFixture {
    static let summary = #"{"groups":[{"buckets":[{"bucketId":"gemini-5h","window":"5h","remainingFraction":0.75}]}]}"#
    static let notFound = HTTPResponse(statusCode: 404, headers: [:], body: Data())
    private static let status = #"{"userStatus":{"userTier":{"name":"Google AI Pro"},"cascadeModelConfigData":{"clientModelConfigs":[{"label":"Gemini 3 Pro","quotaInfo":{"remainingFraction":0.5}}]}}}"#

    static func answer(_ request: HTTPRequest, summary hasSummary: Bool) -> HTTPResponse {
        let path = request.url.path.lowercased()
        if path.hasSuffix("quotasummary"), hasSummary {
            return HTTPResponse(statusCode: 200, headers: [:], body: Data(summary.utf8))
        }
        guard path.hasSuffix("getuserstatus") else { return notFound }
        return HTTPResponse(statusCode: 200, headers: [:], body: Data(status.utf8))
    }

    @MainActor
    static func provider(
        ports: [Int], http: RoutingHTTPClient, keychain: FakeKeychain = FakeKeychain(), patience: Duration = .seconds(30)
    ) -> AntigravityProvider {
        AntigravityProvider(
            authStore: AntigravityAuthStore(keychain: keychain, files: FakeFiles()),
            usageClient: AntigravityUsageClient(lsHTTP: http, http: http),
            discovery: LanguageServerDiscovery(processRunner: Processes(ports: ports)),
            dbUsageScanner: AntigravityDbUsageScanner(conversationsDirectories: { ["/nonexistent-antigravity-tests"] }),
            now: { antigravityNow }, pricing: { TestPricing.bundled }, portPatience: patience
        )
    }

    /// `ps` and `lsof` output for one running language server listening on `ports`, or for none.
    private struct Processes: ProcessRunning {
        var ports: [Int]

        func run(executable: String, arguments: [String], environment: [String: String], timeout: TimeInterval) throws -> ProcessResult {
            let ps = "42 /Applications/Antigravity.app/bin/language_server --override_ide_name antigravity --csrf_token token\n"
            let lsof = ports.map { "language_ 42 user 6u IPv4 0x0 0t0 TCP 127.0.0.1:\($0) (LISTEN)\n" }.joined()
            let output = executable.hasSuffix("/ps") ? ps : lsof
            return ProcessResult(exitCode: 0, stdout: ports.isEmpty ? "" : output, stderr: "")
        }
    }
}
