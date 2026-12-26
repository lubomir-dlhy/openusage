import Foundation
import Observation

/// The welcome screen's model. Detection only looks at what's on this Mac. Connect turns on the
/// chosen providers and refreshes them together, while `KeychainAccessGuard` keeps their Keychain
/// reads one at a time, so at most one macOS access popup is up.
@MainActor @Observable
final class FirstLaunchSetup {
    private static let pendingKey = "openusage.onboarding.welcomePending"

    /// The welcome screen shows on every launch until the user finishes it. An install that already
    /// saved a provider choice skips it: an unbundled `swift run` reports a fresh install every time.
    static func markPending(defaults: UserDefaults = .standard) {
        guard ProviderEnablementStore(defaults: defaults).enabledIDs == nil else { return }
        defaults.set(true, forKey: pendingKey)
    }

    static func isPending(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: pendingKey)
    }

    static func clearPending(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: pendingKey)
    }

    enum Connection: Equatable {
        case notChecked, checking, connected
        case failed(String)
    }

    struct Choice: Identifiable {
        let provider: Provider
        var id: String { provider.id }
        var detected = false
        var connection = Connection.notChecked
    }

    static let accessDeniedMessage = "Access wasn't granted. You can retry or skip for now."

    private let cards: [ProviderRuntime]
    private let enablement: ProviderEnablementStore
    private let dataStore: WidgetDataStore
    private let loginWait: TimeInterval
    private(set) var choices: [Choice]
    var selectedIDs: Set<String> = []
    var showAll = false
    private(set) var isDetecting = true
    private(set) var isConnecting = false
    private(set) var hasAttemptedConnection = false
    var visibleChoices: [Choice] { choices.filter { showAll || $0.detected } }
    var hasFailures: Bool {
        choices.contains { if case .failed = $0.connection { true } else { false } }
    }

    /// `providers` are the choices, one per provider. `cards` are the dashboard's cards, built from
    /// every sign-in found at launch, where one provider can have a card per account.
    init(
        providers: [Provider],
        cards: [ProviderRuntime],
        enablement: ProviderEnablementStore,
        dataStore: WidgetDataStore,
        loginWait: TimeInterval = KeychainAccessGuard.readLockWait
    ) {
        self.cards = cards
        self.enablement = enablement
        self.dataStore = dataStore
        self.loginWait = loginWait
        self.choices = providers.map { Choice(provider: $0) }
    }

    func detect() async {
        let detectedCards = await FirstRunSeeder.detectLocalProviders(cards)
        let detected = Set(detectedCards.map(ProviderAccountID.family(of:)))
        guard !Task.isCancelled else { return }
        for index in choices.indices where detected.contains(choices[index].id) {
            choices[index].detected = true
        }
        selectedIDs = detected
        isDetecting = false
        AppLog.info(.config, "welcome: detected \(detected.sorted())")
    }

    /// Connecting is the user asking, so popups are allowed from here on and a login they denied may
    /// ask again. A provider that already connected isn't fetched again on retry.
    func connectSelected() async {
        guard !isConnecting, !isDetecting else { return }
        isConnecting = true
        hasAttemptedConnection = true
        KeychainAccessGuard.beginConnecting(wait: loginWait)
        defer {
            KeychainAccessGuard.endConnecting()
            isConnecting = false
        }
        KeychainAccessGuard.allowPopups()
        KeychainAccessGuard.forgetDenials()
        let picked = choices.indices.filter {
            selectedIDs.contains(choices[$0].id) && choices[$0].connection != .connected
        }
        await withTaskGroup(of: Void.self) { group in
            for index in picked {
                group.addTask { await self.connect(index) }
            }
        }
    }

    /// A provider whose login waited too long behind another's popup may have failed or picked a lesser
    /// login only because of that, so it goes again once that popup is gone.
    private func connect(_ index: Int) async {
        choices[index].connection = .checking
        var wasDenied = false
        while !Task.isCancelled {
            let access = KeychainAccessGuard.Connecting(wait: loginWait)
            let failure = await KeychainAccessGuard.$connecting.withValue(access) {
                await refreshCards(of: choices[index].id)
            }
            wasDenied = wasDenied || access.wasDenied
            guard !Task.isCancelled else { break }
            if access.gaveUp { continue }
            choices[index].connection = switch failure {
            case nil: .connected
            case let failure?: .failed(wasDenied ? Self.accessDeniedMessage : failure)
            }
            AppLog.info(.config, "welcome: \(choices[index].id) → \(choices[index].connection)")
            return
        }
        choices[index].connection = .notChecked
    }

    /// Turns on each of the provider's cards and refreshes it once no earlier popup is still open. A
    /// card that fails goes back off, and the first failure is what the row shows. The cards go in turn
    /// because they can share a login.
    private func refreshCards(of providerID: String) async -> String? {
        var failure: String?
        for cardID in cards.map(\.provider.id) where ProviderAccountID.family(of: cardID) == providerID {
            await KeychainAccessGuard.waitForReadsToFinish()
            guard !Task.isCancelled else { return failure }
            enablement.setEnabled(true, for: cardID)
            await dataStore.refresh(providerID: cardID, force: true)
            guard let message = dataStore.errorMessage(for: cardID) else {
                if Task.isCancelled { enablement.setEnabled(false, for: cardID) }
                continue
            }
            enablement.setEnabled(false, for: cardID)
            failure = failure ?? message
        }
        return failure
    }
}
