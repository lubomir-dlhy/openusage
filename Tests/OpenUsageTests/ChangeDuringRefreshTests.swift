import XCTest
@testable import OpenUsage

/// A provider or account the user changes while a refresh is running must not wait for that refresh.
@MainActor
final class ChangeDuringRefreshTests: XCTestCase {
    func testAProviderTurnedOnDuringARunningBatchIsFetchedRightAway() async {
        let slow = GatedRuntime(id: "slow"), added = GatedRuntime(id: "added")
        let defaults = makeDefaults()
        let enablement = ProviderEnablementStore(defaults: defaults)
        enablement.seedEnabledProviders(["slow"])
        let store = makeStore([slow, added], enablement: enablement, defaults: defaults)
        enablement.onProviderEnabled = { store.providerWasEnabled($0) }
        let batch = Task { await store.refreshAll() }
        await waitUntil { slow.refreshCount == 1 }

        enablement.setEnabled(true, for: "added")
        await waitUntil { added.refreshCount == 1 }
        added.finish()
        await waitUntil { store.snapshots["added"] != nil }

        XCTAssertNotNil(store.snapshots["added"], "the new provider must not wait for the slowest one")
        XCTAssertNil(store.snapshots["slow"])
        slow.finish()
        await batch.value
        // The refresh loop still gets the enablement change afterwards.
        await store.refreshAll()
        XCTAssertEqual(added.refreshCount, 1, "the follow-up pass must not fetch it again")
        XCTAssertEqual(slow.refreshCount, 1)
    }

    func testAProviderTurnedOnWhileIdleIsLeftToTheRefreshLoop() async {
        let runtime = GatedRuntime(id: "added")
        let store = makeStore([runtime], defaults: makeDefaults())

        store.providerWasEnabled("added")
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(runtime.refreshCount, 0)
    }

    func testASecondAccountAppearsWhileTheFirstIsStillRefreshing() async {
        let defaults = makeDefaults()
        let accounts = AccountsStore(defaults: defaults)
        let registry = WidgetRegistry.from(ProviderCatalog.make(accounts: accounts, defaults: defaults))
        let layout = LayoutStore(registry: registry, defaults: defaults)
        let store = WidgetDataStore(
            registry: registry, providers: [],
            cache: ProviderSnapshotCache(userDefaults: defaults, storageKey: "snapshots"),
            defaults: defaults, isProviderEnabled: { _ in false }
        )
        var started = 0
        var finish: [CheckedContinuation<Void, Never>] = []
        let observer = AppContainer.startAccountsObserver(
            accounts: accounts, claudeCards: [], defaultClaudeExtraLogRoots: [], defaultClaudeConfigDirs: [],
            claudeIdentityKeys: [:], layout: layout, dataStore: store, onRebuild: { _ in },
            refresh: { _ in
                started += 1
                await withCheckedContinuation { finish.append($0) }
            }
        )
        defer {
            observer.cancel()
            finish.forEach { $0.resume() }
        }
        // The observer subscribes when its task first runs.
        await waitUntil {
            if started == 0 { NotificationCenter.default.post(name: AccountsStore.didChangeNotification, object: nil) }
            return started > 0
        }

        let added = accounts.addAccount(providerID: "claude", label: "Work", configDir: "/nonexistent/work")
        await waitUntil { layout.registry.provider(id: added.id) != nil }
        XCTAssertNotNil(layout.registry.provider(id: added.id), "the card must not wait for the running refresh")

        accounts.removeAccount(id: added.id)
        await waitUntil { layout.registry.provider(id: added.id) == nil }
        XCTAssertNil(layout.registry.provider(id: added.id))
    }

    func testACardRemovedDuringItsRefreshLeavesNothingBehind() async {
        let runtime = GatedRuntime(id: "removed")
        let store = makeStore([runtime], defaults: makeDefaults())
        let refresh = Task { await store.refresh(providerID: "removed") }
        await waitUntil { runtime.refreshCount == 1 }

        store.updateProviders(registry: WidgetRegistry(providers: [], descriptors: []), providers: [])
        runtime.finish()

        let outcome = await refresh.value
        XCTAssertEqual(outcome, .skipped)
        XCTAssertTrue(store.localSnapshots.isEmpty)
        XCTAssertTrue(store.snapshots.isEmpty)
    }

    // MARK: - Helpers

    private func waitUntil(_ condition: () -> Bool) async {
        let deadline = Date().addingTimeInterval(3)
        while !condition(), Date() < deadline {
            try? await Task.sleep(for: .milliseconds(5))
        }
    }

    private func makeDefaults() -> UserDefaults {
        let suite = "ChangeDuringRefreshTests.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        return UserDefaults(suiteName: suite)!
    }

    private func makeStore(
        _ runtimes: [GatedRuntime], enablement: ProviderEnablementStore? = nil, defaults: UserDefaults
    ) -> WidgetDataStore {
        WidgetDataStore(
            registry: WidgetRegistry(providers: runtimes.map(\.provider), descriptors: []),
            providers: runtimes,
            cache: ProviderSnapshotCache(userDefaults: defaults, storageKey: "snapshots"),
            defaults: defaults,
            isProviderEnabled: { enablement?.isEnabled($0) ?? true }
        )
    }
}

@MainActor
private final class GatedRuntime: ProviderRuntime {
    let provider: Provider
    let widgetDescriptors: [WidgetDescriptor] = []
    private var gate: CheckedContinuation<Void, Never>?
    private(set) var refreshCount = 0

    init(id: String) {
        provider = Provider(id: id, displayName: id, icon: .providerMark("codex"))
    }

    func refresh() async -> ProviderSnapshot {
        refreshCount += 1
        await withCheckedContinuation { gate = $0 }
        return ProviderSnapshot(
            providerID: provider.id, displayName: provider.displayName,
            lines: [.progress(label: "Session", used: 42, limit: 100, format: .percent)]
        )
    }

    func finish() { gate?.resume(); gate = nil }
}
