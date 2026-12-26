import CryptoKit
import Foundation

struct CodexResetCreditsCheck {
    var login: Data
    var checkedAt: Date
    var count: Int
    var firstExpiry: Date?
    var response: HTTPResponse
}

struct CodexRenewalCheck {
    var login: Data
    var checkedAt: Date
    var plan: String?
    var renewal: SubscriptionRenewal?
}

/// The reset-credit list and the renewal date rarely change, so background refreshes hold the last
/// successful answer for up to an hour. A failed request is never held, and a manual refresh always asks.
/// Every usage answer carries the credit count, so a gained or spent credit still ends the hold at once.
extension CodexProvider {
    static let extrasCheckInterval: TimeInterval = 60 * 60

    func heldResetCredits(login: Data, usageCount: Int?) -> HTTPResponse? {
        guard let check = resetCreditsCheck, isHeld(login: check.login, checkedAt: check.checkedAt, for: login),
              check.count == usageCount, check.firstExpiry.map({ $0 > now() }) ?? true
        else { return nil }
        return check.response
    }

    func heldRenewal(login: Data, plan: String?) -> CodexRenewalCheck? {
        guard let check = renewalCheck, isHeld(login: check.login, checkedAt: check.checkedAt, for: login),
              check.plan == plan, check.renewal.map({ $0.date > now() }) ?? true
        else { return nil }
        return check
    }

    private func isHeld(login held: Data, checkedAt: Date, for login: Data) -> Bool {
        !ProviderRefreshContext.isManual && held == login
            && (0..<Self.extrasCheckInterval).contains(now().timeIntervalSince(checkedAt))
    }

    static func loginFingerprint(accessToken: String, accountID: String?) -> Data {
        Data(SHA256.hash(data: Data("\(accountID ?? "")\u{0}\(accessToken)".utf8)))
    }
}
