import AppKit
import XCTest
@testable import OpenUsage

/// A refresh that failed offline must be retried when the network returns, not one interval later.
@MainActor
final class NetworkRecoveryTests: XCTestCase {
    private var loop: Task<Void, Never>?

    override func tearDown() async throws {
        loop?.cancel()
        await loop?.value
    }

    func testAProviderThatFailedOfflineRefreshesWhenTheNetworkReturns() async {
        let runtime = makeRuntime([offline, ok])
        let store = makeStore([runtime])
        let network = startLoop(store)
        network.pathChanged(isUsable: false)
        let failed = await waitUntil { store.errorMessage(for: "test") != nil }
        XCTAssertTrue(failed)

        network.pathChanged(isUsable: true)

        let recovered = await waitUntil { store.snapshots["test"] != nil }
        XCTAssertTrue(recovered, "the retry must not wait out the refresh interval")
        XCTAssertNil(store.errorMessage(for: "test"))
        XCTAssertEqual(runtime.refreshCount, 2)
    }

    func testARecoveryDuringARunningPassIsNotLost() async {
        let runtime = GatedRuntime(first: offline, then: ok)
        let store = makeStore([runtime])
        let network = startLoop(store, reportDelays: [.zero])
        network.pathChanged(isUsable: false)
        let started = await waitUntil { runtime.refreshCount == 1 }
        XCTAssertTrue(started)

        network.pathChanged(isUsable: true)
        try? await Task.sleep(for: .milliseconds(50))
        runtime.finishFirst()

        let recovered = await waitUntil { store.snapshots["test"] != nil }
        XCTAssertTrue(recovered, "a request that started offline and failed after the recovery must be retried")
    }

    func testOnlyProvidersThatFailedOfflineAreRetried() async {
        let unreachable = makeRuntime([offline, ok])
        let loggedOut = makeRuntime([.error(provider: provider("out"), message: "Not logged in", category: .notLoggedIn)], id: "out")
        let healthy = makeRuntime([ok(for: "fine")], id: "fine")
        let store = makeStore([unreachable, loggedOut, healthy])
        let network = startLoop(store)
        network.pathChanged(isUsable: false)
        let settled = await waitUntil { store.lastRefreshAt != nil }
        XCTAssertTrue(settled)

        network.pathChanged(isUsable: true)
        let recovered = await waitUntil { store.snapshots["test"] != nil }
        XCTAssertTrue(recovered)
        network.pathChanged(isUsable: false)
        network.pathChanged(isUsable: true)
        try? await Task.sleep(for: .milliseconds(100))

        XCTAssertEqual(unreachable.refreshCount, 2)
        XCTAssertEqual(loggedOut.refreshCount, 1)
        XCTAssertEqual(healthy.refreshCount, 1)
    }

    func testReportsOnlyARealRecoveryAndStopsWhenTheConnectionDropsAgain() async {
        var reports = 0
        let network = NetworkRecoveryMonitor(monitor: nil, reportDelays: [.milliseconds(100), .milliseconds(1)])
        network.start { reports += 1 }
        defer { network.stop() }

        network.pathChanged(isUsable: true)
        try? await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(reports, 0, "the first update only says the app started online")

        network.pathChanged(isUsable: false)
        network.pathChanged(isUsable: true)
        network.pathChanged(isUsable: false)
        try? await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(reports, 0, "a connection that drops again at once is not a recovery")

        network.pathChanged(isUsable: true)
        let reportedTwice = await waitUntil { reports == 2 }
        XCTAssertTrue(reportedTwice)
    }

    func testWakingFromSleepReportsOnlyWhileOnline() async {
        var reports = 0
        let center = NotificationCenter()
        let network = NetworkRecoveryMonitor(monitor: nil, workspaceCenter: center, reportDelays: [.zero])
        network.start { reports += 1 }

        network.pathChanged(isUsable: false)
        center.post(name: NSWorkspace.didWakeNotification, object: nil)
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(reports, 0)

        network.pathChanged(isUsable: true)
        let recovered = await waitUntil { reports == 1 }
        XCTAssertTrue(recovered)
        center.post(name: NSWorkspace.didWakeNotification, object: nil)
        let woke = await waitUntil { reports == 2 }
        XCTAssertTrue(woke)

        network.stop()
        center.post(name: NSWorkspace.didWakeNotification, object: nil)
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(reports, 2)
    }

    func testARawConnectionErrorCountsAsOffline() {
        let snapshot = ProviderSnapshot.error(provider: provider("test"), error: URLError(.notConnectedToInternet))
        XCTAssertEqual(snapshot.errorCategory, .network)
    }

    // MARK: - Helpers

    private func waitUntil(_ condition: () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(5)
        while !condition() {
            guard Date() < deadline else { return false }
            try? await Task.sleep(for: .milliseconds(5))
        }
        return true
    }

    private var offline: ProviderSnapshot {
        .error(provider: provider("test"), error: URLError(.notConnectedToInternet))
    }
    private var ok: ProviderSnapshot { ok(for: "test") }

    private func ok(for id: String) -> ProviderSnapshot {
        ProviderSnapshot(
            providerID: id, displayName: id,
            lines: [.progress(label: "Session", used: 42, limit: 100, format: .percent)]
        )
    }

    private func provider(_ id: String) -> Provider {
        Provider(id: id, displayName: id, icon: .providerMark("codex"))
    }

    private func makeRuntime(_ snapshots: [ProviderSnapshot], id: String = "test") -> SequenceProviderRuntime {
        SequenceProviderRuntime(provider: provider(id), descriptors: [], snapshots: snapshots)
    }

    private func makeStore(_ runtimes: [any ProviderRuntime]) -> WidgetDataStore {
        let suite = "NetworkRecoveryTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        addTeardownBlock { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        return WidgetDataStore(
            registry: WidgetRegistry(providers: runtimes.map(\.provider), descriptors: []),
            providers: runtimes,
            cache: ProviderSnapshotCache(userDefaults: defaults, storageKey: "snapshots"),
            defaults: defaults
        )
    }

    private func startLoop(
        _ store: WidgetDataStore, reportDelays: [Duration] = [.milliseconds(1), .milliseconds(1)]
    ) -> NetworkRecoveryMonitor {
        let network = NetworkRecoveryMonitor(monitor: nil, reportDelays: reportDelays)
        loop = AppContainer.startPeriodicRefresh(dataStore: store, network: network)
        return network
    }
}

@MainActor
private final class GatedRuntime: ProviderRuntime {
    let provider = Provider(id: "test", displayName: "test", icon: .providerMark("codex"))
    let widgetDescriptors: [WidgetDescriptor] = []
    private let first: ProviderSnapshot
    private let then: ProviderSnapshot
    private var gate: CheckedContinuation<Void, Never>?
    private(set) var refreshCount = 0

    init(first: ProviderSnapshot, then: ProviderSnapshot) {
        self.first = first
        self.then = then
    }

    func refresh() async -> ProviderSnapshot {
        refreshCount += 1
        guard refreshCount == 1 else { return then }
        await withCheckedContinuation { gate = $0 }
        return first
    }

    func finishFirst() { gate?.resume(); gate = nil }
}
