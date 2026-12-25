import Foundation
import Synchronization
import XCTest
@testable import OpenUsage

final class ClaudeSessionIdentityTests: XCTestCase {
    private var pricing: ModelPricing {
        ModelPricing(supplement: PricingSupplement(),
                     primary: PricingCatalog(entries: [:]), secondary: PricingCatalog(entries: [:]))
    }

    func testLateOwnerAcrossChunkBoundaryAndFinalUnterminatedRecord() {
        let padding = String(repeating: " ", count: 1_048_560)
        let owner = #"{"ownerOrganizationUuid":"ORG-A","ownerAccountUuid":"USER-A"}"#
        let data = Data((padding + owner).utf8)
        XCTAssertEqual(ClaudeSessionIdentity.parse(data), .owned(organizationID: "org-a", accountID: "user-a"))
        XCTAssertEqual(ClaudeSessionIdentity.parse(Data((String(repeating: "{}\n", count: 600) + owner).utf8)),
                       .owned(organizationID: "org-a", accountID: "user-a"))
    }

    func testConflictsAndUnattributedAreDistinct() {
        let first = #"{"ownerOrganizationUuid":"org-a","ownerAccountUuid":"user-a"}"#
        for second in [
            #"{"ownerOrganizationUuid":"org-b","ownerAccountUuid":"user-a"}"#,
            #"{"ownerOrganizationUuid":"org-a","ownerAccountUuid":"user-b"}"#
        ] {
            XCTAssertEqual(ClaudeSessionIdentity.parse(Data((first + "\n" + second).utf8)), .conflicted)
        }
        XCTAssertEqual(ClaudeSessionIdentity.parse(Data("{}\n".utf8)), .unattributed)
    }

    func testCancellationInsideHugeRecord() {
        var checks = 0
        let result = ClaudeSessionIdentity.parse(Data(repeating: 32, count: 5 * 1_048_576)) {
            checks += 1
            return checks == 3
        }
        XCTAssertNil(result)
        XCTAssertEqual(checks, 3)
    }

    func testParentReadOnceAndConflictsCachedUntilFileChanges() async throws {
        let first = #"{"ownerOrganizationUuid":"org-a"}"#
        let conflict = first + "\n" + #"{"ownerOrganizationUuid":"org-b"}"#
        var files = ["workspace/session.jsonl": conflict]
        for index in 0..<200 {
            files["workspace/session/subagents/agent-\(index).jsonl"] = "{}"
        }
        let home = try ClaudeLogFixture.makeUserHome(claudeFiles: files)
        defer { try? FileManager.default.removeItem(at: home) }
        let reads = Mutex(0)
        let scanner = ClaudeLogUsageScanner(
            environment: FakeEnvironment([:]), homeDirectory: { home },
            incrementalScanner: IncrementalJSONLScanner<ClaudeLogUsageScanner.Entry>(),
            organizationUUID: "org-a", allowsUnattributedSessions: true,
            readOwnershipData: { url in
                reads.withLock { $0 += 1 }
                return try Data(contentsOf: url)
            }
        )
        for _ in 0..<2 {
            let result = await scanner.scan(pricing: pricing)
            XCTAssertNil(result, "Conflicts must be excluded even when unattributed sessions are allowed")
        }
        XCTAssertEqual(reads.withLock { $0 }, 1)
        try first.write(to: home.appendingPathComponent(".claude/projects/workspace/session.jsonl"),
                        atomically: true, encoding: .utf8)
        let recovered = await scanner.scan(pricing: pricing)
        XCTAssertNotNil(recovered)
        XCTAssertEqual(reads.withLock { $0 }, 2)
    }

    func testRecentSubagentKeepsOwnershipFromOldParent() async throws {
        let now = Date()
        let home = try ClaudeLogFixture.makeUserHome(claudeFiles: [
            "workspace/session.jsonl": #"{"ownerOrganizationUuid":"org-a"}"#,
            "workspace/session/subagents/a.jsonl": ClaudeLogFixture.usageLine(
                timestamp: OpenUsageISO8601.string(from: now), input: 10, output: 5, costUSD: 0.25
            )
        ])
        defer { try? FileManager.default.removeItem(at: home) }
        try FileManager.default.setAttributes(
            [.modificationDate: now.addingTimeInterval(-60 * 86_400)],
            ofItemAtPath: home.appendingPathComponent(".claude/projects/workspace/session.jsonl").path
        )
        let scanner = ClaudeLogUsageScanner(
            environment: FakeEnvironment([:]), homeDirectory: { home },
            incrementalScanner: IncrementalJSONLScanner<ClaudeLogUsageScanner.Entry>(),
            organizationUUID: "org-a"
        )
        let result = await scanner.scan(now: now, pricing: pricing)
        XCTAssertEqual(result?.series.daily.first?.totalTokens, 15)
    }

    func testReadFailureIsRetriedOnlyOnNextPass() async throws {
        let home = try ClaudeLogFixture.makeUserHome(claudeFiles: [
            "workspace/session.jsonl": "{}",
            "workspace/session/subagents/a.jsonl": "{}",
            "workspace/session/subagents/b.jsonl": "{}"
        ])
        defer { try? FileManager.default.removeItem(at: home) }
        let reads = Mutex(0)
        let scanner = ClaudeLogUsageScanner(
            environment: FakeEnvironment([:]), homeDirectory: { home },
            incrementalScanner: IncrementalJSONLScanner<ClaudeLogUsageScanner.Entry>(),
            organizationUUID: "org-a", allowsUnattributedSessions: true,
            readOwnershipData: { _ in
                let count = reads.withLock { $0 += 1; return $0 }
                if count == 1 { throw CocoaError(.fileReadUnknown) }
                return Data("{}".utf8)
            }
        )
        let failed = await scanner.scan(pricing: pricing)
        XCTAssertNil(failed)
        XCTAssertEqual(reads.withLock { $0 }, 1)
        let recovered = await scanner.scan(pricing: pricing)
        XCTAssertNotNil(recovered)
        XCTAssertEqual(reads.withLock { $0 }, 2)
    }

    func testOwnerSplitAtEveryOffsetAcrossSearchRangesIsFound() {
        let owner = #"{"ownerOrganizationUuid":"org-b"}"#
        for offset in 0...owner.utf8.count {
            let padding = 1_048_576 - offset
            let ownRecord = String(repeating: " ", count: padding - 1) + "\n" + owner
            XCTAssertEqual(ClaudeSessionIdentity.parse(Data(ownRecord.utf8)),
                           .owned(organizationID: "org-b", accountID: nil), "offset \(offset)")
            let earlier = #"{"ownerOrganizationUuid":"org-a"}"# + "\n"
            let contradicted = earlier + String(repeating: " ", count: padding - earlier.utf8.count) + owner + "\n{}"
            XCTAssertEqual(ClaudeSessionIdentity.parse(Data(contradicted.utf8)), .conflicted, "offset \(offset)")
        }
    }

    func testParseMatchesDecodingEveryRecord() {
        let records = [
            #"{"ownerOrganizationUuid":"org-a","ownerAccountUuid":"user-a"}"#, #"{ "ownerOrganizationUuid" : "ORG-A" }"#,
            #"{"ownerOrganizationUuid":"org-a","ownerAccountUuid":"user-b"}"#, #"{"ownerOrganizationUuid":"org-b"}"#,
            #"{"ownerOrganizationUuid":""}"#, #"{"ownerOrganizationUuid":null}"#, #"{"ownerOrganizationUuid":"org-b""#,
            #"{"message":{"ownerOrganizationUuid":"org-b"}}"#, #"{"text":"\"ownerOrganizationUuid\":\"org-b\""}"#,
            #"["ownerOrganizationUuid"]"#, "{}", "", "\r"
        ]
        func reference(_ text: String) -> ClaudeSessionIdentity {
            var organizations: Set<String> = [], accounts: Set<String> = []
            for line in text.split(separator: "\n") {
                guard let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                      let organization = object["ownerOrganizationUuid"] as? String, !organization.isEmpty
                else { continue }
                organizations.insert(organization.lowercased())
                if let account = object["ownerAccountUuid"] as? String { accounts.insert(account.lowercased()) }
            }
            if organizations.count > 1 || accounts.count > 1 { return .conflicted }
            return organizations.first.map { .owned(organizationID: $0, accountID: accounts.first) } ?? .unattributed
        }
        for first in records {
            for second in records {
                for third in records {
                    for ending in ["", "\n"] {
                        let text = [first, second, third].joined(separator: "\n") + ending
                        XCTAssertEqual(ClaudeSessionIdentity.parse(Data(text.utf8)), reference(text), text)
                    }
                }
            }
        }
    }

    func testOnlySessionsInTheWindowAndTheirParentsAreRead() async throws {
        let now = Date()
        func usage(_ input: Int) -> String {
            ClaudeLogFixture.usageLine(
                timestamp: OpenUsageISO8601.string(from: now), input: input, costUSD: 0, messageID: "msg-\(input)"
            )
        }
        func owner(_ organization: String) -> String {
            #"{"ownerOrganizationUuid":"\#(organization)","ownerAccountUuid":"user-a"}"# + "\n"
        }
        let desktopSession = UUID().uuidString.lowercased()
        let oldPaths = ["parent", "conflicted-parent", "foreign-parent"].map { "w/\($0).jsonl" }
            + (0..<20).map { "w/old-\($0).jsonl" }
        var files = [
            "w/parent.jsonl": owner("org-a"),
            "w/parent/subagents/a.jsonl": usage(1),
            "w/parent/subagents/workflows/run/b.jsonl": usage(2),
            "w/conflicted-parent.jsonl": owner("org-a") + owner("org-b"),
            "w/conflicted-parent/subagents/a.jsonl": usage(4),
            "w/foreign-parent.jsonl": owner("org-b"),
            "w/foreign-parent/subagents/a.jsonl": usage(8),
            "w/missing-parent/subagents/a.jsonl": usage(16),
            "w/recent.jsonl": usage(32) + "\n" + owner("org-a"),
            "w/contradicted-late.jsonl": owner("org-a") + usage(64) + "\n" + owner("org-b"),
            "w/plain.jsonl": usage(128),
            "w/\(desktopSession).jsonl": usage(256)
        ]
        for index in 0..<20 { files["w/old-\(index).jsonl"] = owner(index % 2 == 0 ? "org-a" : "org-idle") }
        let home = try ClaudeLogFixture.makeUserHome(
            claudeFiles: files, coworkSessions: ["user-a/org-a/local_1": ["w/cowork.jsonl": usage(512)]]
        )
        defer { try? FileManager.default.removeItem(at: home) }
        for path in oldPaths {
            try FileManager.default.setAttributes(
                [.modificationDate: now.addingTimeInterval(-60 * 86_400)],
                ofItemAtPath: home.appendingPathComponent(".claude/projects/\(path)").path
            )
        }
        let index = home.appendingPathComponent("Library/Application Support/Claude/claude-code-sessions/user-a/org-a")
        try FileManager.default.createDirectory(at: index, withIntermediateDirectories: true)
        try #"{"cliSessionId":"\#(desktopSession)"}"#
            .write(to: index.appendingPathComponent("local_1.json"), atomically: true, encoding: .utf8)

        func scan(_ organization: String, login: String?) async -> (tokens: Int?, reads: Int) {
            let reads = Mutex(0)
            let scanner = ClaudeLogUsageScanner(
                environment: FakeEnvironment([:]), homeDirectory: { home },
                incrementalScanner: IncrementalJSONLScanner<ClaudeLogUsageScanner.Entry>(),
                accountUUID: "user-a", organizationUUID: organization,
                currentDefaultLoginIdentity: { login },
                readOwnershipData: { url in
                    reads.withLock { $0 += 1 }
                    return try Data(contentsOf: url)
                }
            )
            let result = await scanner.scan(now: now, pricing: pricing)
            return (result.map { $0.series.daily.reduce(0) { $0 + $1.totalTokens } }, reads.withLock { $0 })
        }

        // 4 recent top-level sessions plus the 3 old parents of recent subagents; none of the 20 other old files.
        let active = await scan("org-a", login: nil)
        XCTAssertEqual(active.tokens, 1 + 2 + 32 + 256 + 512)
        XCTAssertEqual(active.reads, 7)
        let signedIn = await scan("org-a", login: "user-a|org-a")
        XCTAssertEqual(signedIn.tokens, 1 + 2 + 32 + 128 + 256 + 512)
        XCTAssertEqual(signedIn.reads, 7)
        let other = await scan("org-b", login: nil)
        XCTAssertEqual(other.tokens, 8)
        XCTAssertEqual(other.reads, 7)
        let idle = await scan("org-idle", login: nil)
        XCTAssertEqual(idle.tokens, 0, "Old history alone is an empty series, not missing logs")
        let none = await scan("org-none", login: nil)
        XCTAssertNil(none.tokens, "An account without any history has no logs")
        XCTAssertEqual(none.reads, 27, "Ruling out all history takes every session once")
    }
}
