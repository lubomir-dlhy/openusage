import XCTest
@testable import OpenUsage

/// The snapshot blob stays small because each card's daily history sits in its own file. These count
/// what gets written, and check that nothing is lost or mixed up when files or processes misbehave.
@MainActor
final class SnapshotHistoryFilesTests: XCTestCase {
    private let key = "openusage.providerSnapshots.v10"
    private let start = Date(timeIntervalSince1970: 1_780_000_000)
    private var defaults: UserDefaults!
    private var suite = ""
    private var directory: URL!

    override func setUp() async throws {
        suite = "SnapshotHistoryFilesTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite, isDirectory: true)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: directory)
    }

    func testLimitsProbeSkipsFilesWithoutPoisoningLaterWrites() throws {
        let stored = snapshot("codex")
        makeCache().store(stored, producedByIdentityKey: "account")
        let cache = ProviderSnapshotCache(
            userDefaults: defaults, historyDirectory: directory, allowsPersistedFreshness: true, now: { self.start }
        )
        func probe(_ key: String?) -> ProviderSnapshot? {
            cache.freshLimitsSnapshots(
                providerIDs: ["codex"], identityKeys: key.map { ["codex": $0] } ?? [:], cacheOnly: true
            )?["codex"]
        }

        XCTAssertNil(probe("another-account"))
        let hit = try XCTUnwrap(probe("account"))
        XCTAssertNil(hit.usageHistory)
        XCTAssertEqual(hit.lines, stored.lines)
        XCTAssertEqual(probe(nil), hit)

        cache.store(snapshot("claude"))
        XCTAssertEqual(relaunched().loadSnapshots(providerIDs: ["codex"])["codex"], stored)
        XCTAssertEqual(relaunched().producedByIdentityKey(providerID: "codex"), "account")
    }

    func testOnlyAChangedHistoryIsWrittenAgain() throws {
        let cache = makeCache()
        let ids = ["claude", "codex", "cursor"]
        for id in ids { cache.store(snapshot(id), producedByIdentityKey: "account-\(id)", persist: false) }
        cache.persistPending()
        let firstPass = try inodes()
        XCTAssertEqual(firstPass.count, 3)
        let blobBytes = try XCTUnwrap(defaults.data(forKey: key)).count
        let historyBytes = try fileBytes()
        XCTAssertLessThan(blobBytes * 5, historyBytes)

        for id in ids { cache.store(snapshot(id, minutes: 5), persist: false) }
        cache.persistPending()
        XCTAssertEqual(try inodes(), firstPass, "a new timestamp alone must not rewrite any history")
        XCTAssertEqual(relaunched().loadSnapshots(providerIDs: ids)["codex"]?.refreshedAt, start.addingTimeInterval(300))

        for id in ids { cache.store(snapshot(id, tokens: id == "claude" ? 2 : 1, minutes: 10), persist: false) }
        cache.persistPending()
        XCTAssertEqual(try inodes().filter { firstPass[$0.key] != $0.value }.count, 1)
        XCTAssertEqual(try XCTUnwrap(defaults.data(forKey: key)).count, blobBytes, accuracy: 400)
    }

    func testRelaunchLoadsExactlyWhatWasStored() {
        let stored = ["claude", "codex"].map { snapshot($0, tokens: 7) }
        let cache = makeCache()
        for item in stored { cache.store(item, producedByIdentityKey: "account") }

        let loaded = relaunched()
        XCTAssertEqual(loaded.loadSnapshots(providerIDs: ["claude", "codex"]), ["claude": stored[0], "codex": stored[1]])
        XCTAssertEqual(loaded.producedByIdentityKey(providerID: "codex"), "account")

        loaded.store(snapshot("codex", tokens: 8))
        XCTAssertEqual(relaunched().loadSnapshots(providerIDs: ["claude"])["claude"], stored[0])
    }

    func testABlobWithInlineHistoryFromAnOlderBuildLoadsAndIsSlimmedOnTheNextSave() throws {
        ProviderSnapshotCache(userDefaults: defaults).store(snapshot("claude"), producedByIdentityKey: "account")
        let inlineBytes = try XCTUnwrap(defaults.data(forKey: key)).count

        let updated = relaunched()
        XCTAssertEqual(updated.loadSnapshots(providerIDs: ["claude"])["claude"], snapshot("claude"))
        updated.store(snapshot("grok"))

        XCTAssertLessThan(try XCTUnwrap(defaults.data(forKey: key)).count, inlineBytes / 2)
        XCTAssertEqual(relaunched().loadSnapshots(providerIDs: ["claude"])["claude"], snapshot("claude"))
        XCTAssertEqual(relaunched().producedByIdentityKey(providerID: "claude"), "account")
    }

    /// An older build decodes only these two fields. It must still find every limit, timestamp, and
    /// account stamp, and what it writes back must load here again.
    func testAnOlderBuildStillReadsTheSlimBlob() throws {
        struct OlderPayload: Codable {
            var snapshots: [String: ProviderSnapshot]
            var producedByIdentityKeys: [String: String]
        }
        makeCache().store(snapshot("claude"), producedByIdentityKey: "account")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        var older = try decoder.decode(OlderPayload.self, from: XCTUnwrap(defaults.data(forKey: key)))
        XCTAssertEqual(older.snapshots["claude"]?.lines, snapshot("claude").lines)
        XCTAssertEqual(older.snapshots["claude"]?.refreshedAt, start)
        XCTAssertEqual(older.producedByIdentityKeys["claude"], "account")

        older.snapshots["claude"] = snapshot("claude", tokens: 5, minutes: 5)
        defaults.set(try encoder.encode(older), forKey: key)
        XCTAssertEqual(
            relaunched().loadSnapshots(providerIDs: ["claude"])["claude"], snapshot("claude", tokens: 5, minutes: 5)
        )
    }

    func testMissingOrDamagedFilesCostOnlyTheHistoryAndHealOnTheNextSave() throws {
        let cache = makeCache()
        cache.store(snapshot("claude"))
        cache.store(snapshot("codex", tokens: 2))
        let claudeFile = try XCTUnwrap(try storedFileNames()["claude"])
        let codexFile = try XCTUnwrap(try storedFileNames()["codex"])
        try FileManager.default.removeItem(at: directory.appendingPathComponent(claudeFile))
        try Data("{".utf8).write(to: directory.appendingPathComponent(codexFile))

        let loaded = relaunched().loadSnapshots(providerIDs: ["claude", "codex"])
        XCTAssertEqual(loaded["claude"]?.lines, snapshot("claude").lines)
        XCTAssertNil(loaded["claude"]?.usageHistory)
        XCTAssertEqual(loaded["codex"]?.lines, snapshot("codex", tokens: 2).lines)
        XCTAssertNil(loaded["codex"]?.usageHistory)

        // The running app still holds the history, so its next save puts the missing file back.
        cache.store(snapshot("grok"))
        XCTAssertEqual(relaunched().loadSnapshots(providerIDs: ["claude"])["claude"], snapshot("claude"))
    }

    func testAnUnwritableFolderKeepsTheHistoryInTheBlob() throws {
        try Data().write(to: directory)
        makeCache().store(snapshot("claude"))
        XCTAssertEqual(relaunched().loadSnapshots(providerIDs: ["claude"])["claude"], snapshot("claude"))
    }

    func testStoppingBetweenTheFileAndTheBlobKeepsTheWholeOldState() throws {
        makeCache().store(snapshot("claude"))
        _ = try SnapshotHistoryFiles(directory: directory).write(history(tokens: 99))
        XCTAssertEqual(relaunched().loadSnapshots(providerIDs: ["claude"])["claude"], snapshot("claude"))
    }

    /// App and CLI each write the whole blob from their own copy; the last one wins, and whichever blob
    /// that is, every history in it must be complete.
    func testAppAndCLITakingTurnsAlwaysLeaveACompleteBlob() throws {
        let app = makeCache()
        app.store(snapshot("claude"))
        app.store(snapshot("codex"))
        let cli = relaunched()
        _ = cli.loadSnapshots(providerIDs: ["claude"])

        app.store(snapshot("claude", tokens: 2, minutes: 5))
        try ageAllFiles()
        app.store(snapshot("claude", tokens: 3, minutes: 10))
        cli.store(snapshot("codex", tokens: 4, minutes: 11))
        var loaded = relaunched().loadSnapshots(providerIDs: ["claude", "codex"])
        XCTAssertEqual(loaded["claude"], snapshot("claude"))
        XCTAssertEqual(loaded["codex"], snapshot("codex", tokens: 4, minutes: 11))

        app.store(snapshot("grok", minutes: 15))
        loaded = relaunched().loadSnapshots(providerIDs: ["claude", "codex"])
        XCTAssertEqual(loaded["claude"], snapshot("claude", tokens: 3, minutes: 10))
        XCTAssertEqual(loaded["codex"], snapshot("codex"))
    }

    func testReplacedFilesAreRemovedOnlyAfterTheyHaveBeenUnusedForAWhile() throws {
        let cache = makeCache()
        cache.store(snapshot("claude", tokens: 1))
        let first = try XCTUnwrap(try storedFileNames()["claude"])
        try ageAllFiles()
        cache.store(snapshot("claude", tokens: 2))
        XCTAssertNotNil(try inodes()[first], "another process may still be reading the replaced file")

        try ageAllFiles()
        cache.store(snapshot("claude", tokens: 3))
        XCTAssertNil(try inodes()[first])
        XCTAssertEqual(try inodes().count, 2)

        // The first save after a relaunch replaces a file that may be days old.
        let third = try XCTUnwrap(try storedFileNames()["claude"])
        try ageAllFiles()
        relaunched().store(snapshot("claude", tokens: 4))
        XCTAssertEqual(Set(try inodes().keys), Set([third] + (try storedFileNames().values)))
    }

    func testObsoleteBlobsAreRemovedAndTheCurrentOneIsKept() {
        for version in 2...10 { defaults.set(Data([1]), forKey: "openusage.providerSnapshots.v\(version)") }
        ProviderSnapshotCache.removeObsoleteBlobs(from: defaults)
        let left = defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix("openusage.providerSnapshots.") }
        XCTAssertEqual(left, [key])
    }

    /// Without a fixed model order an unchanged log would look changed, and be saved, on every refresh.
    func testTheSameUsageAlwaysBuildsAnEqualHistory() {
        let models = (0..<12).map { "claude-model-\($0)" }
        let scans = (0..<10).map { _ in
            var accumulator = DailyUsageAccumulator()
            for (index, model) in models.enumerated() {
                accumulator.add(day: "2026-05-01", tokens: index, cost: 0.1 * Double(index), model: model)
            }
            return DailyUsageAccumulator.merged([accumulator.build(), accumulator.build()])
        }
        XCTAssertEqual(Set(scans.map { $0?.modelUsage }).count, 1)
        XCTAssertEqual(Set(scans.map { $0?.series }).count, 1)

        let rows = models.flatMap { model in
            ["", "-thinking-high", "-thinking-max", "-fast"].map { suffix in
                CursorUsageRow(
                    date: start, model: model + suffix, tokens: TokenBreakdown(input: 10, output: 3),
                    imputedCostDollars: 0.1
                )
            }
        }
        let histories = (0..<10).map { _ in
            var lines: [MetricLine] = []
            return CursorUsageMapper.appendSpendLines(rows: rows, now: start, pricing: .empty, to: &lines)
        }
        XCTAssertEqual(Set(histories).count, 1)
    }

    private func makeCache() -> ProviderSnapshotCache {
        ProviderSnapshotCache(userDefaults: defaults, historyDirectory: directory)
    }

    private func relaunched() -> ProviderSnapshotCache { makeCache() }

    private func snapshot(_ id: String, tokens: Int = 1, minutes: Double = 0) -> ProviderSnapshot {
        ProviderSnapshot(
            providerID: id,
            displayName: id.capitalized,
            plan: "Pro",
            lines: [.progress(label: "Session", used: 20, limit: 100, format: .percent)],
            refreshedAt: start.addingTimeInterval(minutes * 60),
            usageHistory: history(id: id, tokens: tokens)
        )
    }

    private func history(id: String = "", tokens: Int) -> ProviderUsageHistory {
        let days = (1...30).map { String(format: "2026-05-%02d", $0) }
        return ProviderUsageHistory(
            series: DailyUsageSeries(daily: days.map { DailyUsageEntry(date: $0, totalTokens: tokens, costUSD: 0.1) }),
            modelUsage: ModelUsageSeries(daily: days.map { day in
                DailyModelUsageEntry(date: day, models: [
                    ModelUsageEntry(model: "\(id)-model", totalTokens: tokens, costUSD: 0.1),
                ])
            })
        )
    }

    private func storedFileNames() throws -> [String: String] {
        let blob = try JSONSerialization.jsonObject(with: XCTUnwrap(defaults.data(forKey: key)))
        return try XCTUnwrap((blob as? [String: Any])?["historyFiles"] as? [String: String])
    }

    /// An atomic rewrite replaces the file, so an unchanged inode proves nothing was written.
    private func inodes() throws -> [String: UInt64] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path).reduce(into: [:]) { result, name in
            let path = directory.appendingPathComponent(name).path
            result[name] = try FileManager.default.attributesOfItem(atPath: path)[.systemFileNumber] as? UInt64
        }
    }

    private func fileBytes() throws -> Int {
        try FileManager.default.contentsOfDirectory(atPath: directory.path).reduce(0) { total, name in
            try total + Data(contentsOf: directory.appendingPathComponent(name)).count
        }
    }

    private func ageAllFiles() throws {
        let old = Date().addingTimeInterval(-SnapshotHistoryFiles.unusedRetention - 60)
        for name in try FileManager.default.contentsOfDirectory(atPath: directory.path) {
            try FileManager.default.setAttributes(
                [.modificationDate: old], ofItemAtPath: directory.appendingPathComponent(name).path
            )
        }
    }
}
