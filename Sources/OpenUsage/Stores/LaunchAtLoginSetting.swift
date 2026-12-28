import Observation
import ServiceManagement

/// Keeps the Launch at Login switch aligned with macOS without treating a failed rollback as a
/// second user action.
@MainActor
@Observable
final class LaunchAtLoginSetting {
    static let failureMessage = "macOS wouldn't update Launch at Login. Check System Settings → Login Items."

    var isEnabled: Bool { knownStatus ?? firstStatus }
    private(set) var errorMessage: String?

    private var knownStatus: Bool?
    /// Read on first use, not in `init`: SwiftUI re-creates an `@State` default on every parent redraw,
    /// and asking macOS blocks the main thread for milliseconds.
    @ObservationIgnored private lazy var firstStatus = currentStatus()

    private let currentStatus: () -> Bool
    private let setSystemEnabled: (Bool) throws -> Void

    init(
        currentStatus: @escaping () -> Bool = { SMAppService.mainApp.status == .enabled },
        setEnabled: @escaping (Bool) throws -> Void = { enabled in
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        }
    ) {
        self.currentStatus = currentStatus
        self.setSystemEnabled = setEnabled
    }

    /// Reconcile changes made in System Settings without registering or unregistering the login item.
    func refreshStatus() {
        let enabled = currentStatus()
        guard enabled != isEnabled else { return }
        knownStatus = enabled
        errorMessage = nil
    }

    func update(to enabled: Bool) {
        guard enabled != isEnabled else { return }
        do {
            try setSystemEnabled(enabled)
            knownStatus = currentStatus()
            errorMessage = nil
        } catch {
            AppLog.error(
                .config,
                "Launch at Login \(enabled ? "register" : "unregister") failed: \(error.localizedDescription)"
            )
            knownStatus = currentStatus()
            errorMessage = Self.failureMessage
        }
    }
}
