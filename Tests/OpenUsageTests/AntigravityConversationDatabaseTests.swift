import SQLite3
import XCTest
@testable import OpenUsage

/// The in-process reader against real database files, including ones that are locked, damaged, being
/// written, or removed.
final class AntigravityConversationDatabaseTests: XCTestCase {
    private let cli = SQLiteCLIAccessor()
    private let schema = """
        CREATE TABLE gen_metadata (idx INTEGER PRIMARY KEY, data BLOB);
        CREATE TABLE steps (idx INTEGER PRIMARY KEY, metadata BLOB);
        """

    private func makePath(_ sql: String? = nil) throws -> String {
        let path = try makeAntigravityDatabaseDirectory(for: self).paths[0]
        if let sql { try cli.execute(path: path, sql: sql) }
        return path
    }

    private func reader(_ path: String, timeout: TimeInterval = 5) -> any AntigravityDatabaseReading {
        AntigravitySQLiteOpener(queryTimeout: timeout).open(path: path)
    }

    private func generation(timestamp: UInt64? = UInt64(antigravityNow.timeIntervalSince1970) - 3_600) -> String {
        antigravityHex(antigravityGenerationBlob(model: "gemini-3.6-flash", input: 10, output: 5, timestamp: timestamp))
    }

    private func directory(_ path: String) -> String { (path as NSString).deletingLastPathComponent }

    /// Every storage class must yield the bytes SQLite's own `hex()` reports for it.
    func testValuesMatchSQLiteHexForEveryStorageClass() throws {
        let literals = ["X'00ff10'", "X''", "''", "'text \u{e9}'", "0", "-42", "9223372036854775807", "1.5", "zeroblob(3)"]
        for encoding in ["UTF-8", "UTF-16le"] {
            let path = try makePath("PRAGMA encoding = '\(encoding)';" + schema + literals.enumerated().map { index, literal in
                "INSERT INTO gen_metadata VALUES (\(index), \(literal)); INSERT INTO steps VALUES (\(index), \(literal));"
            }.joined())
            let expected = try (0..<literals.count).map { index in
                (try cli.queryValue(path: path, sql: "SELECT hex(data) FROM gen_metadata WHERE idx = \(index)") ?? "").lowercased()
            }

            let database = reader(path)
            let first = try database.generations(after: -1, includeSteps: true)
            let rows = try first + database.generations(after: XCTUnwrap(first.last).index, includeSteps: true)

            XCTAssertEqual(rows.map(\.index), Array(0..<literals.count))
            XCTAssertEqual(rows.map { $0.blob.map(antigravityHex) }, expected)
            XCTAssertEqual(rows.map { $0.stepMetadata.map(antigravityHex) }, expected)
        }
    }

    func testBatchesSkipNullDataAndDropOnlyOversizedValues() throws {
        let limit = AntigravityDbUsageScanner.maximumBlobBytes
        let path = try makePath(schema + """
            INSERT INTO gen_metadata VALUES (0, zeroblob(\(limit))), (1, zeroblob(\(limit + 1))), (2, NULL), (3, X'01');
            INSERT INTO steps VALUES (0, zeroblob(\(limit + 1))), (1, X'02'), (3, NULL);
            WITH RECURSIVE n(i) AS (SELECT 4 UNION ALL SELECT i + 1 FROM n WHERE i < 20)
            INSERT INTO gen_metadata SELECT i, X'03' FROM n;
            """)
        let database = reader(path)

        let rows = try database.generations(after: -1, includeSteps: true)
        XCTAssertEqual(rows.map(\.index), [0, 1, 3, 4, 5, 6, 7, 8])
        XCTAssertEqual(rows.prefix(3).map { $0.blob?.count }, [limit, nil, 1])
        XCTAssertEqual(rows.prefix(3).map { $0.stepMetadata?.count }, [nil, 1, nil])
        XCTAssertEqual(try database.generations(after: 18, includeSteps: false).map(\.index), [19, 20])
    }

    func testOversizedRecordInARealDatabaseWarnsOnceAndKeepsTheRest() async throws {
        let path = try makePath(schema + """
            INSERT INTO gen_metadata VALUES (0, zeroblob(\(AntigravityDbUsageScanner.maximumBlobBytes + 1))), (1, X'\(generation())');
            """)
        let recorder = Counter()
        let folder = directory(path)
        let scanner = AntigravityDbUsageScanner(
            conversationsDirectories: { [folder] }, oversizedBlobWarning: { _ in _ = recorder.next() }
        )

        for _ in 0..<2 {
            let scan = await scanner.scan(now: antigravityNow, pricing: antigravityPricing)
            XCTAssertEqual(try XCTUnwrap(scan).series.daily.first?.totalTokens, 15)
        }
        XCTAssertEqual(recorder.next(), 1)
    }

    func testMissingDatabaseReadsAsEmptyAndIsNotCreated() throws {
        let path = try makePath()
        try FileManager.default.removeItem(atPath: path)
        let database = reader(path)

        XCTAssertFalse(try database.hasStepMetadata())
        XCTAssertTrue(try database.generations(after: -1, includeSteps: false).isEmpty)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory(path)), [])
    }

    func testDamagedDatabasesReportSQLiteErrorsAndStayUntouched() throws {
        let garbage = try makePath()
        try Data(repeating: 0x5a, count: 8_192).write(to: URL(fileURLWithPath: garbage))
        let malformed = try makePath(schema + "INSERT INTO gen_metadata VALUES (0, zeroblob(20000));")
        let file = try FileHandle(forWritingTo: URL(fileURLWithPath: malformed))
        try file.seek(toOffset: 4_096)
        try file.write(contentsOf: Data(repeating: 0xff, count: 4_096))
        try file.close()
        let foreign = try makePath("CREATE TABLE other (id INTEGER);")

        for (path, message) in [
            (garbage, "file is not a database"),
            (malformed, "database disk image is malformed"),
            (foreign, "no such table: gen_metadata"),
        ] {
            let before = try Data(contentsOf: URL(fileURLWithPath: path))
            XCTAssertThrowsError(try reader(path).generations(after: -1, includeSteps: false)) {
                XCTAssertEqual($0 as? SQLiteError, .queryFailed(message))
            }
            XCTAssertEqual(try Data(contentsOf: URL(fileURLWithPath: path)), before)
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory(path)), ["conversation.db"])
        }
    }

    func testLockedDatabaseFailsAfterTheBusyTimeoutAndRecovers() async throws {
        let path = try makePath(schema + "INSERT INTO gen_metadata VALUES (0, X'\(generation())');")
        let writer = try Writer(path)
        try writer.execute("BEGIN EXCLUSIVE")
        let recorder = Counter()
        let folder = directory(path)
        let scanner = AntigravityDbUsageScanner(
            conversationsDirectories: { [folder] }, readFailureWarning: { _ in _ = recorder.next() }
        )

        let locked = await scanner.scan(now: antigravityNow, pricing: antigravityPricing)
        XCTAssertNil(locked)

        try writer.execute("ROLLBACK")
        let recovered = await scanner.scan(now: antigravityNow, pricing: antigravityPricing)
        XCTAssertEqual(try XCTUnwrap(recovered).series.daily.first?.totalTokens, 15)
        XCTAssertEqual(recorder.next(), 1)
    }

    /// A long query must be stopped by the deadline, not only by the busy timeout.
    func testLongQueryIsInterrupted() throws {
        let path = try makePath(schema + """
            WITH RECURSIVE n(i) AS (SELECT 0 UNION ALL SELECT i + 1 FROM n WHERE i < 200000)
            INSERT INTO gen_metadata SELECT i, NULL FROM n;
            """)
        XCTAssertThrowsError(try reader(path, timeout: 0.001).generations(after: -1, includeSteps: false)) {
            XCTAssertEqual($0 as? SQLiteError, .queryFailed("Query timed out after 0.001 seconds."))
        }
    }

    /// SQL stored in the file must not run: these would otherwise take gigabytes, minutes, or both.
    func testRecordsComputedByTheFileAreRefusedWithoutRunningThem() throws {
        let records = "CREATE TABLE gen_metadata (idx INTEGER PRIMARY KEY, data BLOB); INSERT INTO gen_metadata VALUES (0, X'01');"
        for sql in [
            "CREATE VIEW gen_metadata AS SELECT 1 AS idx, hex(zeroblob(400000000)) AS data;",
            "CREATE VIEW GEN_METADATA AS SELECT 1 AS idx, instr(zeroblob(50000000), zeroblob(24000000) || X'01') AS data;",
            "CREATE TABLE gen_metadata (idx INTEGER PRIMARY KEY, size, data BLOB AS (hex(zeroblob(size)))); INSERT INTO gen_metadata VALUES (0, 400000000);",
            "CREATE VIRTUAL TABLE gen_metadata USING fts5(idx, data);",
            records + "CREATE VIEW steps AS SELECT 0 AS idx, hex(zeroblob(400000000)) AS metadata;",
        ] {
            let path = try makePath(sql)
            XCTAssertThrowsError(try reader(path).generations(after: -1, includeSteps: true), sql) {
                XCTAssertEqual($0 as? SQLiteError, .queryFailed("Antigravity generation records are not stored in plain tables"))
            }
        }
        // Computed columns the scanner never reads are no reason to drop a conversation.
        let harmless = try makePath(records + "CREATE TABLE steps (idx INTEGER PRIMARY KEY, metadata BLOB, size AS (length(metadata)));")
        XCTAssertEqual(try reader(harmless).generations(after: -1, includeSteps: true).map(\.index), [0])
    }

    func testValueSizesAreBoundedEvenWhenLengthUnderreportsThem() throws {
        let path = try makePath(schema + """
            INSERT INTO gen_metadata VALUES (0, zeroblob(80000000)), (1, X'01'), (2, CAST(zeroblob(80000000) AS TEXT));
            """)
        XCTAssertThrowsError(try reader(path).generations(after: -1, includeSteps: false)) {
            XCTAssertEqual($0 as? SQLiteError, .queryFailed("string or blob too big"))
        }
        try cli.execute(path: path, sql: "DELETE FROM gen_metadata WHERE idx = 2")
        XCTAssertEqual(try reader(path).generations(after: -1, includeSteps: false).map(\.blob), [nil, [1]])
    }

    /// Damages every page of a rollback and a WAL database in fixed places. Each read must end in rows or
    /// an SQLite error, and never change the file.
    func testDamageAnywhereEndsInRowsOrAnErrorAndChangesNothing() throws {
        let source = try makePath("PRAGMA page_size = 1024; PRAGMA journal_mode = WAL;" + schema)
        let writer = try Writer(source)
        for index in 0..<24 {
            try writer.execute("INSERT INTO gen_metadata VALUES (\(index), zeroblob(\(index % 6 == 0 ? 3000 : 90))); INSERT INTO steps VALUES (\(index), X'0a02')")
            if index == 15 { try writer.execute("PRAGMA wal_checkpoint(TRUNCATE)") }
        }
        let database = try Data(contentsOf: URL(fileURLWithPath: source))
        let wal = try Data(contentsOf: URL(fileURLWithPath: source + "-wal"))
        let target = try makePath()
        var outcomes = (rows: 0, errors: 0)

        func read(_ database: Data, _ wal: Data?) throws {
            for suffix in ["-wal", "-shm"] { try? FileManager.default.removeItem(atPath: target + suffix) }
            try database.write(to: URL(fileURLWithPath: target))
            try wal?.write(to: URL(fileURLWithPath: target + "-wal"))
            let reader = reader(target)
            var last = -1
            do {
                while let next = try reader.generations(after: last, includeSteps: true).last?.index, next > last { last = next }
                outcomes.rows += 1
            } catch is SQLiteError {
                outcomes.errors += 1
            }
            XCTAssertEqual(try Data(contentsOf: URL(fileURLWithPath: target)), database)
        }

        for offset in stride(from: 0, to: database.count, by: 61) {
            var damaged = database
            damaged[offset] ^= 0xff
            try read(damaged, wal)
        }
        for page in 1..<(database.count / 1_024) {
            try read(database.prefix(page * 1_024 + 13), wal)
            try read(database.prefix(1_024) + database.suffix(from: page * 1_024) + database.dropFirst(1_024).prefix((page - 1) * 1_024), nil)
        }
        for offset in stride(from: 0, to: wal.count, by: 509) {
            var damaged = wal
            damaged[offset] ^= 0xff
            try read(database, damaged)
            try read(database, wal.prefix(offset))
        }
        XCTAssertGreaterThan(outcomes.rows, 0)
        XCTAssertGreaterThan(outcomes.errors, 0)
    }

    /// The link itself never changes, so watching it instead of its target would freeze the history.
    func testLinkedDatabaseIsReReadWhenItsTargetChanges() async throws {
        let target = try makePath(schema + "INSERT INTO gen_metadata VALUES (0, X'\(generation())');")
        let link = try makePath()
        try FileManager.default.removeItem(atPath: link)
        try FileManager.default.createSymbolicLink(atPath: link, withDestinationPath: target)
        let folder = directory(link)
        let scanner = AntigravityDbUsageScanner(conversationsDirectories: { [folder] })

        let first = await scanner.scan(now: antigravityNow, pricing: antigravityPricing)
        XCTAssertEqual(try XCTUnwrap(first).series.daily.first?.totalTokens, 15)

        try cli.execute(path: target, sql: "INSERT INTO gen_metadata VALUES (1, X'\(generation())')")
        let changed = await scanner.scan(now: antigravityNow, pricing: antigravityPricing)
        XCTAssertEqual(try XCTUnwrap(changed).series.daily.first?.totalTokens, 30)

        let writer = try Writer(target)
        try writer.execute("PRAGMA journal_mode = WAL; INSERT INTO gen_metadata VALUES (2, X'\(generation())')")
        let walChanged = await scanner.scan(now: antigravityNow, pricing: antigravityPricing)
        XCTAssertEqual(try XCTUnwrap(walChanged).series.daily.first?.totalTokens, 45)
    }

    func testNamedPipesAreReportedInsteadOfBlockingTheScan() async throws {
        let path = try makePath(schema + "INSERT INTO gen_metadata VALUES (0, X'\(generation())');")
        XCTAssertEqual(mkfifo(directory(path) + "/pipe.db", 0o644), 0)
        let recorder = Counter()
        let folder = directory(path)
        let scan = await AntigravityDbUsageScanner(
            conversationsDirectories: { [folder] }, readFailureWarning: { _ in _ = recorder.next() }
        ).scan(now: antigravityNow, pricing: antigravityPricing)

        XCTAssertEqual(try XCTUnwrap(scan).series.daily.first?.totalTokens, 15)
        XCTAssertEqual(recorder.next(), 1)
    }

    /// The read lock is released between batches, so a writer can commit while a scan is under way.
    func testConcurrentWALWritesAreSeenByLaterBatchesAndNotBlocked() throws {
        let path = try makePath("PRAGMA journal_mode = WAL;" + schema)
        let writer = try Writer(path)
        for index in 0..<8 { try writer.execute("INSERT INTO gen_metadata VALUES (\(index), X'01')") }
        let database = reader(path)

        XCTAssertEqual(try database.generations(after: -1, includeSteps: true).count, 8)
        try writer.execute("INSERT INTO gen_metadata VALUES (8, X'02')")
        XCTAssertEqual(try database.generations(after: 7, includeSteps: true).map(\.blob), [[2]])
        try writer.execute("PRAGMA wal_checkpoint(TRUNCATE)")
        XCTAssertEqual(try database.generations(after: 7, includeSteps: true).map(\.index), [8])
    }

    /// SQLite refuses a read-only open of a WAL database whose sidecars are gone, so this needs the
    /// `query_only` retry.
    func testReadsAWALDatabaseWithoutSidecarsAndNeverChangesIt() throws {
        let path = try makePath("PRAGMA journal_mode = WAL;" + schema + "INSERT INTO gen_metadata VALUES (0, X'07'); PRAGMA wal_checkpoint(TRUNCATE);")
        for suffix in ["-wal", "-shm"] { try? FileManager.default.removeItem(atPath: path + suffix) }
        let before = try Data(contentsOf: URL(fileURLWithPath: path))

        XCTAssertEqual(try reader(path).generations(after: -1, includeSteps: true).map(\.blob), [[7]])
        XCTAssertEqual(try Data(contentsOf: URL(fileURLWithPath: path)), before)
    }

    /// macOS tells SQLite about the deletion asynchronously, so the read may still finish or end early.
    func testDatabaseDeletedBetweenBatchesIsNoErrorAndIsNotRecreated() throws {
        let path = try makePath(schema + (0..<9).map { "INSERT INTO gen_metadata VALUES (\($0), X'01');" }.joined())
        let database = reader(path)
        XCTAssertEqual(try database.generations(after: -1, includeSteps: false).count, 8)
        try FileManager.default.removeItem(atPath: path)

        let remaining = try database.generations(after: 7, includeSteps: false).map(\.index)
        XCTAssertTrue([[], [8]].contains(remaining))
        XCTAssertFalse(FileManager.default.fileExists(atPath: path))
    }

    func testCancellationStopsBetweenRows() async throws {
        let path = try makePath(schema + "INSERT INTO gen_metadata VALUES (0, X'01'), (1, X'01');")
        let count = try await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try AntigravitySQLiteOpener().open(path: path).generations(after: -1, includeSteps: false).count
        }.value
        XCTAssertEqual(count, 0)
    }

    func testScanningManyBatchesStartsNoProcessAndLeaksNoDescriptors() async throws {
        let rows = AntigravityDbUsageScanner.batchSize * 20
        let path = try makePath(schema + "BEGIN;" + (0..<rows).map { "INSERT INTO gen_metadata VALUES (\($0), X'\(generation())');" }.joined() + "COMMIT;")
        let folder = directory(path)
        let childFaults = reapedChildPageFaults()

        for _ in 0..<3 {
            let scan = await AntigravityDbUsageScanner(conversationsDirectories: { [folder] })
                .scan(now: antigravityNow, pricing: antigravityPricing)
            XCTAssertEqual(try XCTUnwrap(scan).series.daily.first?.totalTokens, rows * 15)
        }
        XCTAssertEqual(reapedChildPageFaults(), childFaults, "A subprocess cannot run without page faults")
        XCTAssertEqual(openDescriptors(on: path), 0)
    }

    private func reapedChildPageFaults() -> Int {
        var usage = rusage()
        getrusage(RUSAGE_CHILDREN, &usage)
        return usage.ru_minflt + usage.ru_majflt
    }

    private func openDescriptors(on path: String) -> Int {
        let target = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        return (0..<getdtablesize()).filter { descriptor in
            var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
            guard fcntl(descriptor, F_GETPATH, &buffer) == 0 else { return false }
            let opened = String(decoding: buffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
            return URL(fileURLWithPath: opened).resolvingSymlinksInPath().path == target
        }.count
    }
}

/// A second connection holding locks or committing while the reader is at work.
private final class Writer {
    private var connection: OpaquePointer?

    init(_ path: String) throws {
        guard sqlite3_open(path, &connection) == SQLITE_OK else { throw SQLiteError.queryFailed("open") }
    }

    deinit { sqlite3_close(connection) }

    func execute(_ sql: String) throws {
        guard sqlite3_exec(connection, sql, nil, nil, nil) == SQLITE_OK else {
            throw SQLiteError.queryFailed(String(cString: sqlite3_errmsg(connection)))
        }
    }
}
