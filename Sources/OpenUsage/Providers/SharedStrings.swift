import Foundation

/// A log row whose long texts repeat across rows. Forgetting a property here only costs memory.
protocol StringSharingRow {
    mutating func shareStrings(using strings: inout SharedStrings)
}

/// Gives equal strings one storage. Parsing makes a separate copy of the message ID and model for every
/// row, and rows stay in memory for as long as the app runs.
struct SharedStrings {
    private var seen: Set<String> = []

    mutating func share(_ string: inout String) {
        // Shorter strings are stored inline, without any storage to share.
        guard string.utf8.count > 15 else { return }
        let (isNew, stored) = seen.insert(string)
        // Swift also treats differently encoded but equivalent strings as equal; keep those as they are.
        if !isNew, stored.utf8.elementsEqual(string.utf8) { string = stored }
    }

    mutating func share(_ string: inout String?) {
        guard var value = string else { return }
        share(&value)
        string = value
    }

    /// The same rows with repeated texts shared, in an array without spare capacity.
    static func compacted<Row>(_ rows: [Row]) -> [Row] {
        (rows as? any CompactableRows)?.compacted() as? [Row] ?? rows
    }
}

private protocol CompactableRows {
    func compacted() -> Self
}

extension Array: CompactableRows where Element: StringSharingRow {
    fileprivate func compacted() -> [Element] {
        var strings = SharedStrings()
        return map { row in
            var row = row
            row.shareStrings(using: &strings)
            return row
        }
    }
}

extension ClaudeLogUsageScanner.Entry: StringSharingRow {
    mutating func shareStrings(using strings: inout SharedStrings) {
        strings.share(&messageID)
        strings.share(&requestID)
        strings.share(&model)
    }
}

extension CodexLogUsageScanner.Event: StringSharingRow {
    mutating func shareStrings(using strings: inout SharedStrings) {
        strings.share(&model)
        strings.share(&pricingModel)
    }
}

extension GrokLogUsageScanner.Entry: StringSharingRow {
    mutating func shareStrings(using strings: inout SharedStrings) {
        strings.share(&eventID)
        strings.share(&model)
    }
}

extension PiUsageScanner.Entry: StringSharingRow {
    mutating func shareStrings(using strings: inout SharedStrings) {
        strings.share(&model)
    }
}
