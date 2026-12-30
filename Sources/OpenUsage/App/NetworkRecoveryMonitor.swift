import AppKit
import Network

/// Reports that the Mac can reach the network again, after a lost connection or after waking from sleep,
/// so the refresh loop can retry right away instead of waiting out its interval.
@MainActor
final class NetworkRecoveryMonitor {
    /// A connection can look ready moments before requests get through, so each recovery is reported
    /// more than once. The listener ignores reports once nothing is left to retry.
    static let reportDelays: [Duration] = [.seconds(1), .seconds(4), .seconds(15)]

    private let monitor: NWPathMonitor?
    private let reportDelays: [Duration]
    private let workspaceCenter: NotificationCenter
    private var isUsable: Bool?
    private var onRecovery: (@MainActor () -> Void)?
    private var reportTask: Task<Void, Never>?
    private var wakeObserver: NSObjectProtocol?

    /// Tests pass no monitor and call `pathChanged` themselves.
    init(
        monitor: NWPathMonitor? = NWPathMonitor(),
        workspaceCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        reportDelays: [Duration] = NetworkRecoveryMonitor.reportDelays
    ) {
        self.monitor = monitor
        self.workspaceCenter = workspaceCenter
        self.reportDelays = reportDelays
    }

    func start(onRecovery: @escaping @MainActor () -> Void) {
        self.onRecovery = onRecovery
        monitor?.pathUpdateHandler = { [weak self] path in
            let isUsable = path.status == .satisfied
            MainActor.assumeIsolated { self?.pathChanged(isUsable: isUsable) }
        }
        monitor?.start(queue: .main)
        wakeObserver = workspaceCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isUsable == true else { return }
                self.report()
            }
        }
    }

    func stop() {
        monitor?.cancel()
        reportTask?.cancel()
        if let wakeObserver { workspaceCenter.removeObserver(wakeObserver) }
        wakeObserver = nil
        onRecovery = nil
    }

    func pathChanged(isUsable: Bool) {
        let isFirstUpdate = self.isUsable == nil
        self.isUsable = isUsable
        reportTask?.cancel()
        if isUsable, !isFirstUpdate { report() }
    }

    private func report() {
        reportTask?.cancel()
        reportTask = Task { [weak self, reportDelays] in
            for delay in reportDelays {
                guard (try? await Task.sleep(for: delay)) != nil else { return }
                self?.onRecovery?()
            }
        }
    }
}
