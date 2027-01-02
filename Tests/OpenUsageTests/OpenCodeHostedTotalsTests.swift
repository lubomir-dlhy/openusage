import XCTest
@testable import OpenUsage

final class OpenCodeHostedTotalsTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func database() throws -> String {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try FileManager.default.removeItem(at: url) }
        let file = url.appendingPathComponent("opencode.db")
        try Data().write(to: file)
        return file.path
    }

    private func payload(_ count: Int, cost: Int = 1) -> String {
        let ms = Int(now.timeIntervalSince1970 * 1000)
        return "[" + (0..<count).map { id in
            #"[\#(ms),\#(cost),10,"glm","opencode-go","msg-\#(id)"]"#
        }.joined(separator: ",") + "]"
    }

    private func cost(_ scanner: OpenCodeUsageScanner) async throws -> Double? {
        try await scanner.scan(now: now)?.logScan.series.daily.first?.costUSD
    }

    func testOrderedDatabasesDecideWhichDuplicateWins() async throws {
        let a = try database(), b = try database()
        let sqlite = OpenCodeFakeSQLite(data: [a: payload(1), b: payload(2, cost: 3)])
        var scanner = OpenCodeUsageScanner(sqlite: sqlite, databasePaths: { [a, b] })
        var total = try await cost(scanner)
        XCTAssertEqual(total, 4)
        scanner.databasePaths = { [b, a] }
        total = try await cost(scanner)
        XCTAssertEqual(total, 6)
        scanner.databasePaths = { [a] }
        total = try await cost(scanner)
        XCTAssertEqual(total, 1)
    }

    func testWALChangeFailureAndRecovery() async throws {
        let a = try database(), b = try database()
        let sqlite = OpenCodeFakeSQLite(data: [a: payload(1), b: payload(2)])
        let scanner = OpenCodeUsageScanner(sqlite: sqlite, databasePaths: { [a, b] })
        var total = try await cost(scanner)
        XCTAssertEqual(total, 2)

        let wal = URL(fileURLWithPath: b + "-wal")
        try Data([1]).write(to: wal)
        sqlite.data[b] = payload(2, cost: 3)
        total = try await cost(scanner)
        XCTAssertEqual(total, 4)

        try Data([1, 2]).write(to: wal)
        sqlite.failing = [b]
        total = try await cost(scanner)
        XCTAssertEqual(total, 1)
        sqlite.failing = []
        sqlite.data[b] = payload(2, cost: 5)
        total = try await cost(scanner)
        XCTAssertEqual(total, 6)
    }

    func testUnstampableDatabaseAndWindowRollover() async throws {
        let path = try database()
        let sqlite = OpenCodeFakeSQLite(data: [path: payload(1)])
        let scanner = OpenCodeUsageScanner(sqlite: sqlite, databasePaths: { [path] })
        var total = try await cost(scanner)
        XCTAssertEqual(total, 1)
        let later = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 31, to: now))
        let expired = try await scanner.scan(now: later)
        XCTAssertEqual(expired?.logScan.series.daily, [])

        try FileManager.default.removeItem(atPath: path)
        for value in [2, 3] {
            sqlite.data[path] = payload(1, cost: value)
            total = try await cost(scanner)
            XCTAssertEqual(total, Double(value))
        }
    }

    // OPENCODE_BENCH=1 swift test -c release --filter OpenCodeHostedTotalsTests/testWarmScans
    func testWarmScans() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["OPENCODE_BENCH"] == "1")
        for count in [10, 50_000] {
            let path = try database()
            let sqlite = OpenCodeFakeSQLite(data: [path: payload(count)])
            let scanner = OpenCodeUsageScanner(sqlite: sqlite, databasePaths: { [path] })
            let first = try await scanner.scan(now: now)
            XCTAssertEqual(first?.logScan.series.daily.first?.totalTokens, count * 10)
            var samples: [Double] = []
            for _ in 0..<21 {
                let start = DispatchTime.now().uptimeNanoseconds
                let result = try await scanner.scan(now: now)
                samples.append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6)
                XCTAssertEqual(result?.logScan.series, first?.logScan.series)
                XCTAssertEqual(result?.logScan.modelUsage, first?.logScan.modelUsage)
            }
            print("Hosted warm scan, \(count) rows, median of 21: \(samples.sorted()[10]) ms")
        }
    }
}
