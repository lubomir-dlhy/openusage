import XCTest
import os
@testable import OpenUsage

/// iCloud sync must not rewrite, re-read or re-render anything while usage stands still.
@MainActor
final class ICloudSyncIdleWorkTests: XCTestCase {
    private var directory: URL!
    private let reads = OSAllocatedUnfairLock(initialState: [String]())

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("openusage-icloud-idle-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: - Writing

    func testUnchangedUsageIsRewrittenOnlyOnceAnHour() async throws {
        let mac = try await makeMac()
        let first = try fileContents(mac)

        // A rescan lists the same models in another order and adds the same costs in another order.
        for _ in 0..<11 {
            mac.clock.now += 300
            await mac.refreshAndSync()
        }
        XCTAssertEqual(try fileContents(mac), first)

        mac.clock.now += 300
        await mac.refreshAndSync()
        let heartbeat = try fileContents(mac)
        XCTAssertNotEqual(heartbeat, first)
        XCTAssertEqual(mac.sync.documents.first?.updatedAt.timeIntervalSince(mac.clock.now) ?? 9, 0, accuracy: 1)

        mac.clock.now += 300
        mac.provider.tokens += 1
        await mac.refreshAndSync()
        XCTAssertNotEqual(try fileContents(mac), heartbeat, "new usage is written right away")
    }

    func testMissingOrForeignFileIsRestoredThoughUsageIsUnchanged() async throws {
        let mac = try await makeMac()
        try FileManager.default.removeItem(at: fileURL(mac.sync.deviceID))
        await mac.sync.reload()
        mac.clock.now += 300
        await mac.refreshAndSync()
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL(mac.sync.deviceID).path))

        // Another Mac cloned from this one writes the same file.
        try await write(document(mac.sync.deviceID, tokens: 999, updatedAt: mac.clock.now))
        await mac.sync.reload()
        mac.clock.now += 300
        await mac.refreshAndSync()
        XCTAssertEqual(mac.sync.documents.first?.providers["claude"]?.series.daily.first?.totalTokens, 300)
    }

    func testICloudBecomingUnavailableStillShowsAndClearsWhileUsageIsUnchanged() async throws {
        let available = OSAllocatedUnfairLock(initialState: true)
        let directory = directory!
        let mac = try await makeMac(container: { available.withLock { $0 } ? directory : nil })

        available.withLock { $0 = false }
        await mac.refreshAndSync()
        XCTAssertEqual(mac.sync.serviceError, ICloudUsageSyncError.unavailable.localizedDescription)

        available.withLock { $0 = true }
        await mac.refreshAndSync()
        XCTAssertNil(mac.sync.serviceError)
    }

    func testOnlyOrderAndRoundingNoiseCountAsTheSameUsage() {
        let base = document("mac", tokens: 100)
        XCTAssertTrue(base.hasSameUsage(as: document("mac", tokens: 100, reversed: true, updatedAt: .distantFuture)))

        func changed(_ edit: (inout UsageHistoryDocument) -> Void) -> UsageHistoryDocument {
            var copy = base
            edit(&copy)
            return copy
        }
        let edits: [UsageHistoryDocument] = [
            document("mac", tokens: 101),
            changed { $0.deviceName = "Renamed" },
            changed { $0.identities = ["claude": "account|org"] },
            changed { $0.providers["grok"] = $0.providers["claude"] },
            changed { $0.providers["claude"]?.series.daily[0].costUSD? += 0.01 },
            changed { $0.providers["claude"]?.series.daily[0].costUSD = nil },
            changed { $0.providers["claude"]?.modelUsage?.daily[0].models[0].model = "other" },
            changed { $0.providers["claude"]?.unknownModelsByDay = ["2026-07-16": ["new"]] },
        ]
        for edit in edits { XCTAssertFalse(base.hasSameUsage(as: edit)) }
    }

    // MARK: - Reading

    func testReloadReadsOnlyFilesThatChanged() async throws {
        let store = makeFileStore()
        for id in ["a", "b", "c"] { try await write(document(id, tokens: 1)) }

        var loaded = try await store.loadDocuments()
        XCTAssertEqual(loaded.documents.count, 3)
        XCTAssertEqual(takeReads(), ["a.json", "b.json", "c.json"])

        loaded = try await store.loadDocuments()
        XCTAssertEqual(loaded.documents.count, 3)
        XCTAssertEqual(takeReads(), [])

        try await write(document("b", tokens: 22))
        loaded = try await store.loadDocuments()
        XCTAssertEqual(takeReads(), ["b.json"])
        XCTAssertEqual(loaded.documents.first { $0.deviceID == "b" }?.providers["claude"]?.series.daily.first?.totalTokens, 66)

        try FileManager.default.removeItem(at: fileURL("a"))
        loaded = try await store.loadDocuments()
        XCTAssertEqual(Set(loaded.documents.map(\.deviceID)), ["b", "c"])
        XCTAssertEqual(takeReads(), [])
    }

    func testBrokenFileIsReadAgainUntilItRecovers() async throws {
        let store = makeFileStore()
        try await write(document("a", tokens: 1))
        let valid = try Data(contentsOf: fileURL("a"))
        try Data("{".utf8).write(to: fileURL("a"))

        for _ in 0..<2 {
            let broken = try await store.loadDocuments()
            XCTAssertEqual(broken.invalidFileMessages.count, 1)
            XCTAssertEqual(takeReads(), ["a.json"])
        }
        try valid.write(to: fileURL("a"))
        let recovered = try await store.loadDocuments()
        XCTAssertEqual(recovered.documents.count, 1)
        XCTAssertTrue(recovered.invalidFileMessages.isEmpty)
    }

    // MARK: - Rendering

    func testUnchangedPeersDoNotRenderAgain() async throws {
        let mac = try await makeMac()
        let peer = document("peer", tokens: 50, updatedAt: mac.clock.now)
        let other = document("other", tokens: 5, updatedAt: mac.clock.now)
        let store = mac.dataStore
        store.setPeerHistoryDocuments([peer, other], ownDeviceID: "me")

        XCTAssertFalse(rendersAgain(store) { store.setPeerHistoryDocuments([other, peer], ownDeviceID: "me") })
        let newer = document("peer", tokens: 51, updatedAt: mac.clock.now.addingTimeInterval(1))
        XCTAssertTrue(rendersAgain(store) { store.setPeerHistoryDocuments([other, newer], ownDeviceID: "me") })
    }

    func testCardFedOnlyByAnIdlePeerIsNotCalledOutdatedBetweenHourlyRewrites() {
        let clock = Clock()
        let provider = ScanningProvider(clock: clock)
        let store = WidgetDataStore(
            registry: .from([provider]), providers: [provider],
            cache: ProviderSnapshotCache(userDefaults: makeScratchDefaults(), storageKey: "snapshots"),
            defaults: makeScratchDefaults(), now: { clock.now }
        )

        store.setPeerHistoryDocuments([document("peer", tokens: 1, updatedAt: clock.now - 3_500)], ownDeviceID: "me")
        XCTAssertNil(store.stalenessHint(for: "claude"))

        store.setPeerHistoryDocuments([document("peer", tokens: 1, updatedAt: clock.now - 7_200)], ownDeviceID: "me")
        XCTAssertNotNil(store.stalenessHint(for: "claude"))
    }

    // MARK: - Helpers

    private final class Clock { var now = Date() }

    private final class ScanningProvider: ProviderRuntime {
        let provider = Provider(id: "claude", displayName: "Claude", icon: .providerMark("claude"))
        let widgetDescriptors: [WidgetDescriptor]
        let clock: Clock
        var tokens = 100
        private var scans = 0

        init(clock: Clock) {
            self.clock = clock
            widgetDescriptors = [
                .usageTrend(provider: provider)
                    .exportingHistory(scope: .machineLocal, estimatedCost: true, sourceNote: "From logs"),
            ]
        }

        func refresh() async -> ProviderSnapshot {
            scans += 1
            return ProviderSnapshot(
                providerID: "claude", displayName: "Claude", lines: [], refreshedAt: clock.now,
                usageHistory: Self.history(tokens: tokens, reversed: scans.isMultiple(of: 2))
            )
        }

        static func history(tokens: Int, reversed: Bool) -> ProviderUsageHistory {
            let day = DailyUsageAccumulator.dayKey(from: Date())
            let costs = [0.1, 0.2, 0.3]
            let models = zip(["haiku", "opus", "sonnet"], costs).map {
                ModelUsageEntry(model: $0, totalTokens: tokens, costUSD: $1)
            }
            return ProviderUsageHistory(
                series: DailyUsageSeries(daily: [DailyUsageEntry(
                    date: day, totalTokens: tokens * 3,
                    costUSD: (reversed ? costs.reversed() : costs).reduce(0, +)
                )]),
                modelUsage: ModelUsageSeries(daily: [
                    DailyModelUsageEntry(date: day, models: reversed ? models.reversed() : models),
                ])
            )
        }
    }

    private struct Mac {
        let clock: Clock
        let provider: ScanningProvider
        let dataStore: WidgetDataStore
        let sync: ICloudUsageSyncStore

        @MainActor func refreshAndSync() async {
            await dataStore.refreshAll(force: true)
            await sync.writeNow()
        }
    }

    private struct FixedDeviceID: ICloudDeviceIDStoring {
        let id = UUID().uuidString.lowercased()
        func readDeviceID() throws -> String? { id }
        func writeDeviceID(_ deviceID: String) throws {}
    }

    private func makeMac(container: (@Sendable () -> URL?)? = nil) async throws -> Mac {
        let clock = Clock()
        let provider = ScanningProvider(clock: clock)
        let defaults = makeScratchDefaults()
        defaults.set(true, forKey: "openusage.icloudSync.enabled.v1")
        let dataStore = WidgetDataStore(
            registry: .from([provider]), providers: [provider],
            cache: ProviderSnapshotCache(userDefaults: defaults, storageKey: "snapshots"),
            defaults: defaults, now: { clock.now }
        )
        await dataStore.refreshAll(force: true)
        let sync = ICloudUsageSyncStore(
            dataStore: dataStore, defaults: defaults, fileStore: makeFileStore(container: container),
            deviceIDStore: FixedDeviceID(), observesMetadataChanges: false, now: { clock.now }
        )
        dataStore.onLocalHistoryChanged = nil
        let mac = Mac(clock: clock, provider: provider, dataStore: dataStore, sync: sync)
        for _ in 0..<500 where sync.documents.isEmpty || sync.isSyncing {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertEqual(sync.documents.count, 1)
        return mac
    }

    private func makeFileStore(container: (@Sendable () -> URL?)? = nil) -> ICloudUsageHistoryFileStore {
        let directory = directory!
        return ICloudUsageHistoryFileStore(container: container ?? { directory }, read: { [reads] url in
            reads.withLock { $0.append(url.lastPathComponent) }
            return try Data(contentsOf: url)
        })
    }

    private func write(_ document: UsageHistoryDocument) async throws {
        try await makeFileStore().write(document)
    }

    private func takeReads() -> [String] {
        reads.withLock { reads in
            defer { reads = [] }
            return reads.sorted()
        }
    }

    private func fileURL(_ deviceID: String) -> URL {
        directory.appendingPathComponent("OpenUsage/History/v1/\(deviceID).json")
    }

    private func fileContents(_ mac: Mac) throws -> Data {
        try Data(contentsOf: fileURL(mac.sync.deviceID))
    }

    private func document(
        _ deviceID: String, tokens: Int, reversed: Bool = false, updatedAt: Date = Date()
    ) -> UsageHistoryDocument {
        UsageHistoryDocument(
            deviceID: deviceID, deviceName: "Mac", updatedAt: updatedAt,
            providers: ["claude": ScanningProvider.history(tokens: tokens, reversed: reversed)]
        )
    }

    private func rendersAgain(_ store: WidgetDataStore, _ change: () -> Void) -> Bool {
        let changed = OSAllocatedUnfairLock(initialState: false)
        // Every render assigns this one, and unlike `snapshots` it announces even an equal value.
        withObservationTracking { _ = store.remoteOnlySpend } onChange: { changed.withLock { $0 = true } }
        change()
        return changed.withLock { $0 }
    }
}
