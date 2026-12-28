import XCTest
@testable import OpenUsage

/// A growing log changes on every refresh. Saving its whole record each time cost far more disk writes
/// than reading a few appended lines again after a relaunch, so a running app saves only now and then.
final class LogCacheWriteIntervalTests: XCTestCase {
    private var base: URL!
    private var log: URL!

    override func setUp() async throws {
        base = FileManager.default.temporaryDirectory.appendingPathComponent("LogCacheWriteInterval-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        log = base.appendingPathComponent("active.jsonl")
        try Data("1\n".utf8).write(to: log)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: base)
    }

    func testAGrowingLogIsSavedOnceAndARelaunchReadsOnlyTheAppendedLines() async throws {
        let reads = Reads()
        let scanner = makeScanner(interval: .seconds(3600))
        try await expect([1], from: scanner, reads: reads)
        await scanner.waitForPendingWritesForTesting()
        let saved = try cacheFiles()
        XCTAssertEqual(saved.count, 2, "the first scan is saved right away")

        for value in 2...4 {
            try append(value)
            try await expect(Array(1...value), from: scanner, reads: reads)
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertEqual(try cacheFiles(), saved, "later scans must not rewrite the record or the manifest")

        // Quitting here drops the unsaved part; the next launch continues from the saved offset.
        let relaunchReads = Reads()
        try await expect([1, 2, 3, 4], from: makeScanner(interval: .seconds(3600)), reads: relaunchReads)
        XCTAssertEqual(relaunchReads.starts, [2])
    }

    func testUnsavedRowsAreSavedOnceTheIntervalHasPassed() async throws {
        let scanner = makeScanner(interval: .milliseconds(200))
        try await expect([1], from: scanner, reads: Reads())
        await scanner.waitForPendingWritesForTesting()
        try append(2)
        try await expect([1, 2], from: scanner, reads: Reads())
        await scanner.waitForPendingWritesForTesting()

        let relaunchReads = Reads()
        try await expect([1, 2], from: makeScanner(interval: .zero), reads: relaunchReads)
        XCTAssertEqual(relaunchReads.starts, [])
    }

    func testTheCLIStillSavesEverythingBeforeItExits() async throws {
        let scanner = makeScanner(interval: .seconds(3600))
        try await expect([1], from: scanner, reads: Reads())
        await scanner.flushPendingWrites()
        try append(2)
        try await expect([1, 2], from: scanner, reads: Reads())
        await scanner.flushPendingWrites()

        let relaunchReads = Reads()
        try await expect([1, 2], from: makeScanner(interval: .zero), reads: relaunchReads)
        XCTAssertEqual(relaunchReads.starts, [])
    }

    func testAScanWhoseOnlyChangeWasTurnedDownIsTriedAgainAfterTheNextScan() async throws {
        let scanner = makeScanner(interval: .seconds(3600))
        let stale = try discovered()
        try append(2)
        _ = await scanner.items(
            from: [stale], since: .distantPast, cacheIdentity: "home", tailParser: Reads().parser
        )
        await scanner.waitForPendingWritesForTesting()

        try await expect([1, 2], from: scanner, reads: Reads())
        await scanner.waitForPendingWritesForTesting()
        let relaunchReads = Reads()
        try await expect([1, 2], from: makeScanner(interval: .zero), reads: relaunchReads)
        XCTAssertEqual(relaunchReads.starts, [])
    }

    private func makeScanner(interval: Duration) -> IncrementalJSONLScanner<Int> {
        IncrementalJSONLScanner(persistence: JSONLScanCachePersistence(
            namespace: "test", schemaVersion: 1, directory: base.appendingPathComponent("cache"),
            writeDebounce: .milliseconds(1), minimumWriteInterval: interval
        ))
    }

    private func expect(
        _ expected: [Int], from scanner: IncrementalJSONLScanner<Int>, reads: Reads, line: UInt = #line
    ) async throws {
        let items = await scanner.items(
            from: [try discovered()], since: .distantPast, cacheIdentity: "home", tailParser: reads.parser
        )
        XCTAssertEqual(items, expected, line: line)
    }

    private func append(_ value: Int) throws {
        let handle = try FileHandle(forWritingTo: log)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data("\(value)\n".utf8))
        try handle.close()
    }

    private func discovered() throws -> JSONLScanning.DiscoveredFile {
        let values = try URL(fileURLWithPath: log.path)
            .resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        return JSONLScanning.DiscoveredFile(
            path: log.path,
            size: try XCTUnwrap(values.fileSize),
            mtime: try XCTUnwrap(values.contentModificationDate)
        )
    }

    /// Saves are atomic, so every rewrite gives the file a new inode.
    private func cacheFiles() throws -> [String: UInt64] {
        let cache = base.appendingPathComponent("cache")
        return try FileManager.default.subpathsOfDirectory(atPath: cache.path)
            .filter { $0.hasSuffix(".plist") }
            .reduce(into: [:]) { result, path in
                let attributes = try FileManager.default.attributesOfItem(atPath: cache.appendingPathComponent(path).path)
                result[path] = attributes[.systemFileNumber] as? UInt64
            }
    }
}

/// Records where each parse started, which shows whether a file was resumed, reread, or not read at all.
private final class Reads: @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [Int] = []
    var starts: [Int] { lock.withLock { recorded } }

    var parser: JSONLTailParser<Int> {
        let integers = JSONLTailParser<Int>.stateless { data in
            String(decoding: data, as: UTF8.self).split(separator: "\n").compactMap { Int($0) }
        }
        return JSONLTailParser { path, start, upTo, state in
            self.lock.withLock { self.recorded.append(start) }
            return try integers.read(path, start, upTo, state)
        }
    }
}
