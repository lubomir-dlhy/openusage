import Foundation

/// Conflicting ownership must never be treated as an unattributed session.
enum ClaudeSessionIdentity: Equatable, Sendable {
    case owned(organizationID: String, accountID: String?)
    case unattributed
    case conflicted

    /// Search for the owner field in bounded byte ranges and decode only the records naming it. Even a
    /// huge single record checks cancellation each megabyte. The whole file is always searched, because
    /// a later record can contradict an earlier owner.
    static func parse(
        _ data: Data,
        isCancelled: () -> Bool = { Task.isCancelled }
    ) -> Self? {
        let newline = Data([UInt8(ascii: "\n")])
        let marker = Data(#""ownerOrganizationUuid""#.utf8)
        var owner: String?
        var account: String?
        var cursor = data.startIndex
        while cursor < data.endIndex {
            guard !isCancelled() else { return nil }
            let chunkEnd = min(cursor + 1_048_576, data.endIndex)
            // Reach past the edge so a marker split across two ranges is still found.
            let searchEnd = min(chunkEnd + marker.count - 1, data.endIndex)
            guard let hit = data.range(of: marker, in: cursor..<searchEnd) else {
                cursor = chunkEnd
                continue
            }
            let lineStart = data.range(
                of: newline, options: .backwards, in: data.startIndex..<hit.lowerBound
            )?.upperBound ?? data.startIndex
            let lineEnd = data.range(of: newline, in: hit.upperBound..<data.endIndex)?.lowerBound ?? data.endIndex
            cursor = lineEnd
            guard let object = try? JSONSerialization.jsonObject(with: data[lineStart..<lineEnd]) as? [String: Any],
                  let value = object["ownerOrganizationUuid"] as? String, !value.isEmpty
            else { continue }
            let candidate = value.lowercased()
            if let owner, owner != candidate { return .conflicted }
            owner = candidate
            if let value = object["ownerAccountUuid"] as? String, !value.isEmpty {
                let candidate = value.lowercased()
                if let account, account != candidate { return .conflicted }
                account = candidate
            }
        }
        guard !isCancelled() else { return nil }
        return owner.map { .owned(organizationID: $0, accountID: account) } ?? .unattributed
    }
}
