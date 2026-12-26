import Security
import XCTest
import os
@testable import OpenUsage

final class SecurityToolItemAccessorTests: XCTestCase {
    func testReadWaitsForThePopupInsteadOfClosingIt() {
        let runner = RecordingProcessRunner(ProcessResult(exitCode: 0, stdout: "token\n", stderr: ""))
        let accessor = SecurityToolItemAccessor(processRunner: runner, itemExists: { _ in true })

        let result = accessor.readGenericPasswordData(service: "Claude Code-credentials", account: "me")

        XCTAssertEqual(result.status, errSecSuccess)
        XCTAssertEqual(result.data, Data("token\n".utf8))
        XCTAssertEqual(runner.calls.first?.arguments, ["find-generic-password", "-a", "me", "-s", "Claude Code-credentials", "-w"])
        XCTAssertGreaterThanOrEqual(
            runner.calls.first?.timeout ?? 0, 5 * 60,
            "ending security early closes the popup before Always Allow is saved"
        )
    }

    func testSaveUpdatesTheLoginInPlace() {
        let runner = RecordingProcessRunner(ProcessResult(exitCode: 0, stdout: "", stderr: ""))
        let accessor = SecurityToolItemAccessor(processRunner: runner, itemExists: { _ in true })

        let status = accessor.updateGenericPasswordData(service: "cursor-access-token", account: "cursor-user", data: Data("new".utf8))

        XCTAssertEqual(status, errSecSuccess)
        XCTAssertEqual(runner.calls.first?.arguments, ["add-generic-password", "-U", "-a", "cursor-user", "-s", "cursor-access-token", "-w", "new"])
    }

    func testSavingANewLoginWithoutAnAccountStillPassesOne() {
        let runner = RecordingProcessRunner(ProcessResult(exitCode: 0, stdout: "", stderr: ""))
        let accessor = SecurityToolItemAccessor(processRunner: runner, itemExists: { _ in true })

        _ = accessor.addGenericPasswordData(service: "cursor-access-token", account: nil, data: Data("new".utf8))
        _ = accessor.readGenericPasswordData(service: "cursor-access-token", account: nil)

        XCTAssertEqual(
            runner.calls.map(\.arguments),
            [
                ["add-generic-password", "-U", "-a", "", "-s", "cursor-access-token", "-w", "new"],
                ["find-generic-password", "-s", "cursor-access-token", "-w"],
            ],
            "security refuses to save without -a, while a read without one finds the login under any account"
        )
    }

    func testExitCodesMapToKeychainStatuses() {
        let cases: [(exitCode: Int32, status: OSStatus)] = [
            (44, errSecItemNotFound),
            (51, errSecAuthFailed),
            (128, errSecUserCanceled),
            (36, errSecInteractionNotAllowed),
            (1, errSecInternalComponent),
        ]
        for (exitCode, status) in cases {
            let runner = RecordingProcessRunner(ProcessResult(exitCode: exitCode, stdout: "", stderr: ""))

            let result = SecurityToolItemAccessor(processRunner: runner, itemExists: { _ in true }).readGenericPasswordData(service: "gemini", account: nil)

            XCTAssertEqual(result.status, status, "exit \(exitCode)")
            XCTAssertNil(result.data)
        }
    }

    func testReadingAMissingLoginStartsNoProcess() throws {
        let runner = RecordingProcessRunner(ProcessResult(exitCode: 44, stdout: "", stderr: ""))
        let tool = SecurityToolItemAccessor(processRunner: runner, itemExists: { _ in false })
        let keychain = SecurityKeychainAccessor(itemAccessor: tool)

        XCTAssertNil(try keychain.readGenericPassword(service: "Claude Code-credentials"))
        XCTAssertNil(try keychain.readGenericPasswordForCurrentUser(service: "Claude Code-credentials"))
        XCTAssertEqual(runner.calls.count, 0)
    }

    func testReadStillAsksSecurityWhenTheKeychainCannotSay() throws {
        let runner = RecordingProcessRunner(ProcessResult(exitCode: 0, stdout: "token", stderr: ""))
        let tool = SecurityToolItemAccessor(processRunner: runner, itemExists: { _ in nil })

        XCTAssertEqual(try SecurityKeychainAccessor(itemAccessor: tool).readGenericPassword(service: "Claude Code-credentials"), "token")
        XCTAssertEqual(runner.calls.count, 1)
    }

    /// A login saved between two reads must be seen by the second one, so the answer is never remembered.
    func testALoginSavedAfterAMissIsReadOnTheNextLookup() throws {
        let runner = RecordingProcessRunner(ProcessResult(exitCode: 0, stdout: "token", stderr: ""))
        let present = OSAllocatedUnfairLock(initialState: false)
        let tool = SecurityToolItemAccessor(processRunner: runner, itemExists: { _ in present.withLock { $0 } })
        let keychain = SecurityKeychainAccessor(itemAccessor: tool)

        XCTAssertNil(try keychain.readGenericPassword(service: "Claude Code-credentials"))
        present.withLock { $0 = true }
        XCTAssertEqual(try keychain.readGenericPassword(service: "Claude Code-credentials"), "token")
    }

    /// Three credential loads per refresh, two lookups each, for every card whose login is a file.
    @MainActor
    func testRefreshingAccountsWithFileLoginsStartsNoProcess() async {
        let runner = RecordingProcessRunner(ProcessResult(exitCode: 44, stdout: "", stderr: ""))
        let keychain = SecurityKeychainAccessor(
            itemAccessor: SecurityToolItemAccessor(processRunner: runner, itemExists: { _ in false })
        )
        for account in 0..<3 {
            let path = "/homes/\(account)"
            let files = FakeFiles([
                "\(path)/.credentials.json":
                    #"{"claudeAiOauth":{"accessToken":"token-\#(account)","expiresAt":4102444800000,"scopes":["user:profile"]}}"#
            ])
            let http = RoutingHTTPClient { request in
                HTTPResponse(statusCode: 200, headers: [:], body: Data(
                    (request.url.path.hasSuffix("/profile")
                        ? #"{"account":{"uuid":"user"},"organization":{"uuid":"org"}}"#
                        : #"{"five_hour":{"utilization":37}}"#).utf8))
            }
            let provider = ClaudeProvider(
                authStore: ClaudeAuthStore(
                    environment: FakeEnvironment(), files: files, keychain: keychain,
                    scope: .configDir(path: path, keychainLiteral: path)
                ),
                usageClient: ClaudeUsageClient(httpClient: http),
                logUsageScanner: ClaudeLogFixture.scanner(home: nil),
                allowsUnattributedPiUsage: false,
                pricing: { TestPricing.bundled }
            )
            let snapshot = await provider.refresh()
            XCTAssertNotNil(snapshot.line(label: "Session"))
            XCTAssertTrue(http.requests.allSatisfy { $0.headers["Authorization"] == "Bearer token-\(account)" })
        }
        XCTAssertEqual(runner.calls.count, 0)
    }

    private final class RecordingProcessRunner: ProcessRunning, @unchecked Sendable {
        let result: ProcessResult
        var calls: [(arguments: [String], timeout: TimeInterval)] = []

        init(_ result: ProcessResult) {
            self.result = result
        }

        func run(
            executable: String,
            arguments: [String],
            environment: [String: String],
            timeout: TimeInterval
        ) throws -> ProcessResult {
            XCTAssertEqual(executable, "/usr/bin/security")
            calls.append((arguments, timeout))
            return result
        }
    }
}
