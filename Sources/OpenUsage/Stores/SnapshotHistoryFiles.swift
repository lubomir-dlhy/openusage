import CryptoKit
import Foundation

/// Keeps each card's daily history in its own file, so the snapshot blob in `UserDefaults` stays small.
/// A file is named after the hash of its contents and never changes, so whichever blob names it, from
/// the app or the CLI, always gets exactly the history it was saved with.
struct SnapshotHistoryFiles {
    /// How long a file nobody names is kept: another process may be about to name it, or still read it.
    static let unusedRetention: TimeInterval = 10 * 60

    let directory: URL

    /// `nil` without a bundle identifier (an unbundled development run); history then stays in the blob.
    /// One folder per identifier, because each app identity has its own blob naming the files.
    static func directory(bundleIdentifier: String?) -> URL? {
        bundleIdentifier.map {
            FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("OpenUsage/snapshot-history", isDirectory: true)
                .appendingPathComponent($0, isDirectory: true)
        }
    }

    func contains(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: url(name).path)
    }

    func write(_ history: ProviderUsageHistory) throws -> String {
        let data = try JSONEncoder().encode(history)
        let name = Self.name(for: data)
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]
        )
        try data.write(to: url(name), options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url(name).path)
        return name
    }

    func read(_ name: String) throws -> ProviderUsageHistory {
        let data = try Data(contentsOf: url(name))
        guard Self.name(for: data) == name else { throw CocoaError(.fileReadCorruptFile) }
        return try JSONDecoder().decode(ProviderUsageHistory.self, from: data)
    }

    /// Starts the retention clock for a file the blob just stopped naming.
    func retire(_ name: String) {
        guard contains(name) else { return }
        do {
            try FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: url(name).path)
        } catch {
            AppLog.warn(.cache, "could not retire a history file: \(error.localizedDescription)")
        }
    }

    func removeUnused(keeping names: Set<String>, now: Date = Date()) {
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        do {
            let files = try FileManager.default.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: [.contentModificationDateKey]
            )
            for file in files where !names.contains(file.lastPathComponent) {
                let modified = try file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                guard let modified, now.timeIntervalSince(modified) > Self.unusedRetention else { continue }
                try FileManager.default.removeItem(at: file)
            }
        } catch CocoaError.fileNoSuchFile, CocoaError.fileReadNoSuchFile {
            // The other process cleaned up first.
        } catch {
            AppLog.warn(.cache, "could not remove unused history files: \(error.localizedDescription)")
        }
    }

    private func url(_ name: String) -> URL { directory.appendingPathComponent(name) }

    private static func name(for data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() + ".json"
    }
}
