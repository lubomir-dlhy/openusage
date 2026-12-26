import Foundation

/// The login-shell facts identity resolution depends on (provider home overrides and OAuth endpoint
/// switches), persisted after every successful shell capture. Shell exports change ~never between
/// launches, so `ProcessEnvironmentReader` PINS these keys to the persisted facts for the whole
/// session: every reader sees the same values no matter when the async login-shell capture lands,
/// and a slow shell can't make an exported override read as "not set". A changed export applies
/// from the next launch. Only a genuinely first launch (no snapshot yet) has nothing to pin.
struct ShellEnvironmentSnapshot: Codable, Equatable, Sendable {
    /// Identity-relevant, non-secret configuration variables. Secrets (API keys, tokens) must never
    /// be added here — the snapshot lives in UserDefaults as plain text.
    static let capturedKeys = [
        "CLAUDE_CONFIG_DIR", "CODEX_HOME", "XDG_CONFIG_HOME", "XSWAP_HOME", "XDG_DATA_HOME",
        "PI_CODING_AGENT_DIR",
        "USER_TYPE", "USE_LOCAL_OAUTH", "USE_STAGING_OAUTH",
        "CLAUDE_LOCAL_OAUTH_API_BASE", "CLAUDE_CODE_CUSTOM_OAUTH_URL",
    ]

    /// Captured values. A key absent here was verifiably NOT exported at capture time — that absence
    /// is a cached fact too: the reader stops here, so an absent key reads as "no override".
    var values: [String: String]
    var capturedAt: Date

    /// Values for every captured key as the (warm) login-shell layer reports them, or `nil` when the
    /// capture failed — a real login shell always exports PATH/HOME, so an empty capture means the
    /// spawn or parse failed and its "facts" must not be persisted.
    static func current(
        shellEnvironment: LoginShellEnvironment = .shared,
        capturedAt: Date = Date()
    ) -> ShellEnvironmentSnapshot? {
        guard shellEnvironment.capturedSuccessfully else { return nil }
        var values: [String: String] = [:]
        for key in capturedKeys {
            if let value = shellEnvironment.value(for: key) { values[key] = value }
        }
        return ShellEnvironmentSnapshot(values: values, capturedAt: capturedAt)
    }
}

extension ShellEnvironmentSnapshot {
    /// The facts in a finished shell run, or `nil` when it failed (see `current`).
    init?(environment: [String: String], capturedAt: Date = Date()) {
        guard !environment.isEmpty else { return nil }
        self.init(
            values: environment.filter { Self.capturedKeys.contains($0.key) && !$0.value.isEmpty },
            capturedAt: capturedAt
        )
    }
}

/// UserDefaults persistence for the snapshot (`openusage.shellEnvSnapshot.v3`). A class so the
/// post-launch refresh task can carry it across actors; UserDefaults itself is thread-safe.
final class ShellEnvironmentSnapshotStore: @unchecked Sendable {
    // v2 captures Swap location keys, v3 pi's folder. Older snapshots cannot establish their absence;
    // ignoring them makes startup capture the shell before account discovery on the first upgraded launch.
    static let storageKey = "openusage.shellEnvSnapshot.v3"

    /// The snapshot as it existed at process start, decoded once and memoized (a `static let` is
    /// thread-safe lazy). `ProcessEnvironmentReader` consults this on every identity-key read, so it
    /// must not re-hit UserDefaults each time. Deliberately frozen for the process lifetime — that
    /// freeze IS the session pin; the refresh task's newer facts apply from the next launch.
    static let launchSnapshot: ShellEnvironmentSnapshot? =
        ShellEnvironmentSnapshotStore(defaults: .standard).load()

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    func load() -> ShellEnvironmentSnapshot? {
        guard let data = defaults.data(forKey: Self.storageKey) else { return nil }
        guard let snapshot = try? JSONDecoder().decode(ShellEnvironmentSnapshot.self, from: data) else {
            AppLog.warn(.config, "shell-environment snapshot was undecodable; discarding it")
            defaults.removeObject(forKey: Self.storageKey)
            return nil
        }
        return snapshot
    }

    func save(_ snapshot: ShellEnvironmentSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else {
            AppLog.error(.config, "failed to encode shell-environment snapshot; keeping the previous one")
            return
        }
        defaults.set(data, forKey: Self.storageKey)
    }

    /// Wait (off-main, bounded by the capture's own subprocess timeout) for the login-shell capture
    /// kicked off by `prewarm()`, then persist a fresh snapshot of its facts, even when it finished too
    /// late for this session. A failed capture persists nothing — the previous snapshot's facts stay in
    /// place. Callers retain the task and cancel it on teardown.
    func startRefreshTask(shellEnvironment: LoginShellEnvironment = .shared) -> Task<Void, Never> {
        Task.detached(priority: .utility) { [self] in
            guard let snapshot = ShellEnvironmentSnapshot(environment: await shellEnvironment.finishedEnvironment()) else {
                AppLog.warn(.config, "login-shell capture failed; keeping the previous shell-environment snapshot")
                return
            }
            let previous = load()
            save(snapshot)
            if let previous, previous.values != snapshot.values {
                AppLog.info(.config, "shell-environment snapshot changed since the last capture; launch-time readers pick it up next launch")
            }
        }
    }
}
