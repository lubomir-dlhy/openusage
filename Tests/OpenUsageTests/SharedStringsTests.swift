import XCTest
@testable import OpenUsage

final class SharedStringsTests: XCTestCase {
    func testRepeatedIDsShareOneCopyWhenParsedAppendedAndLoaded() async throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("shared-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: base) }
        let log = base.appendingPathComponent("a.jsonl")
        let persistence = JSONLScanCachePersistence(
            namespace: "claude", schemaVersion: 1, directory: base.appendingPathComponent("cache"),
            writeDebounce: .seconds(60)
        )
        func scan(_ scanner: IncrementalJSONLScanner<ClaudeLogUsageScanner.Entry>) async throws -> [ClaudeLogUsageScanner.Entry] {
            let rows = await scanner.items(
                from: JSONLScanning.jsonlFiles(under: base), since: .distantPast, tailParser: ClaudeLogUsageScanner.tailParser
            )
            return try XCTUnwrap(rows)
        }
        func assertPairsShare(_ rows: [ClaudeLogUsageScanner.Entry], file: StaticString = #filePath, line: UInt = #line) {
            for pair in stride(from: 0, to: rows.count, by: 2) {
                for id in [\ClaudeLogUsageScanner.Entry.messageID, \.requestID] {
                    XCTAssertEqual(rows[pair][keyPath: id], rows[pair + 1][keyPath: id], file: file, line: line)
                    XCTAssertEqual(address(rows[pair][keyPath: id]), address(rows[pair + 1][keyPath: id]), file: file, line: line)
                }
            }
        }

        let scanner = IncrementalJSONLScanner<ClaudeLogUsageScanner.Entry>(persistence: persistence)
        try lines("first").write(to: log)
        assertPairsShare(try await scan(scanner))
        let handle = try FileHandle(forWritingTo: log)
        try handle.seekToEnd()
        try handle.write(contentsOf: lines("second"))
        try handle.close()
        let grown = try await scan(scanner)
        XCTAssertEqual(grown.count, 4)
        assertPairsShare(grown)

        await scanner.flushPendingWrites()
        let loaded = try await scan(IncrementalJSONLScanner(persistence: persistence))
        XCTAssertEqual(loaded, grown)
        assertPairsShare(loaded)
    }

    func testEquivalentTextsWithOtherBytesAreKept() {
        let composed = "message-identifier-é", decomposed = "message-identifier-e\u{301}"
        XCTAssertEqual(composed, decomposed)
        let rows = [composed, decomposed, composed].map {
            GrokLogUsageScanner.Entry(eventID: $0, timestamp: Date(), model: "", tokens: TokenBreakdown())
        }
        let compacted = SharedStrings.compacted(rows)
        XCTAssertEqual(compacted.map { Array($0.eventID!.utf8) }, rows.map { Array($0.eventID!.utf8) })
    }

    func testOtherRowsPassThrough() {
        XCTAssertEqual(SharedStrings.compacted([3, 1]), [3, 1])
    }

    private func lines(_ id: String) -> Data {
        let line = #"{"timestamp":"2026-07-12T10:00:00.000Z","requestId":"request-identifier-\#(id)","message":{"id":"message-identifier-\#(id)","model":"m","usage":{"input_tokens":1,"output_tokens":2}}}"# + "\n"
        return Data((line + line).utf8)
    }

    private func address(_ string: String?) -> UnsafePointer<UInt8>? {
        string?.utf8.withContiguousStorageIfAvailable { $0.baseAddress } ?? nil
    }
}
