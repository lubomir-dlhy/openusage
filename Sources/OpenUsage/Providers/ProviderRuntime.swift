import Foundation

enum ProviderRefreshContext {
    @TaskLocal static var isManual = false
    @TaskLocal static var onMeters: (@MainActor @Sendable ([MetricLine]) -> Void)?

    /// Shows meters the provider already answered with while its optional requests and log scan still
    /// run. Pass only lines the finished snapshot will carry unchanged; pass none to withdraw them when
    /// the login they came from turns out to be replaced.
    @MainActor
    static func showMeters(_ lines: [MetricLine]) {
        guard !Task.isCancelled else { return }
        onMeters?(lines)
    }
}

/// One AI provider OpenUsage can track. A conformer reads credentials already on the machine, calls the
/// provider's API, and normalizes the result into a `ProviderSnapshot` of `MetricLine` values that the UI
/// renders. See `docs/adding-a-provider.md` for the full walkthrough.
///
/// `refresh()` returns the latest snapshot. Build its `lines` from the app's small metric vocabulary,
/// choosing the case by the shape of the value:
/// - `.progress` — a bounded meter with a `used`/`limit` and a `format` (percent, dollars, or count). Use
///   for anything with a ceiling: session/weekly quotas, credits with a cap. Add `resetsAt` when the
///   window resets at a known time.
/// - `.values` — one or more typed, unbounded numbers. Use for spend, balances, token counts, and other
///   limitless numeric rows; formatting stays at the display edge.
/// - `.badge` — a short status pill (e.g. "Disabled", or a pay-as-you-go cap). Use for state, not a number
///   to fill a bar with.
/// - `.chart` — dated numeric points rendered as a compact usage trend.
/// - `.text` — a string-valued provider notice preserved for the local API. Dashboard widgets do not
///   parse display text; use a typed line above for every widget descriptor.
///
/// On failure, return `ProviderSnapshot.error(provider:error:)` with a typed provider error so the error
/// surfaces loudly in the UI with a stable diagnostic category. Use the message-only
/// factory only when no typed error exists.
@MainActor
protocol ProviderRuntime: AnyObject {
    var provider: Provider { get }
    var widgetDescriptors: [WidgetDescriptor] { get }

    func refresh() async -> ProviderSnapshot

    /// Whether credentials for this provider already exist on this machine — a cheap, local-only probe
    /// (files, keychain, SQLite; never the network). Used once, on a fresh install's first launch, by
    /// `FirstRunSeeder` to enable exactly the providers the user actually has. Mirror the credential
    /// sources `refresh()` reads, and run blocking loads via `loadOffMainActor`.
    func hasLocalCredentials() async -> Bool

    /// Hands the provider the snapshot painted from the launch cache, called once at launch and only
    /// when the entry's account stamp matched the card's known identity. Providers whose in-memory
    /// fallback state doesn't survive a relaunch can hold it for their first degraded refresh.
    func adoptLaunchSnapshot(_ snapshot: ProviderSnapshot)

    /// The config folder the user picked for this account, `nil` for the default login. When it changes,
    /// the card belongs to another account and nothing fetched before may be shown for it.
    var loginSource: String? { get }
}

extension ProviderRuntime {
    func adoptLaunchSnapshot(_ snapshot: ProviderSnapshot) {}
    var loginSource: String? { nil }
}

/// Run a blocking, `Sendable` credential load off the MainActor.
///
/// Credential loads block the calling thread: a `sqlite3` read for up to ~5s, and a Keychain read for as
/// long as its popup waits for the user. Those loads run at the top of a provider's `@MainActor refresh()`,
/// so calling them inline would freeze the popover and the periodic-refresh loop. Each load gets its own
/// queue, and so its own thread: Swift's shared pool has only about one thread per core, so a few loads
/// waiting on popups, or a cold log scan, would hold up every other provider's login.
func loadOffMainActor<T: Sendable>(_ load: @escaping @Sendable () -> T) async -> T {
    await withCheckedContinuation { continuation in
        makeBlockingLoadQueue().async { continuation.resume(returning: load()) }
    }
}

/// Throwing counterpart for blocking credential reads that distinguish absence from access failure.
func loadOffMainActor<T: Sendable>(_ load: @escaping @Sendable () throws -> T) async throws -> T {
    try await withCheckedThrowingContinuation { continuation in
        makeBlockingLoadQueue().async { continuation.resume(with: Result(catching: load)) }
    }
}

private func makeBlockingLoadQueue() -> DispatchQueue {
    DispatchQueue(label: "com.openusage.blocking-load", qos: .userInitiated)
}
