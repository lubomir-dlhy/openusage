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

    func testCachedLimitsIgnoreDamagedHistoryAndRefreshAnUnstampedCard() async throws {
        let defaults = makeScratchDefaults()
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let oldSink = AppLog.sink
        defer {
            AppLog.sink = oldSink
            try? FileManager.default.removeItem(at: directory)
        }
        let cache = ProviderSnapshotCache(userDefaults: defaults, historyDirectory: directory)
        let snapshot = ProviderSnapshot(
            providerID: "codex", displayName: "Codex",
            lines: [.progress(label: "Weekly", used: 77, limit: 100, format: .percent)],
            usageHistory: ProviderUsageHistory(
                series: DailyUsageSeries(daily: [DailyUsageEntry(date: "2026-05-01", totalTokens: 1)])
            )
        )
        cache.store(snapshot, producedByIdentityKey: "account")
        let file = try XCTUnwrap(FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).first)
        let log = LogFile(directory: directory, fileName: "probe.log")
        AppLog.sink = log
        log.open()
        ShellEnvironmentSnapshotStore(defaults: defaults).save(.init(values: [:], capturedAt: Date()))
        let runner = CountingShell(environment: [:])
        var refreshes = 0
        let provider = StubProvider(id: "codex", refreshedAt: Date()) { refreshes += 1 }
        let reader = UsageReader(
            userDefaults: defaults, historyDirectory: directory, shellEnvironment: LoginShellEnvironment(runner: runner),
            assemble: { _, _ in ProviderAccountAssembly(identityKeysByCard: ["codex": "account"]) },
            makeProviders: { _ in [provider] }
        )

        let expected = try await reader.read()
        let used = "providers.codex.resources.weekly.used"
        XCTAssertEqual(try json(expected).value(forKeyPath: used) as? Int, 77)
        try Data("{".utf8).write(to: file)
        let damaged = try await reader.read()
        try FileManager.default.removeItem(at: file)
        let missing = try await reader.read()
        XCTAssertEqual(try json(expected), try json(damaged))
        XCTAssertEqual(try json(expected), try json(missing))
        XCTAssertFalse(try String(contentsOf: log.fileURL, encoding: .utf8).contains("cached history unreadable"))
        XCTAssertEqual(refreshes, 0)
        XCTAssertEqual(runner.runs, 0)

        cache.store(snapshot)
        let refreshed = try await reader.read()
        XCTAssertEqual(try json(refreshed).value(forKeyPath: used) as? Int, 20)
        XCTAssertEqual(refreshes, 1)
        XCTAssertEqual(runner.runs, 1)
    }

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

#if CLI_CACHE_BENCHMARK
// swift test -Xswiftc -DCLI_CACHE_BENCHMARK --filter testCachedLimitsBenchmark
// Prints cards, case, cache probe ms and UsageReader.read ms (median of 15 after 3 warm-ups).
// Account assembly, providers and shell are synthetic. Excludes process startup.
extension UsageReaderLoginShellTests {
    func testCachedLimitsBenchmark() async throws {
        for (count, models) in [(1, 1), (4, 4), (32, 24)] {
            let defaults = makeScratchDefaults()
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: dir) }
            let old = AppLog.sink
            AppLog.sink = LogFile(directory: dir, fileName: "bench.log")
            defer { AppLog.sink = old }
            let ids = (0..<count).map { "card\($0)" }
            let keys = Dictionary(uniqueKeysWithValues: ids.map { ($0, "account-\($0)") })
            let days = (1...31).map { String(format: "2026-05-%02d", $0) }
            let lines = (0..<8).map {
                MetricLine.progress(label: $0 == 0 ? "Weekly" : "Other\($0)", used: 20, limit: 100, format: .percent)
            }
            let providers = ids.map { StubProvider(id: $0, refreshedAt: Date()) {} }
            ShellEnvironmentSnapshotStore(defaults: defaults).save(.init(values: [:], capturedAt: Date()))
            func cache() -> ProviderSnapshotCache {
                ProviderSnapshotCache(userDefaults: defaults, historyDirectory: dir, allowsPersistedFreshness: true)
            }
            let writer = cache()
            for id in ids {
                let entries = (0..<models).map { ModelUsageEntry(model: "\(id)-model-\($0)", totalTokens: 12345, costUSD: 0.1) }
                let history = ProviderUsageHistory(
                    series: DailyUsageSeries(daily: days.map { DailyUsageEntry(date: $0, totalTokens: 12345, costUSD: 0.1) }),
                    modelUsage: ModelUsageSeries(daily: days.map { DailyModelUsageEntry(date: $0, models: entries) })
                )
                writer.store(ProviderSnapshot(providerID: id, displayName: id, lines: lines, usageHistory: history),
                             producedByIdentityKey: keys[id], persist: false)
            }
            writer.persistPending()
            let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            XCTAssertEqual(files.count, count)
            let firstFile = try XCTUnwrap(files.first)
            let key = "openusage.providerSnapshots.v10"
            for mode in ["fresh", "stale", "corrupt", "missing"] {
                if mode == "corrupt" { try Data("{".utf8).write(to: firstFile) }
                if mode == "missing" { try FileManager.default.removeItem(at: firstFile) }
                if mode == "stale" {
                    var item = try XCTUnwrap(writer.snapshot(providerID: ids[0]))
                    item.refreshedAt = Date().addingTimeInterval(-600)
                    writer.store(item, producedByIdentityKey: keys[ids[0]])
                }
                let blob = try XCTUnwrap(defaults.data(forKey: key))
                var stage = [Double](), read = [Double]()
                for _ in 0..<18 {
                    let runner = CountingShell(environment: [:])
                    let reader = UsageReader(userDefaults: defaults, historyDirectory: dir,
                        shellEnvironment: LoginShellEnvironment(runner: runner),
                        assemble: { _, _ in ProviderAccountAssembly(identityKeysByCard: keys) }, makeProviders: { _ in providers })
                    let start = CFAbsoluteTimeGetCurrent()
                    let c = cache()
                    let loaded = c.freshLimitsSnapshots(providerIDs: ids, identityKeys: keys, cacheOnly: true)
                    stage.append((CFAbsoluteTimeGetCurrent() - start) * 1000)
                    XCTAssertEqual(loaded?.count, mode == "stale" ? nil : count)
                    let begin = CFAbsoluteTimeGetCurrent()
                    let result = try await reader.read()
                    read.append((CFAbsoluteTimeGetCurrent() - begin) * 1000)
                    XCTAssertEqual(try providerIDs(result).count, count)
                    XCTAssertEqual(runner.runs, mode == "stale" ? 1 : 0)
                    XCTAssertEqual(result.warnings, [])
                    // Each stale read refreshes one card. Restore the original blob for the next sample.
                    if mode == "stale" { defaults.set(blob, forKey: key) }
                }
                print("BENCH", count, mode, stage.dropFirst(3).sorted()[7], read.dropFirst(3).sorted()[7])
                if mode == "stale" {
                    var item = try XCTUnwrap(writer.loadSnapshots(providerIDs: ids)[ids[0]])
                    item.refreshedAt = Date()
                    writer.store(item, producedByIdentityKey: keys[ids[0]])
                }
            }
        }
    }
}
#endif
