import Foundation

/// One file's parsed rows. `revision` changes whenever the rows were parsed or loaded again.
struct JSONLScannedFile<Item: Sendable>: Sendable {
    var path: String
    var revision: UUID
    var items: [Item]
}

/// Everything besides the parsed rows that decides a scan's totals.
struct LogUsageScanInputs: Equatable {
    var since: Date
    var pricing: ModelPricing
    var fallbackModel: String? = nil
    var hasCustomEstimator = false
    var calendar = Calendar.current

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.since == rhs.since && lhs.pricing === rhs.pricing && lhs.fallbackModel == rhs.fallbackModel
            && lhs.hasCustomEstimator == rhs.hasCustomEstimator && lhs.calendar == rhs.calendar
    }
}

/// Remembers one card's last finished scan. An unchanged refresh returns it as is; when some files
/// changed, only the days they touch are totaled again. Anything else totals every row.
struct LogUsageScanMemo<Item: Equatable & Sendable> {
    /// Past this many touched days a full pass is about as cheap.
    private static var maximumPartialDays: Int { 7 }

    /// Above this many rows a full pass goes through a few days at a time, because macOS keeps counting
    /// the freed memory of one large pass as used by the app.
    var rowsPerFullPass = 10_000

    private var last: (inputs: LogUsageScanInputs, files: [JSONLScannedFile<Item>], scan: LogUsageScan)?

    /// `total` deduplicates and prices rows given in file order. Rows may only replace or drop each
    /// other when they share a `duplicateID` or an exact timestamp; that is what makes days separable.
    mutating func scan(
        files: [JSONLScannedFile<Item>],
        inputs: LogUsageScanInputs,
        timestamp: (Item) -> Date,
        duplicateID: (Item) -> String?,
        total: ([Item]) -> LogUsageScan
    ) -> LogUsageScan {
        var scan: LogUsageScan?
        if let last, last.inputs == inputs, let changed = Self.changedItems(from: last.files, to: files) {
            scan = changed.isEmpty ? last.scan : Self.update(
                last.scan, files: files, changed: changed, calendar: inputs.calendar,
                timestamp: timestamp, duplicateID: duplicateID, total: total
            )
        }
        let result = scan ?? Self.totalEverything(
            files, inputs: inputs, inBatches: files.reduce(0) { $0 + $1.items.count } > rowsPerFullPass,
            duplicateID: duplicateID, timestamp: timestamp, total: total
        )
        last = (inputs, files, result)
        return result
    }

    private static func totalEverything(
        _ files: [JSONLScannedFile<Item>], inputs: LogUsageScanInputs, inBatches: Bool,
        duplicateID: (Item) -> String?, timestamp: (Item) -> Date, total: ([Item]) -> LogUsageScan
    ) -> LogUsageScan {
        guard inBatches else { return total(files.flatMap(\.items)) }
        let calendar = inputs.calendar
        // Batches start 0, 5, ... 30 days into the window; the first and last also take rows outside it.
        let days = (0...30).map { offset in
            calendar.date(byAdding: .day, value: offset, to: inputs.since).map(calendar.startOfDay(for:)) ?? inputs.since
        }
        let starts = stride(from: 5, through: 30, by: 5).map { days[$0] }
        // Copies in different batches still decide which row wins, so every batch gets all of them.
        let everyBatch: UInt8 = .max
        var batches: [UInt8] = []
        var batchOfID: [String: UInt8] = [:]
        for file in files {
            for index in file.items.indices {
                let date = timestamp(file.items[index])
                let batch = UInt8(starts.lastIndex { $0 <= date }.map { $0 + 1 } ?? 0)
                batches.append(batch)
                guard let id = duplicateID(file.items[index]) else { continue }
                if batchOfID[id, default: batch] != batch { batchOfID[id] = everyBatch } else { batchOfID[id] = batch }
            }
        }
        if batchOfID.values.contains(everyBatch) {
            var row = 0
            for file in files {
                for index in file.items.indices {
                    if let id = duplicateID(file.items[index]), batchOfID[id] == everyBatch { batches[row] = everyBatch }
                    row += 1
                }
            }
        }
        batchOfID = [:]

        func rows(in batch: Int) -> [Item] {
            var rows: [Item] = []
            var row = 0
            for file in files {
                for index in file.items.indices {
                    if batches[row] == batch || batches[row] == everyBatch { rows.append(file.items[index]) }
                    row += 1
                }
            }
            return rows
        }
        // The last batch goes first: whatever it says about earlier days is replaced.
        return (0..<starts.count).reduce(total(rows(in: starts.count))) { scan, batch in
            let keys = days[(batch * 5)..<(batch * 5 + 5)].map { DailyUsageAccumulator.dayKey(from: $0, calendar: calendar) }
            return scan.replacing(days: Set(keys), from: total(rows(in: batch)))
        }
    }

    /// Rows added or removed since the last scan; `nil` when the files were reordered.
    private static func changedItems(
        from old: [JSONLScannedFile<Item>], to new: [JSONLScannedFile<Item>]
    ) -> [Item]? {
        if old.elementsEqual(new, by: { $0.revision == $1.revision }) { return [] }
        var positions: [String: Int] = [:]
        for (index, file) in old.enumerated() {
            guard positions.updateValue(index, forKey: file.path) == nil else { return nil }
        }
        var changed: [Item] = []
        var next = 0
        for file in new {
            guard let position = positions[file.path] else {
                changed += file.items
                continue
            }
            guard position >= next else { return nil }
            changed += old[next..<position].flatMap(\.items)
            next = position + 1
            let before = old[position]
            guard before.revision != file.revision else { continue }
            let kept = zip(before.items, file.items).prefix { $0 == $1 }.count
            changed += before.items[kept...]
            changed += file.items[kept...]
        }
        return changed + old[next...].flatMap(\.items)
    }

    private static func update(
        _ scan: LogUsageScan,
        files: [JSONLScannedFile<Item>],
        changed: [Item],
        calendar: Calendar,
        timestamp: (Item) -> Date,
        duplicateID: (Item) -> String?,
        total: ([Item]) -> LogUsageScan
    ) -> LogUsageScan? {
        var days: [DateInterval] = []
        func isTouched(_ item: Item) -> Bool {
            let date = timestamp(item)
            return days.contains { $0.start <= date && date < $0.end }
        }
        func touch(_ item: Item) -> Bool {
            if isTouched(item) { return true }
            guard days.count < maximumPartialDays,
                  let day = calendar.dateInterval(of: .day, for: timestamp(item))
            else { return false }
            days.append(day)
            return true
        }

        for item in changed {
            guard touch(item) else { return nil }
        }
        let changedIDs = Set(changed.compactMap(duplicateID))
        var rows: [Item] = []
        var dayCount: Int
        repeat {
            dayCount = days.count
            rows = []
            var ids = changedIDs
            for file in files {
                for index in file.items.indices where isTouched(file.items[index]) {
                    if let id = duplicateID(file.items[index]) { ids.insert(id) }
                }
            }
            for file in files {
                for index in file.items.indices {
                    if isTouched(file.items[index]) {
                        rows.append(file.items[index])
                    } else if !ids.isEmpty, let id = duplicateID(file.items[index]), ids.contains(id) {
                        // A copy on another day helps decide which row wins. Its own day only needs
                        // new totals when the changed rows include that ID.
                        if changedIDs.contains(id), !touch(file.items[index]) { return nil }
                        rows.append(file.items[index])
                    }
                }
            }
        } while days.count != dayCount

        let keys = Set(days.map { DailyUsageAccumulator.dayKey(from: $0.start, calendar: calendar) })
        return scan.replacing(days: keys, from: total(rows))
    }
}

private extension LogUsageScan {
    func replacing(days: Set<String>, from other: LogUsageScan) -> LogUsageScan {
        func merged<Value>(_ old: [String: Value], _ new: [String: Value]) -> [String: Value] {
            old.filter { !days.contains($0.key) }.merging(new.filter { days.contains($0.key) }) { $1 }
        }
        let daily = series.daily.filter { !days.contains($0.date) }
            + other.series.daily.filter { days.contains($0.date) }
        let models = (modelUsage?.daily ?? []).filter { !days.contains($0.date) }
            + (other.modelUsage?.daily ?? []).filter { days.contains($0.date) }
        let fallbacks = merged(fallbackPricingModelsByDay ?? [:], other.fallbackPricingModelsByDay ?? [:])
        return LogUsageScan(
            series: DailyUsageSeries(daily: daily.sorted { $0.date > $1.date }),
            modelUsage: ModelUsageSeries(daily: models.sorted { $0.date > $1.date }),
            unknownModelsByDay: merged(unknownModelsByDay, other.unknownModelsByDay),
            fallbackPricingModelsByDay: fallbacks.isEmpty ? nil : fallbacks
        )
    }
}
