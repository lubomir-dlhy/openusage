import XCTest
@testable import OpenUsage

/// Against real databases: an unchanged one is not queried again, and any change is seen.
final class OpenCodeRowCacheTests: XCTestCase {
    private let now = OpenUsageISO8601.date(from: "2026-07-12T12:00:00.000Z")!

    private final class CountingSQLite: SQLiteAccessing, @unchecked Sendable {
        let base = SQLiteCLIAccessor()
        private(set) var queries = 0
        var fails = false

        func queryValue(path: String, sql: String) throws -> String? {
            queries += 1
            if fails { throw SQLiteError.queryFailed("locked") }
            return try base.queryValue(path: path, sql: sql)
        }

        func execute(path: String, sql: String) throws { try base.execute(path: path, sql: sql) }
    }

    private func makeDatabase() throws -> String {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        let path = directory.appendingPathComponent("opencode.db").path
        try SQLiteCLIAccessor().execute(path: path, sql: """
            PRAGMA journal_mode=WAL;
            CREATE TABLE message (id TEXT PRIMARY KEY, time_created INTEGER, data TEXT);
            \(insert("a", cost: 1));
            """)
        return path
    }

    private func insert(_ id: String, cost: Int) -> String {
        let time = Int(now.timeIntervalSince1970 * 1000) - 3_600_000
        return """
            INSERT INTO message VALUES ('\(id)',\(time),
              '{"role":"assistant","providerID":"opencode-go","modelID":"glm","cost":\(cost),"tokens":{"total":5}}')
            """
    }

    private func cost(_ scanner: OpenCodeUsageScanner, now: Date? = nil) async throws -> Double? {
        try await scanner.scan(now: now ?? self.now)?.logScan.series.daily.compactMap(\.costUSD).reduce(0, +)
    }

    func testUnchangedDatabaseIsReadOnceAndEveryChangeIsSeen() async throws {
        let path = try makeDatabase()
        let sqlite = CountingSQLite()
        let scanner = OpenCodeUsageScanner(sqlite: sqlite, databasePaths: { [path] })

        var total = try await cost(scanner)
        XCTAssertEqual(total, 1)
        let firstRead = sqlite.queries
        total = try await cost(scanner)
        XCTAssertEqual(total, 1)
        XCTAssertEqual(sqlite.queries, firstRead)

        let writes = [
            (insert("b", cost: 2), 3.0),
            ("UPDATE message SET data = replace(data, '\"cost\":2', '\"cost\":4') WHERE id = 'b'", 5),
            ("DELETE FROM message WHERE id = 'a'; PRAGMA wal_checkpoint(TRUNCATE)", 4),
        ]
        for (sql, expected) in writes {
            try sqlite.execute(path: path, sql: sql)
            total = try await cost(scanner)
            XCTAssertEqual(total, expected, sql)
        }

        let before = sqlite.queries
        _ = try await cost(scanner, now: now.addingTimeInterval(86_400))
        XCTAssertGreaterThan(sqlite.queries, before, "a new day moves the window")
    }

    func testChangesBehindALinkAreSeen() async throws {
        let path = try makeDatabase()
        let link = path + ".link.db"
        try FileManager.default.createSymbolicLink(atPath: link, withDestinationPath: path)
        let sqlite = CountingSQLite()
        let scanner = OpenCodeUsageScanner(sqlite: sqlite, databasePaths: { [link] })

        _ = try await cost(scanner)
        try sqlite.execute(path: path, sql: insert("b", cost: 2))

        let total = try await cost(scanner)
        XCTAssertEqual(total, 3)
    }

    func testFailedReadIsNotRemembered() async throws {
        let path = try makeDatabase()
        let sqlite = CountingSQLite()
        sqlite.fails = true
        let scanner = OpenCodeUsageScanner(sqlite: sqlite, databasePaths: { [path] })

        do {
            _ = try await scanner.scan(now: now)
            XCTFail("expected the read to fail")
        } catch {}
        sqlite.fails = false

        let total = try await cost(scanner)
        XCTAssertEqual(total, 1)
    }

    func testCodexSliceIsReadOnceButItsLoginIsCheckedEveryTime() async throws {
        let path = try makeDatabase()
        let time = Int(now.timeIntervalSince1970 * 1000) - 3_600_000
        try SQLiteCLIAccessor().execute(path: path, sql: """
            INSERT INTO message VALUES ('c',\(time),
              '{"role":"assistant","providerID":"openai","modelID":"m","cost":0,"finish":"stop","time":{"completed":\(time)},"tokens":{"input":7}}')
            """)
        let files = FakeFiles(["/oc/auth.json": #"{"openai":{"type":"oauth","access":"t"}}"#])
        let sqlite = CountingSQLite()
        let scanner = OpenCodeCodexUsageScanner(
            authStore: openCodeAuthStore(files: files), sqlite: sqlite, databasePaths: { [path] }
        )

        let first = await scanner.scan(now: now, pricing: .empty)
        let queries = sqlite.queries
        let second = await scanner.scan(now: now, pricing: .empty)
        XCTAssertEqual(first?.unknownModelsByDay.values.first, ["m"])
        XCTAssertEqual(second?.unknownModelsByDay, first?.unknownModelsByDay)
        XCTAssertEqual(sqlite.queries, queries)

        files.files["/oc/auth.json"] = #"{"openai":{"type":"api","key":"k"}}"#
        let signedOut = await scanner.scan(now: now, pricing: .empty)
        XCTAssertNil(signedOut)
    }
}
