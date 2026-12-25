import XCTest
@testable import OpenUsage

/// Pi and Grok sessions only grow, so a refresh must continue where the last read stopped.
final class PiGrokLogResumeTests: XCTestCase {
    private let now = OpenUsageISO8601.date(from: "2026-07-12T12:00:00.000Z")!
    private let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    override func tearDown() { try? FileManager.default.removeItem(at: home) }

    func testPiResumesAfterTheLastCompleteLine() async throws {
        let log = home.appendingPathComponent("sessions/s.jsonl")
        let cache = persistence("pi")
        let environment = FakeEnvironment(["PI_CODING_AGENT_DIR": home.path])
        func scanner(_ items: IncrementalJSONLScanner<PiUsageScanner.Entry>) -> PiUsageScanner {
            PiUsageScanner(environment: environment, incrementalScanner: items)
        }
        func line(_ id: Int) -> String {
            #"{"type":"message","id":"\#(id)","timestamp":"2026-07-12T10:00:00.000Z","message":{"role":"assistant","provider":"anthropic","model":"m","usage":{"input":1,"totalTokens":\#(id),"cost":{"total":1}}}}"# + "\n"
        }
        let items = IncrementalJSONLScanner<PiUsageScanner.Entry>(persistence: cache)
        try await assertResumes(log: log, line: line, items: items, scan: { fresh in
            await scanner(fresh ? .init() : items).scan(cardID: "claude", now: self.now, pricing: .empty)
        })
    }

    func testGrokResumesAfterTheLastCompleteLine() async throws {
        let log = home.appendingPathComponent("sessions/s/updates.jsonl")
        let environment = FakeEnvironment(["GROK_HOME": home.path])
        func scanner(_ items: IncrementalJSONLScanner<GrokLogUsageScanner.Entry>) -> GrokLogUsageScanner {
            GrokLogUsageScanner(environment: environment, incrementalScanner: items)
        }
        func line(_ id: Int) -> String {
            #"{"timestamp":"2026-07-12T10:00:00.000Z","params":{"_meta":{"eventId":"\#(id)"},"update":{"sessionUpdate":"turn_completed","usage":{"modelUsage":{"m":{"inputTokens":\#(id),"costUsdTicks":10000000000}}}}}}"# + "\n"
        }
        let items = IncrementalJSONLScanner<GrokLogUsageScanner.Entry>(persistence: persistence("grok"))
        try await assertResumes(log: log, line: line, items: items, scan: { fresh in
            await scanner(fresh ? .init() : items).scan(now: self.now, pricing: .empty)
        })
    }

    private func persistence(_ namespace: String) -> JSONLScanCachePersistence {
        JSONLScanCachePersistence(
            namespace: namespace, schemaVersion: 1,
            directory: home.appendingPathComponent("cache"), writeDebounce: .zero
        )
    }

    /// Token counts are 1, 2, 4, 8 so the total shows exactly which lines were counted.
    private func assertResumes<Item>(
        log: URL, line: (Int) -> String, items: IncrementalJSONLScanner<Item>,
        scan: (_ fresh: Bool) async -> LogUsageScan?
    ) async throws {
        try FileManager.default.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
        let half = line(4).prefix(40)
        var contents = ""
        for (added, total) in [(line(1), 1), (line(2), 3), (String(half), 3), (String(line(4).dropFirst(40)) + line(8), 15)] {
            contents += added
            try Data(contents.utf8).write(to: log)
            let resumed = await scan(false)
            let full = await scan(true)
            XCTAssertEqual(resumed?.series.daily.map(\.totalTokens), [total])
            XCTAssertEqual(resumed?.series, full?.series)
        }

        await items.flushPendingWrites()
        let record = try XCTUnwrap(FileManager.default.subpaths(atPath: home.path)?.first { $0.contains("/files/") })
        let stored = try PropertyListDecoder().decode(
            JSONLScanCacheRecord<Item>.self, from: Data(contentsOf: home.appendingPathComponent(record))
        )
        XCTAssertEqual(stored.parsedOffset, contents.utf8.count)
    }
}
