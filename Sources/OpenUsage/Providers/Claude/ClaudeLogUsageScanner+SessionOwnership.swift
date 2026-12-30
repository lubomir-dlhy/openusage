import Foundation

/// Who owns each session file, shared by every Claude card. The answer comes from the file alone, so
/// cards reading the same home need one read per changed file between them, not one each.
actor ClaudeSessionOwnershipCache {
    static let shared = ClaudeSessionOwnershipCache { try Data(contentsOf: $0, options: .mappedIfSafe) }

    private let read: @Sendable (URL) throws -> Data
    private var known: [String: (size: Int, mtime: Date, identity: ClaudeSessionIdentity)] = [:]

    init(read: @escaping @Sendable (URL) throws -> Data) {
        self.read = read
    }

    /// Answers for `files` by path; `nil` marks one that could not be read and is retried next time.
    /// Runs without suspending, so cards launched together wait for the first one's reads.
    func identities(of files: [JSONLScanning.DiscoveredFile]) -> [String: ClaudeSessionIdentity?] {
        var identities: [String: ClaudeSessionIdentity?] = [:]
        for file in files where identities[file.path] == nil {
            guard !Task.isCancelled else { break }
            identities[file.path] = .some(identity(of: file))
        }
        return identities
    }

    private func identity(of file: JSONLScanning.DiscoveredFile) -> ClaudeSessionIdentity? {
        if let cached = known[file.path], cached.size == file.size, cached.mtime == file.mtime {
            return cached.identity
        }
        do {
            let data = try read(URL(fileURLWithPath: file.path))
            guard let identity = ClaudeSessionIdentity.parse(data), !Task.isCancelled else { return nil }
            known[file.path] = (file.size, file.mtime, identity)
            return identity
        } catch {
            AppLog.warn(LogTag.plugin("claude"), "Failed to read Claude session ownership from \(file.path): \(error)")
            return nil
        }
    }
}

/// What a log file's folder alone says about its owner.
struct SessionFolder {
    var holdsAgents: Bool
    var isInDefaultHome: Bool
    /// Whether this card owns the Cowork session the folder is in; `nil` outside Cowork.
    var ownsCowork: Bool?
}

/// Listing never follows links, so every file in a folder shares the folder's answers.
struct SessionFolders {
    let coworkPrefix: String
    let defaultProjectPrefixes: [String]
    let organizationID: String?
    let accountID: String?
    private var known: [String: SessionFolder] = [:]

    init(coworkPrefix: String, defaultProjectPrefixes: [String], organizationID: String?, accountID: String?) {
        self.coworkPrefix = coworkPrefix
        self.defaultProjectPrefixes = defaultProjectPrefixes
        self.organizationID = organizationID
        self.accountID = accountID
    }

    mutating func folder(of file: JSONLScanning.DiscoveredFile) -> SessionFolder {
        let path = String(file.path[..<(file.path.lastIndex(of: "/") ?? file.path.startIndex)])
        if let folder = known[path] { return folder }
        let canonicalPath = URL(fileURLWithPath: path).resolvingSymlinksInPath().path + "/"
        var folder = SessionFolder(
            holdsAgents: (path + "/").contains("/subagents/"),
            isInDefaultHome: defaultProjectPrefixes.contains { canonicalPath.hasPrefix($0) }
        )
        if canonicalPath.hasPrefix(coworkPrefix) {
            let components = canonicalPath.dropFirst(coworkPrefix.count).split(separator: "/")
            folder.ownsCowork = components.count > 1
                && components[1].lowercased() == organizationID
                && (accountID == nil || components[0].lowercased() == accountID)
        }
        known[path] = folder
        return folder
    }
}

extension ClaudeLogUsageScanner {
    /// Both direct agents and workflow agents belong to the session above `subagents/`.
    /// Resolve that session before reading bridge ownership or looking up Desktop's session index.
    /// Missing parents remain unattributed rather than treating an agent as an independent session.
    static func owningSessionFile(
        for file: JSONLScanning.DiscoveredFile,
        filesByPath: [String: JSONLScanning.DiscoveredFile]
    ) -> JSONLScanning.DiscoveredFile? {
        var directory = URL(fileURLWithPath: file.path).deletingLastPathComponent()
        while directory.path != "/", directory.lastPathComponent != "projects" {
            if directory.lastPathComponent == "subagents" {
                let parentPath = directory.deletingLastPathComponent().appendingPathExtension("jsonl").path
                return filesByPath[parentPath]
            }
            directory.deleteLastPathComponent()
        }
        return file
    }
}
