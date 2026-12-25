import XCTest
import os
@testable import OpenUsage

/// When a one-shot read runs the user's login shell, and what it resolves from it.
@MainActor
final class UsageReaderLoginShellTests: XCTestCase {
    private typealias Fixtures = CodexMultiAccountFixtures

    private let files = FakeFiles([
        "/Users/dev/.codex/auth.json": Fixtures.codexAuth(accountID: "ACCT-A", email: "alice@test"),
        "/work/codex/auth.json": Fixtures.codexAuth(accountID: "ACCT-W", email: "work@test"),
        "/work/pi/auth.json": Fixtures.piAuth([("openai-codex-2", "ACCT-B", "bob@test")]),
    ])

    func testFreshCacheWithASavedSnapshotNeverRunsTheShell() async throws {
        let harness = Harness(files: files, defaults: makeScratchDefaults(), shell: ["PI_CODING_AGENT_DIR": "/work/pi"])
        try await harness.fillCache()

        let before = try await harness.read()
        XCTAssertEqual(harness.shellRuns, 1, "Without a saved snapshot the shell is the only source")

        harness.saveSnapshot(["PI_CODING_AGENT_DIR": "/work/pi"])
        let after = try await harness.read()

        XCTAssertEqual(harness.shellRuns, 0)
        XCTAssertEqual(harness.refreshes, [])
        XCTAssertEqual(try json(after), try json(before))
        XCTAssertEqual(try providerIDs(after).count, 2, "The pi login's card must not be dropped")
    }

    func testUndecodableSnapshotRunsTheShell() async throws {
        let harness = Harness(files: files, defaults: makeScratchDefaults(), shell: [:])
        try await harness.fillCache()
        harness.defaults.set(Data("not json".utf8), forKey: ShellEnvironmentSnapshotStore.storageKey)

        _ = try await harness.read()

        XCTAssertEqual(harness.shellRuns, 1)
        XCTAssertEqual(harness.refreshes, [])
    }

    func testRefreshRunsTheShellOnceAndSeesItsAPIKeys() async throws {
        for force in [false, true] {
            let harness = Harness(files: files, defaults: makeScratchDefaults(), shell: ["SOME_API_KEY": "sk-live"])
            try await harness.fillCache(age: force ? 0 : RefreshSetting.interval + 1)
            harness.saveSnapshot([:])

            _ = try await harness.read(force: force)

            XCTAssertEqual(harness.shellRuns, 1)
            XCTAssertEqual(harness.assemblies, 1, "Accounts are read once, or the Keychain could ask twice")
            XCTAssertEqual(harness.refreshes, ["codex sk-live"])
        }
    }

    func testRefreshFollowsTheLiveShellWhenTheSnapshotIsOutdated() async throws {
        let harness = Harness(files: files, defaults: makeScratchDefaults(), shell: ["CODEX_HOME": "/work/codex"])
        harness.saveSnapshot(["CODEX_HOME": "/Users/dev/.codex"])

        let refreshed = try await harness.read(force: true)
        XCTAssertEqual(harness.cache.producedByIdentityKey(providerID: "codex"), "acct-w|work@test")

        // The registry now names the live account, so the outdated snapshot can't answer from cache either.
        let registry = harness.defaults.data(forKey: ProviderAccountsStore.storageKey)
        let result = try await harness.read()

        XCTAssertEqual(harness.shellRuns, 1)
        XCTAssertEqual(harness.refreshes, [])
        XCTAssertEqual(try providerIDs(result), try providerIDs(refreshed))
        XCTAssertEqual(harness.defaults.data(forKey: ProviderAccountsStore.storageKey), registry)
    }

    func testTerminalExportWinsOverTheSnapshot() async throws {
        let harness = Harness(files: files, defaults: makeScratchDefaults(), shell: ["CODEX_HOME": "/work/codex"])
        harness.processEnvironment = ["CODEX_HOME": "/work/codex"]
        try await harness.fillCache()
        harness.saveSnapshot(["CODEX_HOME": "/Users/dev/.codex"])

        _ = try await harness.read()

        XCTAssertEqual(harness.shellRuns, 0)
        XCTAssertEqual(harness.refreshes, [])
        XCTAssertEqual(harness.cache.producedByIdentityKey(providerID: "codex"), "acct-w|work@test")
    }

    func testProviderUnknownToTheSnapshotIsLookedUpWithTheShell() async throws {
        let harness = Harness(files: files, defaults: makeScratchDefaults(), shell: [:])
        try await harness.fillCache()
        harness.saveSnapshot([:])

        do {
            _ = try await harness.read(providerID: "missing")
            XCTFail("Expected unknown provider error")
        } catch UsageReaderError.unknownProvider(let id) {
            XCTAssertEqual(id, "missing")
        }
        XCTAssertEqual(harness.shellRuns, 1)
    }

    /// A key account discovery reads but the snapshot lacks would let a cached read miss a card.
    func testAccountDiscoveryReadsOnlySnapshotKeys() async {
        let environment = RecordingEnvironment()
        let files = files
        let home: @Sendable () -> URL = { Fixtures.home }
        _ = await ProviderAccountAssembly.make(
            observer: DefaultAccountObserver(
                environment: environment, files: files, keychain: FakeKeychain(), homeDirectory: home
            ),
            accountsStore: ProviderAccountsStore(defaults: makeScratchDefaults()),
            claudeDiscovery: ClaudeConfigDirDiscovery(
                environment: environment,
                files: FakeFiles([
                    "/Users/dev/.claude-work/.claude.json": #"{"oauthAccount":{"accountUuid":"u-1"}}"#,
                ]),
                keychain: FakeKeychain(),
                homeDirectory: home,
                listSubdirectories: { $0.path == "/Users/dev" ? [$0.appendingPathComponent(".claude-work")] : [] }
            )
        )

        // Picks the OAuth client id for token refreshes; discovery only uses the keychain name beside it.
        let irrelevant: Set = ["CLAUDE_CODE_OAUTH_CLIENT_ID"]
        XCTAssertTrue(environment.names.contains("USER_TYPE"), "The Claude folder scan must have run")
        XCTAssertEqual(environment.names.subtracting(ShellEnvironmentSnapshot.capturedKeys).subtracting(irrelevant), [])
    }

    /// The printed JSON minus its own print time.
    private func json(_ result: UsageReadResult) throws -> NSDictionary {
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: result.data) as? [String: Any])
        XCTAssertNotNil(object.removeValue(forKey: "generatedAt"))
        return object as NSDictionary
    }

    private func providerIDs(_ result: UsageReadResult) throws -> [String] {
        try XCTUnwrap(json(result)["providers"] as? [String: Any]).keys.sorted()
    }
}

/// Reads through a fresh `UsageReader` and shell each time, as separate CLI runs would.
@MainActor
private final class Harness {
    let defaults: UserDefaults
    var processEnvironment: [String: String] = [:]
    private var refreshedAt = Date()
    private(set) var shellRuns = 0
    private(set) var assemblies = 0
    private(set) var refreshes: [String] = []
    private let files: FakeFiles
    private let shell: [String: String]

    init(files: FakeFiles, defaults: UserDefaults, shell: [String: String]) {
        self.files = files
        self.defaults = defaults
        self.shell = shell
    }

    var cache: ProviderSnapshotCache { ProviderSnapshotCache(userDefaults: defaults) }

    func fillCache(age: TimeInterval = 0) async throws {
        refreshedAt = Date().addingTimeInterval(-age)
        _ = try await read(force: true)
        refreshedAt = Date()
    }

    func saveSnapshot(_ values: [String: String]) {
        ShellEnvironmentSnapshotStore(defaults: defaults).save(.init(values: values, capturedAt: Date()))
    }

    func read(providerID: String? = nil, force: Bool = false) async throws -> UsageReadResult {
        let runner = CountingShell(environment: shell)
        let shellEnvironment = LoginShellEnvironment(runner: runner)
        var assemblies = 0
        let refreshes = OSAllocatedUnfairLock<[String]>(initialState: [])
        defer {
            shellRuns = runner.runs
            self.assemblies = assemblies
            self.refreshes = refreshes.withLock { $0 }
        }
        let reader = UsageReader(
            userDefaults: defaults,
            shellEnvironment: shellEnvironment,
            assemble: { [files, processEnvironment] accounts, environment in
                assemblies += 1
                var environment = environment
                environment.processEnvironment = processEnvironment
                return await ProviderAccountAssembly.make(
                    observer: DefaultAccountObserver(
                        environment: environment, files: files, keychain: FakeKeychain(),
                        homeDirectory: { CodexMultiAccountFixtures.home }
                    ),
                    accountsStore: accounts,
                    families: ["codex"],
                    listCodexHomeDirectories: { _ in [] }
                )
            },
            makeProviders: { [refreshedAt] assembly in
                let ids = assembly.codexCards.isEmpty ? ["codex"] : assembly.codexCards.map(\.id)
                return ids.map { id in
                    StubProvider(id: id, refreshedAt: refreshedAt) {
                        let key = ProcessEnvironmentReader(
                            processEnvironment: [:], shellEnvironment: shellEnvironment, launchSnapshot: { nil }
                        ).value(for: "SOME_API_KEY")
                        refreshes.withLock { $0.append("\(id) \(key ?? "no key")") }
                    }
                }
            }
        )
        return try await reader.read(providerID: providerID, force: force)
    }
}

@MainActor
private final class StubProvider: ProviderRuntime {
    let provider: Provider
    private let refreshedAt: Date
    private let onRefresh: () -> Void

    var widgetDescriptors: [WidgetDescriptor] {
        [WidgetDescriptor.percent(id: "\(provider.id).weekly", provider: provider, title: "Weekly")
            .exportingLimit("weekly", unit: "percent")]
    }

    init(id: String, refreshedAt: Date, onRefresh: @escaping () -> Void) {
        self.provider = Provider(id: id, displayName: id, icon: .providerMark("codex"))
        self.refreshedAt = refreshedAt
        self.onRefresh = onRefresh
    }

    func hasLocalCredentials() async -> Bool { true }

    func refresh() async -> ProviderSnapshot {
        onRefresh()
        return ProviderSnapshot(
            providerID: provider.id, displayName: provider.displayName,
            lines: [.progress(label: "Weekly", used: 20, limit: 100, format: .percent)], refreshedAt: refreshedAt
        )
    }
}

private final class CountingShell: ProcessRunning {
    private let count = OSAllocatedUnfairLock(initialState: 0)
    private let environment: [String: String]
    var runs: Int { count.withLock { $0 } }

    init(environment: [String: String]) { self.environment = environment }

    func run(executable: String, arguments: [String], environment _: [String: String], timeout: TimeInterval) throws -> ProcessResult {
        count.withLock { $0 += 1 }
        let lines = ["__OPENUSAGE_ENV_BEGIN__", "PATH=/usr/bin"]
            + environment.map { "\($0.key)=\($0.value)" } + ["__OPENUSAGE_ENV_END__"]
        return ProcessResult(exitCode: 0, stdout: lines.joined(separator: "\0"), stderr: "")
    }
}

private final class RecordingEnvironment: EnvironmentReading {
    private let seen = OSAllocatedUnfairLock<Set<String>>(initialState: [])
    var names: Set<String> { seen.withLock { $0 } }

    func value(for name: String) -> String? {
        seen.withLock { _ = $0.insert(name) }
        return nil
    }
}
