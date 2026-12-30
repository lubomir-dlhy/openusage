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
            codex: CodexAccountDiscovery(), claudeIdentityKeys: [:], layout: layout, dataStore: store, onRebuild: { _ in },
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

    func testAnAccountEditKeepsFoundCodexCardsAndTheirSavedNumbers() async throws {
        let defaults = makeDefaults()
        let accounts = AccountsStore(defaults: defaults)
        let codex = CodexAccountDiscovery(cards: try ["a", "b"].map { name in
            CodexAccountCard(
                id: "codex@\(name)",
                identity: try XCTUnwrap(CodexAccountIdentity(accountID: name, email: "\(name)@example.com")),
                displayName: name, authHomes: ["/nonexistent/\(name)"], writableAuthHomes: [],
                piCredentialSources: [], claimsPiUsage: false
            )
        })
        let ids = codex.cards.map(\.id)
        let cache = ProviderSnapshotCache(userDefaults: defaults, storageKey: "snapshots")
        for id in ids {
            cache.store(ProviderSnapshot(
                providerID: id, displayName: id,
                lines: [.progress(label: "Session", used: 42, limit: 100, format: .percent)]
            ))
        }
        let providers = ProviderCatalog.make(accounts: accounts, defaults: defaults, codex: codex)
        let registry = WidgetRegistry.from(providers)
        let layout = LayoutStore(registry: registry, defaults: defaults)
        let store = WidgetDataStore(
            registry: registry, providers: providers, cache: cache,
            defaults: defaults, isProviderEnabled: { _ in false }
        )
        var rebuilds = 0
        let observer = AppContainer.startAccountsObserver(
            accounts: accounts, claudeCards: [], defaultClaudeExtraLogRoots: [], defaultClaudeConfigDirs: [],
            codex: codex, claudeIdentityKeys: [:], layout: layout, dataStore: store,
            onRebuild: { _ in rebuilds += 1 }, refresh: { _ in }
        )
        defer { observer.cancel() }
        await waitUntil {
            if rebuilds == 0 { NotificationCenter.default.post(name: AccountsStore.didChangeNotification, object: nil) }
            return rebuilds > 0
        }

        let added = accounts.addAccount(providerID: "claude", label: "Work", configDir: "/nonexistent/work")
        await waitUntil { layout.registry.provider(id: added.id) != nil }
        accounts.removeAccount(id: added.id)
        await waitUntil { layout.registry.provider(id: added.id) == nil }

        let saved = ProviderSnapshotCache(userDefaults: defaults, storageKey: "snapshots").loadSnapshots(providerIDs: ids)
        for id in ids {
            XCTAssertNotNil(layout.registry.provider(id: id), "\(id) must keep its card")
            XCTAssertEqual(used(store, id), 42)
            XCTAssertNotNil(saved[id], "\(id) must keep its saved numbers")
        }
    }

    func testAReplacedAccountIsNotRetriedForTheOldAccountsOfflineFailure() async {
        let old = OfflineRuntime(id: "claude#1", loginSource: "/work")
        let new = OfflineRuntime(id: "claude#1", loginSource: "/private")
        let store = WidgetDataStore(
            registry: WidgetRegistry(providers: [old.provider], descriptors: []), providers: [old],
            cache: ProviderSnapshotCache(userDefaults: makeDefaults(), storageKey: "snapshots"),
            defaults: makeDefaults()
        )
        await store.refresh(providerID: "claude#1")
        XCTAssertTrue(store.shouldRetryOnNetworkRecovery)

        store.updateProviders(registry: WidgetRegistry(providers: [new.provider], descriptors: []), providers: [new])

        XCTAssertFalse(store.shouldRetryOnNetworkRecovery)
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

    func testAReusedAccountIDNeverShowsTheDeletedAccountsNumbers() async {
        let old = GatedRuntime(id: "claude#1", loginSource: "/work", used: 11)
        let new = GatedRuntime(id: "claude#1", loginSource: "/private", used: 22)
        await assertOnlyTheNewAccountIsPublished(old: old, new: new) { store in
            store.updateProviders(registry: WidgetRegistry(providers: [], descriptors: []), providers: [])
            store.updateProviders(registry: WidgetRegistry(providers: [new.provider], descriptors: []), providers: [new])
        }
    }

    func testAChangedConfigFolderNeverShowsTheOldFoldersNumbers() async {
        let old = GatedRuntime(id: "claude#1", loginSource: "/work", used: 11)
        let new = GatedRuntime(id: "claude#1", loginSource: "/private", used: 22)
        await assertOnlyTheNewAccountIsPublished(old: old, new: new) { store in
            store.updateProviders(registry: WidgetRegistry(providers: [new.provider], descriptors: []), providers: [new])
        }
    }

    func testAnAccountWithANewConfigFolderIsFetchedAtOnceDespiteAFreshCache() async {
        let old = GatedRuntime(id: "claude#1", loginSource: "/work", used: 11)
        let new = GatedRuntime(id: "claude#1", loginSource: "/private", used: 22)
        let store = makeStore([old], defaults: makeDefaults())
        let first = Task { await store.refreshAll() }
        await waitUntil { old.refreshCount == 1 }
        old.finish()
        await first.value
        XCTAssertEqual(used(store, "claude#1"), 11)

        store.updateProviders(registry: WidgetRegistry(providers: [new.provider], descriptors: []), providers: [new])
        XCTAssertNil(store.snapshots["claude#1"], "the old folder belongs to another account")
        let next = Task { await store.refreshAll() }
        await waitUntil { new.refreshCount == 1 }
        new.finish()
        await next.value

        XCTAssertEqual(used(store, "claude#1"), 22)
    }

    func testAFailedFetchOfTheOldAccountLeavesNoErrorOnTheNewOne() async {
        let old = GatedRuntime(id: "claude#1", loginSource: "/work")
        let new = GatedRuntime(id: "claude#1", loginSource: "/private", used: 22)
        let store = makeStore([old], defaults: makeDefaults(), timeout: 0.05)
        let oldRefresh = Task { await store.refresh(providerID: "claude#1") }
        await waitUntil { old.refreshCount == 1 }

        store.updateProviders(registry: WidgetRegistry(providers: [new.provider], descriptors: []), providers: [new])

        let outcome = await oldRefresh.value
        XCTAssertEqual(outcome, .skipped)
        XCTAssertNil(store.errorMessage(for: "claude#1"))
        old.finish()
    }

    func testALabelEditKeepsEveryRunningFetch() async {
        let before = [GatedRuntime(id: "claude#1", loginSource: "/work", used: 11), GatedRuntime(id: "codex", used: 12)]
        let after = [GatedRuntime(id: "claude#1", loginSource: "/work"), GatedRuntime(id: "codex")]
        let store = makeStore(before, defaults: makeDefaults())
        let batch = Task { await store.refreshAll() }
        await waitUntil { before.allSatisfy { $0.refreshCount == 1 } }

        // Any account edit replaces every runtime.
        store.updateProviders(registry: WidgetRegistry(providers: after.map(\.provider), descriptors: []), providers: after)
        await store.refreshAll()
        XCTAssertEqual(store.refreshingProviderIDs, ["claude#1", "codex"])
        before.forEach { $0.finish() }
        await batch.value

        XCTAssertEqual(used(store, "claude#1"), 11)
        XCTAssertEqual(used(store, "codex"), 12)
        XCTAssertEqual(after.map(\.refreshCount), [0, 0], "nothing may be fetched twice")
    }

    func testOnlyTheConfigFolderIsAnAccountsLoginSource() {
        var account = ProviderAccount(id: "claude#1", providerID: "claude", label: "A", configDir: "/work")
        let original = ClaudeProvider(account: account).loginSource
        account.label = "B"
        account.colorHex = "FF9F0A"
        XCTAssertEqual(ClaudeProvider(account: account).loginSource, original)
        account.configDir = "/private"
        XCTAssertNotEqual(ClaudeProvider(account: account).loginSource, original)

        let codex = ProviderAccount(id: "codex#1", providerID: "codex", label: nil, configDir: "/work")
        XCTAssertEqual(CodexProvider(account: codex).loginSource, "/work")
    }

    /// Replaces `old` by `new` in the middle of a batch, then lets `old` finish first.
    private func assertOnlyTheNewAccountIsPublished(
        old: GatedRuntime, new: GatedRuntime, change: (WidgetDataStore) -> Void
    ) async {
        let id = old.provider.id
        let defaults = makeDefaults()
        let store = makeStore([old], defaults: defaults)
        let batch = Task { await store.refreshAll() }
        await waitUntil { old.refreshCount == 1 }
        old.showMeters()

        change(store)
        let next = Task { await store.refreshAll() }
        await waitUntil { new.refreshCount == 1 }
        XCTAssertEqual(new.refreshCount, 1, "the new account must be fetched at once")

        old.showMeters()
        old.finish()
        await batch.value
        try? await Task.sleep(for: .milliseconds(30))
        XCTAssertNil(shown(store, id), "early meters of the old account")
        XCTAssertNil(store.snapshots[id])
        XCTAssertNil(store.localSnapshots[id])
        XCTAssertNil(ProviderSnapshotCache(userDefaults: defaults, storageKey: "snapshots").loadSnapshots(providerIDs: [id])[id])
        XCTAssertTrue(store.refreshingProviderIDs.contains(id), "the mark belongs to the new account's fetch")
        await store.refreshAll()
        XCTAssertEqual(new.refreshCount, 1, "nothing may be fetched twice")

        new.finish()
        await next.value
        XCTAssertEqual(used(store, id), 22)
        XCTAssertTrue(store.refreshingProviderIDs.isEmpty)
    }

    private func used(_ store: WidgetDataStore, _ id: String) -> Double? {
        guard case .progress(_, let used, _, _, _, _, _)? = store.snapshots[id]?.lines.first else { return nil }
        return used
    }

    /// The number the card shows right now, early meters included.
    private func shown(_ store: WidgetDataStore, _ id: String) -> Double? {
        let provider = Provider(id: id, displayName: id, icon: .providerMark("codex"))
        let data = store.data(for: .percent(id: "\(id).session", provider: provider, title: "Session"))
        return data.hasData ? data.used : nil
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
        _ runtimes: [GatedRuntime], enablement: ProviderEnablementStore? = nil, defaults: UserDefaults,
        timeout: TimeInterval = WidgetDataStore.defaultProviderRefreshTimeout
    ) -> WidgetDataStore {
        WidgetDataStore(
            registry: WidgetRegistry(providers: runtimes.map(\.provider), descriptors: []),
            providers: runtimes,
            cache: ProviderSnapshotCache(userDefaults: defaults, storageKey: "snapshots"),
            defaults: defaults,
            isProviderEnabled: { enablement?.isEnabled($0) ?? true },
            providerRefreshTimeout: timeout, earlyMetersDelay: .zero
        )
    }
}

@MainActor
private final class GatedRuntime: ProviderRuntime {
    let provider: Provider
    let widgetDescriptors: [WidgetDescriptor] = []
    private var gate: CheckedContinuation<Void, Never>?
    private(set) var refreshCount = 0

    let loginSource: String?
    private let used: Double
    private var reportMeters: (@MainActor @Sendable ([MetricLine]) -> Void)?

    init(id: String, loginSource: String? = nil, used: Double = 42) {
        provider = Provider(id: id, displayName: id, icon: .providerMark("codex"))
        self.loginSource = loginSource
        self.used = used
    }

    private var lines: [MetricLine] { [.progress(label: "Session", used: used, limit: 100, format: .percent)] }

    func refresh() async -> ProviderSnapshot {
        refreshCount += 1
        reportMeters = ProviderRefreshContext.onMeters
        await withCheckedContinuation { gate = $0 }
        return ProviderSnapshot(providerID: provider.id, displayName: provider.displayName, lines: lines)
    }

    func showMeters() { reportMeters?(lines) }
    func finish() { gate?.resume(); gate = nil }
}

@MainActor
private final class OfflineRuntime: ProviderRuntime {
    let provider: Provider
    let widgetDescriptors: [WidgetDescriptor] = []
    let loginSource: String?

    init(id: String, loginSource: String?) {
        provider = Provider(id: id, displayName: id, icon: .providerMark("codex"))
        self.loginSource = loginSource
    }

    func refresh() async -> ProviderSnapshot {
        ProviderSnapshot.error(provider: provider, error: URLError(.notConnectedToInternet))
    }
}
