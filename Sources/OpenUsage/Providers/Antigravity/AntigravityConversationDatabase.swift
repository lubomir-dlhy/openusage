import Foundation
import SQLite3

struct AntigravityGenerationRow {
    let index: Int
    /// nil when the record is larger than `AntigravityDbUsageScanner.maximumBlobBytes`.
    let blob: [UInt8]?
    let stepMetadata: [UInt8]?
}

/// Opens one conversation database for the length of one read pass.
protocol AntigravityDatabaseOpening: Sendable {
    func open(path: String) -> any AntigravityDatabaseReading
}

protocol AntigravityDatabaseReading {
    func hasStepMetadata() throws -> Bool
    /// The next batch of at most `AntigravityDbUsageScanner.batchSize` rows; cut short on cancellation.
    func generations(after index: Int, includeSteps: Bool) throws -> [AntigravityGenerationRow]
}

struct AntigravitySQLiteOpener: AntigravityDatabaseOpening {
    var queryTimeout: TimeInterval = 5

    func open(path: String) -> any AntigravityDatabaseReading {
        AntigravityConversationDatabase(path: path, queryTimeout: queryTimeout)
    }
}

/// Reads a conversation database in-process: one read-only connection, opened on first use, with the
/// blobs copied straight out of SQLite.
final class AntigravityConversationDatabase: AntigravityDatabaseReading {
    private struct Failure: Error {
        let code: Int32
        let message: String
    }

    /// Bounds a text value that `length()` underreports because it contains a NUL.
    private static let maximumValueBytes: Int32 = 64 * 1_048_576

    private let path: String
    private let queryTimeout: TimeInterval
    private var connection: OpaquePointer?
    private var isReady = false
    private var usesQueryOnly = false
    private var deadline = DispatchTime.distantFuture

    init(path: String, queryTimeout: TimeInterval) {
        self.path = path
        self.queryTimeout = queryTimeout
    }

    deinit {
        sqlite3_close(connection)
    }

    func hasStepMetadata() throws -> Bool {
        try query(AntigravityDbUsageScanner.stepMetadataProbeSQL) { _ in true }.first ?? false
    }

    func generations(after index: Int, includeSteps: Bool) throws -> [AntigravityGenerationRow] {
        try query(AntigravityDbUsageScanner.dataSQL(after: index, includeSteps: includeSteps)) { statement in
            guard sqlite3_column_type(statement, 0) == SQLITE_INTEGER else {
                throw SQLiteError.queryFailed("Antigravity generation index is not an integer")
            }
            return AntigravityGenerationRow(
                index: Int(sqlite3_column_int64(statement, 0)),
                blob: try self.bytes(statement, column: 1),
                stepMetadata: includeSteps ? try self.bytes(statement, column: 2) : nil
            )
        }
    }

    /// A WAL-mode database whose `-shm` file cannot be opened read-only fails on its first query. Retry
    /// with a connection that may set up the WAL sidecars but is still refused any write by
    /// `PRAGMA query_only`; a genuine error fails the same way again.
    private func query<Row>(_ sql: String, row: (OpaquePointer) throws -> Row) throws -> [Row] {
        do {
            do {
                return try run(sql, row: row)
            } catch let failure as Failure where !usesQueryOnly && failure.code != SQLITE_INTERRUPT {
                isReady = false
                usesQueryOnly = true
                return try run(sql, row: row)
            }
        } catch let failure as Failure {
            throw SQLiteError.queryFailed(
                failure.code == SQLITE_INTERRUPT
                    ? "Query timed out after \(queryTimeout) seconds."
                    : failure.message
            )
        }
    }

    private func run<Row>(_ sql: String, row: (OpaquePointer) throws -> Row) throws -> [Row] {
        deadline = .now() + queryTimeout
        if !isReady {
            // Also reached on the retry after SQLite fails because the database was deleted mid-read.
            guard FileManager.default.fileExists(atPath: path) else { return [] }
            try connect()
            try rejectComputedRecords()
            isReady = true
        }

        var statement: OpaquePointer?
        try check(sqlite3_prepare_v2(connection, sql, -1, &statement, nil))
        defer { sqlite3_finalize(statement) }
        guard let statement else { return [] }

        var rows: [Row] = []
        while !Task.isCancelled {
            let status = sqlite3_step(statement)
            if status == SQLITE_DONE { break }
            guard status == SQLITE_ROW else { throw failure(status) }
            rows.append(try row(statement))
            // The progress handler counts SQLite instructions, so slow blob reads need their own check.
            if DispatchTime.now() >= deadline { throw failure(SQLITE_INTERRUPT) }
        }
        return rows
    }

    private func connect() throws {
        sqlite3_close(connection)
        connection = nil
        // Without SQLITE_OPEN_CREATE neither mode can create a database that has just been deleted.
        let mode = usesQueryOnly ? SQLITE_OPEN_READWRITE : SQLITE_OPEN_READONLY
        try check(sqlite3_open_v2(path, &connection, mode, nil))
        sqlite3_busy_timeout(connection, 1_000)
        sqlite3_progress_handler(connection, 1_000, { context in
            let database = Unmanaged<AntigravityConversationDatabase>.fromOpaque(context!).takeUnretainedValue()
            return DispatchTime.now() >= database.deadline ? 1 : 0
        }, Unmanaged.passUnretained(self).toOpaque())
        sqlite3_limit(connection, SQLITE_LIMIT_LENGTH, Self.maximumValueBytes)
        // SQLite's recommended settings for files from an untrusted source.
        try check(sqlite3_exec(
            connection, "PRAGMA trusted_schema = OFF; PRAGMA cell_size_check = ON; PRAGMA mmap_size = 0", nil, nil, nil
        ))
        if usesQueryOnly {
            try check(sqlite3_exec(connection, "PRAGMA query_only = ON", nil, nil, nil))
        }
    }

    /// A view, virtual table, or generated column runs SQL stored in the file, and one function call in it
    /// can use gigabytes or run for minutes where the progress handler cannot stop it.
    private func rejectComputedRecords() throws {
        var statement: OpaquePointer?
        try check(sqlite3_prepare_v2(connection, Self.computedRecordsSQL, -1, &statement, nil))
        defer { sqlite3_finalize(statement) }
        switch sqlite3_step(statement) {
        case SQLITE_DONE: return
        case SQLITE_ROW: throw SQLiteError.queryFailed("Antigravity generation records are not stored in plain tables")
        case let status: throw failure(status)
        }
    }

    /// The schema check comes first so that `table_xinfo` never loads a virtual table.
    private static let computedRecordsSQL = """
        SELECT 1 FROM sqlite_schema
        WHERE type IN ('table', 'view') AND name COLLATE NOCASE IN ('gen_metadata', 'steps') AND sql NOT LIKE 'CREATE TABLE%'
        UNION ALL
        SELECT 1 FROM pragma_table_xinfo('gen_metadata') WHERE hidden = 2 AND name COLLATE NOCASE IN ('idx', 'data')
        UNION ALL
        SELECT 1 FROM pragma_table_xinfo('steps') WHERE hidden = 2 AND name COLLATE NOCASE IN ('idx', 'metadata')
        LIMIT 1
        """

    private func check(_ status: Int32) throws {
        guard status == SQLITE_OK else { throw failure(status) }
    }

    private func failure(_ status: Int32) -> Failure {
        Failure(code: status, message: String(cString: sqlite3_errmsg(connection)))
    }

    /// Integer and text values convert to the same bytes `hex()` would encode. An empty blob has no
    /// pointer, so only the column type tells it apart from NULL.
    private func bytes(_ statement: OpaquePointer, column: Int32) throws -> [UInt8]? {
        guard sqlite3_column_type(statement, column) != SQLITE_NULL else { return nil }
        let pointer = sqlite3_column_blob(statement, column)
        let count = Int(sqlite3_column_bytes(statement, column))
        guard let pointer else {
            if sqlite3_errcode(connection) == SQLITE_NOMEM { throw failure(SQLITE_NOMEM) }
            return []
        }
        return Array(UnsafeRawBufferPointer(start: pointer, count: count))
    }
}
