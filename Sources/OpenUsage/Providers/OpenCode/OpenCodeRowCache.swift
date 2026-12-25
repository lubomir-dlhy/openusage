import Darwin
import Foundation
import os

/// One scanner's parsed rows per database, reused while neither the database nor its WAL has changed.
final class OpenCodeRowCache<Row: Sendable>: Sendable {
    private struct Entry: Sendable {
        var files: [FileStamp?]
        var query: String
        var rows: [Row]?
    }

    private let entries = OSAllocatedUnfairLock<[String: Entry]>(initialState: [:])

    /// `query` identifies everything besides the file that selects rows (window, credential bound).
    func rows(path: String, query: String, read: () throws -> [Row]?) throws -> [Row]? {
        // Stamped before the read, so a write landing during it causes one extra read, never a stale hit.
        let files = Self.stamps(path: path)
        if let files, let entry = entries.withLock({ $0[path] }), entry.files == files, entry.query == query {
            return entry.rows
        }
        let rows = try read()
        let entry = files.map { Entry(files: $0, query: query, rows: rows) }
        entries.withLock { $0[path] = entry }
        return rows
    }

    /// Nil when the database can't be examined; its rows are then never reused.
    private static func stamps(path: String) -> [FileStamp?]? {
        // SQLite keeps the WAL beside the real file, not beside a link to it.
        let path = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        guard let database = FileStamp(path: path) else { return nil }
        return [database, FileStamp(path: path + "-wal")]
    }

    private struct FileStamp: Equatable, Sendable {
        var device: Int32
        var inode: UInt64
        var size: Int64
        var changedSeconds: Int
        var changedNanoseconds: Int

        init?(path: String) {
            var info = stat()
            guard stat(path, &info) == 0 else { return nil }
            device = info.st_dev
            inode = info.st_ino
            size = info.st_size
            changedSeconds = info.st_ctimespec.tv_sec
            changedNanoseconds = info.st_ctimespec.tv_nsec
        }
    }
}
