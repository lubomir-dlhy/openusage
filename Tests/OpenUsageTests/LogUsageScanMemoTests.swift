import XCTest
@testable import OpenUsage

final class LogUsageScanMemoTests: XCTestCase {
    private static let pricing = ModelPricing(
        supplement: PricingSupplement(pricing: [
            "model-a": rates(3), "model-b": rates(0.7), "gpt-5.5": rates(5), "gpt-5.4": rates(2.5)
        ]),
        primary: PricingCatalog(), secondary: PricingCatalog()
    )

    private static func rates(_ input: Double) -> ModelRates {
        ModelRates(
            inputPerMillion: input, outputPerMillion: input * 5,
            cacheWritePerMillion: input * 1.25, cacheReadPerMillion: input / 10
        )
    }

    // MARK: - Same totals as a full pass

    func testRandomFileChangesMatchAFullPassForEveryScanner() {
        for seed in 1...6 { Self.checkEveryScanner(seed: UInt64(seed), steps: 60) }
    }

    func testDaysThatStartOrEndAtAClockChangeStaySeparate() {
        let original = NSTimeZone.default
        defer { NSTimeZone.default = original }
        // São Paulo skipped midnight on 2018-11-04; Havana repeated it on 2026-11-01.
        for (zone, now) in [
            ("America/Sao_Paulo", "2018-11-12T12:00:00Z"), ("America/Havana", "2026-11-09T12:00:00Z")
        ] {
            NSTimeZone.default = TimeZone(identifier: zone)!
            XCTAssertEqual(Calendar.current.timeZone.identifier, zone)
            for seed in 1...3 {
                Self.checkEveryScanner(seed: UInt64(seed), steps: 60, now: OpenUsageISO8601.date(from: now)!)
            }
        }
    }

    static func checkEveryScanner(seed: UInt64, steps: Int, now: Date = Date()) {
        let random = Seeded(state: seed, now: now)
        let since = JSONLScanning.sinceDate(daysBack: 30, now: now)
        let inputs = LogUsageScanInputs(since: since, pricing: pricing, fallbackModel: "gpt-5.4")
        check("claude", random, steps, inputs, claudeEntry, { $0.timestamp }, { $0.messageID }) {
            ClaudeLogUsageScanner.aggregate(entries: ClaudeLogUsageScanner.dedup($0), since: since, pricing: pricing)
        }
        check("codex", random, steps, inputs, codexEvent, { $0.timestamp }, { _ in nil }) {
            CodexLogUsageScanner.aggregate(events: $0, since: since, pricing: pricing, fallbackModel: "gpt-5.4")
        }
        check("grok", random, steps, inputs, grokEntry, { $0.timestamp }, { $0.eventID }) {
            GrokLogUsageScanner.aggregate(entries: GrokLogUsageScanner.dedup($0), since: since, pricing: pricing)
        }
        check("pi", random, steps, inputs, piEntry, { $0.timestamp }, { $0.id }) {
            PiUsageScanner.aggregate(
                entries: PiUsageScanner.dedup($0), cardID: "claude", since: since, pricing: pricing
            )
        }
    }

    private static func check<Item: Equatable & Sendable>(
        _ name: String, _ seeded: Seeded, _ steps: Int, _ inputs: LogUsageScanInputs,
        _ makeItem: (inout Seeded) -> Item, _ timestamp: (Item) -> Date, _ duplicateID: (Item) -> String?,
        _ total: ([Item]) -> LogUsageScan
    ) {
        var random = seeded
        var files = (0..<12).map { index in
            JSONLScannedFile(path: "f\(index * 10)", revision: UUID(), items: (0..<20).map { _ in makeItem(&random) })
        }
        var memo = LogUsageScanMemo<Item>()
        var largestBatch = 0
        var partialPasses = 0
        for step in 0..<steps {
            for _ in 0..<random.below(3) where !files.isEmpty {
                let index = random.below(files.count)
                switch random.below(9) {
                case 0...3:
                    files[index].items += (0...random.below(2)).map { _ in makeItem(&random) }
                    files[index].revision = UUID()
                case 4:
                    files[index].items.removeLast(min(files[index].items.count, random.below(4)))
                    files[index].revision = UUID()
                case 5:
                    files[index].revision = UUID()
                case 6 where files[index].items.count < 5 || random.below(4) == 0:
                    files.remove(at: index)
                default:
                    files.insert(
                        JSONLScannedFile(path: "new\(step)-\(index)", revision: UUID(), items: [makeItem(&random)]),
                        at: index
                    )
                }
            }
            if random.below(20) == 0 { files.reverse() }

            let allRows = files.flatMap(\.items)
            let actual = memo.scan(
                files: files, inputs: inputs, timestamp: timestamp, duplicateID: duplicateID
            ) { rows in
                if rows.count < allRows.count { partialPasses += 1 }
                return total(rows)
            }
            XCTAssertEqual(Snapshot(actual), Snapshot(total(allRows)), "\(name) seed \(seeded.state) step \(step)")

            var batched = LogUsageScanMemo<Item>()
            batched.rowsPerFullPass = 0
            let sum = batched.scan(
                files: files, inputs: inputs, timestamp: timestamp, duplicateID: duplicateID
            ) { rows in
                largestBatch = max(largestBatch, rows.count)
                return total(rows)
            }
            XCTAssertEqual(Snapshot(sum), Snapshot(total(allRows)), "\(name) batches seed \(seeded.state) step \(step)")
        }
        XCTAssertLessThan(largestBatch, 240, "\(name) never split the full pass")
        XCTAssertGreaterThan(partialPasses, steps / 10, "\(name) never took the partial path")
    }

    // MARK: - Work done

    func testUnchangedFilesAreNotTotaledAgain() {
        let probe = Probe()
        let files = [file("a", [entry(day: 1), entry(day: 2)])]
        let first = probe.scan(files)
        XCTAssertEqual(Snapshot(probe.scan(files)), Snapshot(first))
        XCTAssertEqual(probe.totaledRows, [2])
    }

    func testGrownFileTotalsOnlyTheDayItTouched() {
        let probe = Probe()
        let rows = (0..<20).map { entry(day: $0) }
        _ = probe.scan([file("a", rows), file("b", [entry(day: 3)])])
        let scan = probe.scan([file("a", rows + [entry(day: 0)]), file("b", [entry(day: 3)])])
        XCTAssertEqual(probe.totaledRows, [21, 2])
        XCTAssertEqual(scan.series.daily.map(\.totalTokens), [200] + Array(repeating: 100, count: 2) + [200]
            + Array(repeating: 100, count: 16))
    }

    func testCopyOnAnotherDayStillReplacesTheOlderRow() {
        let probe = Probe()
        let older = file("a", [entry(day: 1, id: "m", output: 10), entry(day: 5)])
        _ = probe.scan([older])
        let scan = probe.scan([older, file("b", [entry(day: 0, id: "m", output: 50)])])
        XCTAssertEqual(probe.totaledRows, [2, 2])
        XCTAssertEqual(scan.series.daily.map(\.totalTokens), [50, 100])
    }

    func testLargeFullPassHandlesFiveDaysAtATimeAndKeepsCopiesTogether() {
        let since = JSONLScanning.sinceDate(daysBack: 30, now: Date())
        let inputs = LogUsageScanInputs(since: since, pricing: Self.pricing)
        let probe = Probe(rowsPerFullPass: 10)
        let files = (0...30).map { file("\($0)", [entry(day: $0)]) }
        XCTAssertEqual(probe.scan(files, inputs: inputs).series.daily.map(\.totalTokens), Array(repeating: 100, count: 31))
        XCTAssertEqual(probe.totaledRows, [1, 5, 5, 5, 5, 5, 5])

        // The larger copy, ten days later, replaces the older row.
        let copies = [file("old", [entry(day: 12, id: "m", output: 10)]), file("new", [entry(day: 2, id: "m", output: 50)])]
        let scan = Probe(rowsPerFullPass: 10).scan(files + copies, inputs: inputs)
        XCTAssertEqual(scan.series.daily[2].totalTokens, 150)
        XCTAssertEqual(scan.series.daily[12].totalTokens, 100)
    }

    func testRowsDatedInTheFutureStillCountInALargePass() {
        let inputs = LogUsageScanInputs(since: JSONLScanning.sinceDate(daysBack: 30, now: Date()), pricing: Self.pricing)
        let scan = Probe(rowsPerFullPass: 1).scan([file("a", [entry(day: 1), entry(day: -4000)])], inputs: inputs)
        XCTAssertEqual(scan.series.daily.map(\.totalTokens), [100, 100])
    }

    func testAnyChangedInputTotalsEverythingAgain() {
        let probe = Probe()
        let files = [file("a", [entry(day: 1)])]
        var tokyo = Calendar(identifier: .gregorian)
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        var utc = tokyo
        utc.timeZone = TimeZone(identifier: "UTC")!
        let since = Date(timeIntervalSince1970: 0)
        let sameRates = ModelPricing(
            supplement: Self.pricing.supplement, primary: Self.pricing.primary, secondary: Self.pricing.secondary
        )
        let variants = [
            LogUsageScanInputs(since: since, pricing: Self.pricing, calendar: utc),
            LogUsageScanInputs(since: since.addingTimeInterval(86_400), pricing: Self.pricing, calendar: utc),
            LogUsageScanInputs(since: since, pricing: sameRates, calendar: utc),
            LogUsageScanInputs(since: since, pricing: Self.pricing, fallbackModel: "model-a", calendar: utc),
            LogUsageScanInputs(since: since, pricing: Self.pricing, hasCustomEstimator: true, calendar: utc),
            LogUsageScanInputs(since: since, pricing: Self.pricing, calendar: tokyo)
        ]
        for inputs in variants { _ = probe.scan(files, inputs: inputs) }
        XCTAssertEqual(probe.totaledRows.count, variants.count)
        _ = probe.scan(files, inputs: variants.last!)
        XCTAssertEqual(probe.totaledRows.count, variants.count)
    }

    // MARK: - Through the scanners

    func testClaudeScannerFollowsGrowthReadFailuresDeletionAndNewPricing() async throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("memo-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        let project = home.appendingPathComponent(".claude/projects/p")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let first = project.appendingPathComponent("a.jsonl")
        let second = project.appendingPathComponent("b.jsonl")
        let now = Date()
        func line(_ id: String, _ output: Int) -> Data {
            Data(#"{"timestamp":"\#(OpenUsageISO8601.string(from: now))","message":{"id":"\#(id)","model":"model-a","usage":{"input_tokens":0,"output_tokens":\#(output)}}}"#.utf8) + Data("\n".utf8)
        }
        try line("1", 100).write(to: first)
        try line("2", 10).write(to: second)

        let shared = IncrementalJSONLScanner<ClaudeLogUsageScanner.Entry>()
        let cards = (0..<2).map { _ in
            ClaudeLogUsageScanner(
                environment: FakeEnvironment(), homeDirectory: { home }, incrementalScanner: shared
            )
        }
        func today(_ pricing: ModelPricing = Self.pricing) async -> [DailyUsageEntry?] {
            var results: [DailyUsageEntry?] = []
            for card in cards { results.append(await card.scan(now: now, pricing: pricing)?.series.daily.first) }
            return results
        }

        var totals = await today().map { $0?.totalTokens }
        XCTAssertEqual(totals, [110, 110])

        let handle = try FileHandle(forWritingTo: first)
        try handle.seekToEnd()
        try handle.write(contentsOf: line("3", 5))
        try handle.close()
        totals = await today().map { $0?.totalTokens }
        XCTAssertEqual(totals, [115, 115])

        try line("2", 7000).write(to: second)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: second.path)
        totals = await today().map { $0?.totalTokens }
        XCTAssertEqual(totals, [105, 105])
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: second.path)
        totals = await today().map { $0?.totalTokens }
        XCTAssertEqual(totals, [7105, 7105], "a failed read must not be remembered")

        let costs = await today().compactMap { $0?.costUSD }
        let doubled = ModelPricing(
            supplement: PricingSupplement(pricing: ["model-a": Self.rates(6)]),
            primary: PricingCatalog(), secondary: PricingCatalog()
        )
        let repriced = await today(doubled).compactMap { $0?.costUSD }
        XCTAssertEqual(repriced, costs.map { $0 * 2 })

        try FileManager.default.removeItem(at: first)
        totals = await today().map { $0?.totalTokens }
        XCTAssertEqual(totals, [7000, 7000])
    }

    // MARK: - Helpers

    private final class Probe {
        private var memo = LogUsageScanMemo<ClaudeLogUsageScanner.Entry>()
        private(set) var totaledRows: [Int] = []

        init(rowsPerFullPass: Int = 10_000) { memo.rowsPerFullPass = rowsPerFullPass }

        func scan(
            _ files: [JSONLScannedFile<ClaudeLogUsageScanner.Entry>],
            inputs: LogUsageScanInputs = LogUsageScanInputs(since: .distantPast, pricing: pricing)
        ) -> LogUsageScan {
            memo.scan(files: files, inputs: inputs, timestamp: { $0.timestamp }, duplicateID: { $0.messageID }) {
                totaledRows.append($0.count)
                return ClaudeLogUsageScanner.aggregate(
                    entries: ClaudeLogUsageScanner.dedup($0), since: .distantPast, pricing: inputs.pricing
                )
            }
        }
    }

    private func file(
        _ path: String, _ items: [ClaudeLogUsageScanner.Entry]
    ) -> JSONLScannedFile<ClaudeLogUsageScanner.Entry> {
        JSONLScannedFile(path: path, revision: UUID(), items: items)
    }

    private func entry(day: Int, id: String? = nil, output: Int = 100) -> ClaudeLogUsageScanner.Entry {
        let noon = Calendar.current.startOfDay(for: Date()).addingTimeInterval(12 * 3600)
        return ClaudeLogUsageScanner.Entry(
            timestamp: Calendar.current.date(byAdding: .day, value: -day, to: noon)!,
            tokens: TokenBreakdown(output: output), messageID: id, model: "model-a"
        )
    }

    /// Bit-exact and independent of dictionary order.
    private struct Snapshot: Equatable {
        var days: [DailyUsageEntry]
        var models: [String: Set<ModelUsageEntry>]
        var modelDays: [String]
        var unknown: [String: Set<String>]
        var fallback: [String: Set<String>]?

        init(_ scan: LogUsageScan) {
            days = scan.series.daily
            modelDays = scan.modelUsage?.daily.map(\.date) ?? []
            models = Dictionary(uniqueKeysWithValues: (scan.modelUsage?.daily ?? []).map { ($0.date, Set($0.models)) })
            unknown = scan.unknownModelsByDay
            fallback = scan.fallbackPricingModelsByDay
        }
    }

    private struct Seeded {
        var state: UInt64
        var now: Date
        mutating func below(_ bound: Int) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((state >> 33) % UInt64(bound))
        }
    }

    /// Rows cluster around local midnights, and some predate the window.
    private static func date(_ random: inout Seeded) -> Date {
        let day = Calendar.current.date(
            byAdding: .day, value: -random.below(34), to: Calendar.current.startOfDay(for: random.now)
        )!
        return day.addingTimeInterval(random.below(2) == 0 ? Double(random.below(7) - 3) : Double(random.below(86_400)))
    }

    private static func tokens(_ random: inout Seeded) -> TokenBreakdown {
        TokenBreakdown(
            input: random.below(3000), cacheWrite5m: random.below(500), cacheRead: random.below(9000),
            output: random.below(4) * 100, isFast: random.below(9) == 0
        )
    }

    private static func claudeEntry(_ random: inout Seeded) -> ClaudeLogUsageScanner.Entry {
        ClaudeLogUsageScanner.Entry(
            timestamp: date(&random), tokens: tokens(&random),
            messageID: random.below(6) == 0 ? nil : "m\(random.below(400))",
            requestID: random.below(4) == 0 ? nil : "r\(random.below(3))",
            isSidechain: random.below(3) == 0, hasSpeed: random.below(2) == 0,
            costUSD: random.below(8) == 0 ? Double(random.below(100)) / 7 : nil,
            model: [nil, "model-a", "model-a ", "model-b", "mystery"][random.below(5)]
        )
    }

    private static func codexEvent(_ random: inout Seeded) -> CodexLogUsageScanner.Event {
        let day = Calendar.current.startOfDay(for: date(&random))
        return CodexLogUsageScanner.Event(
            timestamp: day.addingTimeInterval(Double(random.below(4))),
            model: ["gpt-5.5", "gpt-5.4", "codex-auto-review", "mystery"][random.below(4)],
            input: 100 + random.below(3), cached: random.below(2), output: random.below(3), reasoning: 0,
            total: 100 + random.below(3), isFast: random.below(3) == 0
        )
    }

    private static func grokEntry(_ random: inout Seeded) -> GrokLogUsageScanner.Entry {
        GrokLogUsageScanner.Entry(
            eventID: random.below(6) == 0 ? nil : "e\(random.below(400))", timestamp: date(&random),
            model: ["model-a", "model-b", "mystery"][random.below(3)], tokens: tokens(&random),
            carriedCost: random.below(3) == 0 ? Double(random.below(100)) / 7 : nil
        )
    }

    private static func piEntry(_ random: inout Seeded) -> PiUsageScanner.Entry {
        PiUsageScanner.Entry(
            id: random.below(6) == 0 ? nil : "p\(random.below(400))", timestamp: date(&random),
            cardID: random.below(3) == 0 ? "codex" : "claude",
            model: ["model-a", "model-b", "mystery", ""][random.below(4)],
            carriedCost: random.below(3) == 0 ? Double(random.below(100)) / 7 : nil,
            tokens: tokens(&random), reportedTotalTokens: random.below(9000)
        )
    }
}
