import Foundation

public struct UsageReadResult: Sendable {
    public let data: Data
    public let warnings: [String]
}

public enum UsageReaderError: LocalizedError, Sendable {
    case unknownProvider(String)
    case refreshFailed(String)

    public var errorDescription: String? {
        switch self {
        case .unknownProvider(let providerID):
            "Unknown provider: \(providerID)"
        case .refreshFailed(let message):
            "Refresh failed: \(message)"
        }
    }
}

/// One-shot access to the same provider cache and refresh engine used by the menu-bar app.
/// It owns no timer, local server, status item, updater, or other long-lived app service.
@MainActor
public struct UsageReader {
    private let defaults: UserDefaults
    private let historyDirectory: URL?
    private let shellEnvironment: LoginShellEnvironment
    private let assemble: Assemble?
    private let makeProviders: (ProviderAccountAssembly) -> [ProviderRuntime]

    typealias Assemble = (ProviderAccountsStore, ProcessEnvironmentReader) async -> ProviderAccountAssembly

    /// The cache alone can't answer, so the read needs the login shell.
    private struct CacheMiss: Error {}

    /// `bundleIdentifier` names the app whose cache is shared, the same one `userDefaults` belongs to.
    public init(userDefaults: UserDefaults, bundleIdentifier: String) {
        self.init(
            userDefaults: userDefaults,
            historyDirectory: SnapshotHistoryFiles.directory(bundleIdentifier: bundleIdentifier),
            shellEnvironment: .shared,
            assemble: { accounts, environment in
                await ProviderAccountAssembly.make(
                    accountsStore: accounts, environment: environment, waitsForLoginShell: false
                )
            },
            makeProviders: { assembly in
                ProviderCatalog.make(
                    defaults: userDefaults,
                    claudeCards: assembly.claudeCards,
                    defaultClaudeExtraLogRoots: assembly.defaultClaudeExtraLogRoots,
                    defaultClaudeConfigDirs: assembly.defaultClaudeConfigDirs,
                    codex: assembly.codex,
                    claudeIdentityKeys: assembly.identityKeysByCard
                )
            }
        )
    }

    init(userDefaults: UserDefaults, historyDirectory: URL? = nil, providers: [ProviderRuntime]) {
        self.init(
            userDefaults: userDefaults, historyDirectory: historyDirectory,
            shellEnvironment: .shared, assemble: nil, makeProviders: { _ in providers }
        )
    }

    init(
        userDefaults: UserDefaults,
        historyDirectory: URL? = nil,
        shellEnvironment: LoginShellEnvironment,
        assemble: Assemble?,
        makeProviders: @escaping (ProviderAccountAssembly) -> [ProviderRuntime]
    ) {
        self.defaults = userDefaults
        self.historyDirectory = historyDirectory
        self.shellEnvironment = shellEnvironment
        self.assemble = assemble
        self.makeProviders = makeProviders
    }

    /// Kills the login shell if a read is still waiting for it, for a caller that is about to exit.
    public nonisolated static func stopLoginShell() {
        LoginShellEnvironment.shared.stopCapture()
    }

    public func read(providerID requestedProviderID: String? = nil, force: Bool = false) async throws -> UsageReadResult {
        guard let assemble else {
            return try await read(
                providerID: requestedProviderID, force: force, cacheOnly: false,
                accountAssembly: ProviderAccountAssembly(identityKeysByCard: [:])
            )
        }

        // The login shell can take seconds, and a fresh cache needs only the shell facts the app already
        // saved. Trust those just for a read that refreshes nothing and leaves the registry as it is.
        let snapshot = force ? nil : ShellEnvironmentSnapshotStore(defaults: defaults).load()
        var snapshotAssembly: ProviderAccountAssembly?
        if let snapshot {
            let accounts = ProviderAccountsStore(defaults: defaults, isReadOnly: true)
            let registered = accounts.records
            let assembly = await assemble(accounts, ProcessEnvironmentReader(
                shellEnvironment: shellEnvironment, launchSnapshot: { snapshot }, blocksOnShellCapture: false
            ))
            if accounts.records == registered {
                do {
                    return try await read(
                        providerID: requestedProviderID, force: false, cacheOnly: true, accountAssembly: assembly
                    )
                } catch is CacheMiss {
                    snapshotAssembly = assembly
                }
            }
        }

        // The launch account pass (see `ProviderAccountAssembly`): resolves each family's default
        // account so cached snapshots are guarded — and refreshed ones stamped — with the correct
        // account, and finds the extra Claude cards the catalog must build (the CLI must know the
        // same card set as the app, or family matching would answer differently between the two).
        // Skipped when a test injects its own providers — they have no real homes to read.
        //
        // Warm the login-shell capture FIRST (off-main, one bounded subprocess). Identity-relevant
        // keys are pinned to the persisted shell-environment snapshot, but a CLI spawned without the
        // user's shell exports AND without a snapshot (the app never ran here) still needs the live
        // capture warm before the identity read — a MainActor read never triggers the capture itself,
        // so identity would read one home while the providers' off-main reads (which do trigger it)
        // fetch usage from another. From an interactive terminal the capture is redundant but harmless.
        await Task.detached(priority: .userInitiated) { [shellEnvironment] in
            if !shellEnvironment.ensureCaptured() { shellEnvironment.stopCapture() }
        }.value
        let accountAssembly: ProviderAccountAssembly
        // Same shell facts, same accounts: a second pass would only repeat its Keychain reads.
        if let snapshotAssembly,
           ShellEnvironmentSnapshot.current(shellEnvironment: shellEnvironment)?.values == snapshot?.values {
            accountAssembly = snapshotAssembly
        } else {
            accountAssembly = await assemble(
                ProviderAccountsStore(defaults: defaults),
                ProcessEnvironmentReader(shellEnvironment: shellEnvironment, blocksOnShellCapture: false)
            )
        }
        return try await read(
            providerID: requestedProviderID, force: force, cacheOnly: false, accountAssembly: accountAssembly
        )
    }

    private func read(
        providerID requestedProviderID: String?,
        force: Bool,
        cacheOnly: Bool,
        accountAssembly: ProviderAccountAssembly
    ) async throws -> UsageReadResult {
        let providers = makeProviders(accountAssembly)
        let registry = WidgetRegistry.from(providers)
        let knownIDs = Set(registry.providers.map(\.id))
        let enablement = ProviderEnablementStore(defaults: defaults)
        // A requested id names cards by plain string matching — an exact card id, or a family id
        // naming all of that family's cards — mirroring the local HTTP API exactly (see
        // `LocalUsageAPI.State.matchingCardIDs`). Never resolved from runtime state: the same
        // request names the same cards no matter who is logged in or what's enabled.
        let requestedToken = requestedProviderID?.lowercased()
        let matchedIDs: Set<String>? = requestedToken.map { token in
            knownIDs.filter { $0 == token || ProviderAccountID.family(of: $0) == token }
        }
        if let requestedToken, let matchedIDs, matchedIDs.isEmpty {
            if cacheOnly { throw CacheMiss() }
            throw UsageReaderError.unknownProvider(requestedToken)
        }

        let includesProvider: @MainActor (String) -> Bool = { id in
            matchedIDs?.contains(id) ?? enablement.isEnabled(id)
        }
        let cache = ProviderSnapshotCache(
            userDefaults: defaults, historyDirectory: historyDirectory, allowsPersistedFreshness: true
        )
        let allProviderIDs = registry.providers.map(\.id)
        // The same account guard the app applies at launch: an entry that provably belongs to another
        // account (swap since it was written) is never served, and its provider counts as needing a
        // refresh even while the stale entry is TTL-fresh.
        let staleAccountStampIDs = Set(allProviderIDs.filter {
            cache.hasStaleAccountStamp(providerID: $0, currentIdentityKey: accountAssembly.identityKeysByCard[$0])
        })
        let cachedSnapshots = cache.loadSnapshots(providerIDs: allProviderIDs)
            .filter { providerID, _ in !staleAccountStampIDs.contains(providerID) }
        let savedOrder = LayoutPersistence(
            defaults: defaults,
            storageKey: "openusage.layout.v1"
        ).loadProviderOrder() ?? []
        let orderedIDs = registry.orderedProviderIDs(savedOrder: savedOrder)
        let enabledOrderedIDs = orderedIDs.filter(includesProvider)
        let needsRefresh = force || enabledOrderedIDs.contains {
            cache.snapshot(providerID: $0) == nil || staleAccountStampIDs.contains($0)
        }
        if cacheOnly, needsRefresh { throw CacheMiss() }
        var snapshots = cachedSnapshots
        var warnings: [String] = []
        var errors: [String: String] = [:]

        if needsRefresh {
            shellEnvironment.prewarm()
            let dataStore = WidgetDataStore(
                registry: registry,
                providers: providers,
                cache: cache,
                defaults: defaults,
                isProviderEnabled: includesProvider,
                // The CLI shares the app's snapshot cache, so its writes must carry the same account
                // stamp — an unstamped claude/codex entry would be discarded at the app's next launch.
                providerIdentityKeys: accountAssembly.identityKeysByCard
            )
            // `includesProvider` already limits the store to the requested cards.
            await dataStore.refreshAll(force: force)
            if assemble != nil {
                await PersistentJSONLScanCaches.flushPendingWrites()
            }
            snapshots = dataStore.snapshots
            errors = dataStore.providerErrors
            warnings = orderedIDs
                .compactMap { id in errors[id].map { "\(id): \($0)" } }
        }

        // CLI output is human-read: resolve card titles against the persisted account registry so
        // renames show, matching the app's UI and HTTP API. Injected-provider tests use their own
        // defaults suite, so this is a no-op there.
        let accountTitles = ProviderAccountsStore(defaults: defaults).resolvedDisplayNamesByCardID
        let state = LocalUsageAPI.State(
            enabledOrderedIDs: enabledOrderedIDs,
            knownIDs: knownIDs,
            snapshots: snapshots,
            limitDescriptors: registry.limitDescriptorsByProvider,
            errors: errors
        )
        .resolvingDisplayNames(accountTitles)
        let path = requestedToken.map { "/v1/limits/\($0)" } ?? "/v1/limits"
        let response = LocalUsageAPI.respond(method: "GET", path: path, state: state)
        guard let data = response.body else {
            // Unreachable in practice: the token was validated above and the limits routes always
            // produce a body for a known token. Fail loudly rather than print nothing.
            throw UsageReaderError.refreshFailed(warnings.first ?? "local read produced no data")
        }
        return UsageReadResult(data: data, warnings: warnings)
    }

}
