import Foundation

/// A macOS GUI app launched from Finder, the Dock, or `open` inherits only the launchd session
/// environment — not the variables a user exports in their interactive login shell
/// (`~/.zshrc`, `~/.zprofile`, `~/.bash_profile`). Provider keys like `OPENROUTER_API_KEY` live
/// there, so without this they are invisible to a packaged build; they only resolved when the
/// binary was run straight from a terminal during development (which is why "it worked in dev"
/// but not in the shipped beta).
///
/// This captures the login shell environment once, by running the user's `$SHELL` as a login +
/// interactive shell and reading its `env`, then caches the result. `ProcessEnvironmentReader`
/// consults it as a fallback after the process environment, so env-var keys resolve in the
/// bundled app the same way they do from a terminal.
///
/// Threading: the shell runs on its own queue, never under the state lock, so a cache read can't stall
/// behind it. The **main thread** never triggers the capture — it reads whatever is cached and otherwise
/// returns `nil`, so opening a provider's API-key editor before the cache warms can't freeze the UI.
/// Off-main callers (provider refreshes) capture on demand and wait for it up to `readerTimeout`.
/// `prewarm()` kicks the capture at launch so the cache is normally warm before anything reads it.
///
/// A shell slower than `readerTimeout` keeps running up to `captureTimeout`, so its folder settings can
/// be saved for the next launch (see `ShellEnvironmentSnapshotStore`).
final class LoginShellEnvironment: @unchecked Sendable {
    static let shared = LoginShellEnvironment()

    /// Sentinel tokens that bracket our `env` output, so a login shell's banner/MOTD (printed before
    /// our command runs) is discarded instead of mis-parsed as variables.
    private static let beginMarker = "__OPENUSAGE_ENV_BEGIN__"
    private static let endMarker = "__OPENUSAGE_ENV_END__"
    /// When a shell that is still running gets killed.
    static let captureTimeout: TimeInterval = 60
    private static let identityKeys = Set(ShellEnvironmentSnapshot.capturedKeys)

    private let runner: ProcessRunning
    private let stopper: ProcessStopper
    /// Cap the wait so a slow or hanging profile can't stall a launch or a provider refresh.
    private let readerTimeout: TimeInterval
    /// Guards the state below only — held for microseconds, never across the subprocess.
    private let stateLock = NSLock()
    private let finished = DispatchGroup()
    /// Set when the one shell run starts; every reader shares it.
    private var readerDeadline: DispatchTime?
    private var captured: [String: String]?
    private var missedDeadline = false

    init(runner: ProcessRunning? = nil, stopper: ProcessStopper = ProcessStopper(), readerTimeout: TimeInterval = 5) {
        self.runner = runner ?? SystemProcessRunner(stopper: stopper)
        self.stopper = stopper
        self.readerTimeout = readerTimeout
    }

    /// The captured login-shell value for `name`, or `nil` if absent or empty. Never blocks the main
    /// thread on the subprocess: on the main thread it only reads the cache, returning `nil` until the
    /// prewarm fills it; off the main thread it captures on demand if needed.
    func value(for name: String) -> String? {
        if !Thread.isMainThread { waitForCapture() }
        return cachedValue(for: name)
    }

    /// The captured value when available, without spawning or waiting for the login shell.
    func cachedValue(for name: String) -> String? {
        stateLock.withLock {
            // The session already ran without these; picking them up midway would switch homes under it.
            if missedDeadline, Self.identityKeys.contains(name) { return nil }
            return captured?[name]?.nilIfEmpty
        }
    }

    /// Spawn the capture eagerly off the main thread so the first provider refresh (and any UI read)
    /// finds the cache already warm and never blocks on the subprocess. Safe to call more than once.
    func prewarm() {
        startIfNeeded()
    }

    /// Whether a capture completed in time AND yielded a plausible environment. A real login shell always
    /// exports at least `PATH`/`HOME`, so an empty capture means the spawn or parse failed — callers
    /// must not persist facts (like "no overrides exported") derived from it.
    var capturedSuccessfully: Bool {
        stateLock.withLock { !missedDeadline && !(captured ?? [:]).isEmpty }
    }

    /// Off-main only: make sure the one-time capture has actually run (spawning it now if the prewarm
    /// never completed), then report whether it succeeded in time.
    func ensureCaptured() -> Bool {
        if !Thread.isMainThread { waitForCapture() }
        return capturedSuccessfully
    }

    /// Everything the shell exported, however long it took; empty when the capture failed. Suspends
    /// instead of blocking a thread.
    func finishedEnvironment() async -> [String: String] {
        startIfNeeded()
        await withCheckedContinuation { continuation in
            finished.notify(queue: .global(qos: .utility)) { continuation.resume() }
        }
        return stateLock.withLock { captured ?? [:] }
    }

    /// Kill a shell that is still running, so it can't outlive this process.
    func stopCapture() {
        stopper.stop()
    }

    private func waitForCapture() {
        guard finished.wait(timeout: startIfNeeded()) == .timedOut else { return }
        let justMissed = stateLock.withLock {
            guard captured == nil, !missedDeadline else { return false }
            missedDeadline = true
            return true
        }
        if justMissed {
            AppLog.warn(.subprocess, "login shell is slow; continuing without its settings after \(Int(readerTimeout))s")
        }
    }

    /// `.userInitiated`, not `.utility`: launch-time readers depend on this cache, and under
    /// cold-launch CPU contention a utility-priority spawn regularly lost the race against the first
    /// provider refresh — which then resolved shell-exported keys as absent for the whole pass.
    @discardableResult
    private func startIfNeeded() -> DispatchTime {
        stateLock.withLock {
            if let readerDeadline { return readerDeadline }
            let deadline = DispatchTime.now() + readerTimeout
            readerDeadline = deadline
            finished.enter()
            DispatchQueue(label: "com.openusage.login-shell", qos: .userInitiated).async { [self] in
                let environment = capture()
                stateLock.withLock { captured = environment }
                finished.leave()
            }
            return deadline
        }
    }

    private func capture() -> [String: String] {
        let shell = ProcessInfo.processInfo.environment["SHELL"]?.nilIfEmpty ?? "/bin/zsh"
        // `-i -l -c`: interactive + login so both rc files (.zshrc/.bashrc) and profile files
        // (.zprofile/.bash_profile) are sourced; `env -0` emits NUL-separated `KEY=VALUE`, robust
        // against values that contain newlines.
        let command = "printf '%s\\0' \(Self.beginMarker); /usr/bin/env -0; printf '%s\\0' \(Self.endMarker)"
        do {
            let result = try runner.run(
                executable: shell,
                arguments: ["-ilc", command],
                environment: [:],
                timeout: Self.captureTimeout
            )
            // Stopping kills the profile's children first, so the shell can still exit cleanly with exports missing.
            guard !stopper.isStopped else { return [:] }
            guard result.succeeded else {
                AppLog.warn(.subprocess, "login-shell env capture exited \(result.exitCode)")
                return [:]
            }
            return Self.parse(result.stdout)
        } catch {
            AppLog.warn(.subprocess, "login-shell env capture failed: \(error.localizedDescription)")
            return [:]
        }
    }

    /// Parse the NUL-separated `env -0` output, keeping only the `KEY=VALUE` tokens between the begin
    /// and end markers and ignoring any shell banner printed outside them.
    static func parse(_ output: String) -> [String: String] {
        let tokens = output.components(separatedBy: "\0")
        guard let begin = tokens.firstIndex(where: { $0.hasSuffix(beginMarker) }) else { return [:] }
        let end = tokens.firstIndex(of: endMarker) ?? tokens.count
        guard begin < end else { return [:] }

        var environment: [String: String] = [:]
        for token in tokens[(begin + 1)..<end] {
            guard let separator = token.firstIndex(of: "=") else { continue }
            let key = String(token[..<separator])
            guard !key.isEmpty else { continue }
            environment[key] = String(token[token.index(after: separator)...])
        }
        return environment
    }
}
