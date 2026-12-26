import Darwin
import XCTest
@testable import OpenUsage

final class LoginShellRunnerTests: XCTestCase {
    /// Job control only stops the shell when there is a real terminal, so this runs again inside one that
    /// `script` creates. ZDOTDIR replaces the developer's own profile.
    func testShellAnswersWhenStartedFromATerminal() throws {
        let fixtureKey = "OPENUSAGE_TERMINAL_FIXTURE"
        if let result = ProcessInfo.processInfo.environment[fixtureKey] {
            let terminal = open("/dev/tty", O_RDWR | O_NOCTTY)
            defer { close(terminal) }
            XCTAssertGreaterThanOrEqual(terminal, 0, "The fixture needs a controlling terminal")
            let answer = try readKeyOffMain(LoginShellEnvironment())
            try Data((answer ?? "no answer").utf8).write(to: URL(fileURLWithPath: result))
            return
        }

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try "read -t 1 typed\nexport SOME_API_KEY=sk-profile\n"
            .write(to: directory.appendingPathComponent(".zshrc"), atomically: true, encoding: .utf8)
        let result = directory.appendingPathComponent("result")

        var environment = ProcessInfo.processInfo.environment
        environment[fixtureKey] = result.path
        environment["SHELL"] = "/bin/zsh"
        environment["ZDOTDIR"] = directory.path
        environment.removeValue(forKey: "XCTestConfigurationFilePath")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/script")
        process.arguments = [
            "-q", "/dev/null", "/usr/bin/xcrun", "xctest", "-XCTest",
            "OpenUsageTests.LoginShellRunnerTests/testShellAnswersWhenStartedFromATerminal",
            Bundle(for: LoginShellRunnerTests.self).bundleURL.path,
        ]
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let exited = expectation(description: "fixture finished")
        process.terminationHandler = { _ in exited.fulfill() }
        try process.run()
        wait(for: [exited], timeout: 60)

        XCTAssertEqual(try? String(contentsOf: result, encoding: .utf8), "sk-profile")
    }

    func testShellLeadsItsOwnSessionWithNoInputAndNoExtraDescriptors() throws {
        let extra = fcntl(STDERR_FILENO, F_DUPFD, 200)
        defer { close(extra) }
        let result = try run("""
            read line || echo no input
            kill -0 -$$ && echo leads its group
            (: < /dev/tty) || echo no terminal
            (: >&\(extra)) || echo no extra descriptor
            exit 7
            """, executable: "/bin/bash")

        XCTAssertEqual(result.exitCode, 7)
        XCTAssertEqual(result.stdout, "no input\nleads its group\nno terminal\nno extra descriptor\n")
    }

    func testLargeOutputArrivesWhole() throws {
        let result = try run("/usr/bin/yes e | /usr/bin/head -c 200000 >&2; /usr/bin/yes o | /usr/bin/head -c 300000")
        XCTAssertEqual(result.stdout, String(repeating: "o\n", count: 150_000))
    }

    func testProgramLeftRunningByTheProfileDoesNotDelayTheAnswer() throws {
        let started = ProcessInfo.processInfo.systemUptime
        let result = try run("/bin/sleep 20 & echo $!")
        XCTAssertLessThan(ProcessInfo.processInfo.systemUptime - started, 10)
        let pid = try XCTUnwrap(Int32(result.stdout.trimmingCharacters(in: .whitespacesAndNewlines)))
        XCTAssertEqual(kill(pid, SIGKILL), 0, "A background program such as an ssh agent must survive")
    }

    func testTimeoutKillsTheWholeGroup() throws {
        let pidFile = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: pidFile) }
        // The subshell exits, so `sleep` is no longer in the shell's process tree.
        let script = "trap '' TERM; (/bin/sleep 60 & echo $! > '\(pidFile.path)'); /bin/sleep 60; /bin/sleep 60"
        XCTAssertThrowsError(try run(script, timeout: 1)) {
            XCTAssertEqual($0 as? ProcessRunnerError, .timedOut(executable: "/bin/sh", timeout: 1))
        }
        let text = try String(contentsOf: pidFile, encoding: .utf8)
        let pid = try XCTUnwrap(Int32(text.trimmingCharacters(in: .whitespacesAndNewlines)))
        for _ in 0..<200 where kill(pid, 0) == 0 { usleep(10_000) } // launchd reaps it.
        XCTAssertEqual(kill(pid, 0), -1)
    }

    func testRepeatedRunsLeaveNoDescriptorsOrChildren() throws {
        _ = try run("true")
        let before = openDescriptors()
        for _ in 0..<100 { XCTAssertEqual(try run("echo x").stdout, "x\n") }
        XCTAssertThrowsError(try run("exit 0", executable: "/no/such/shell"))
        XCTAssertLessThanOrEqual(openDescriptors(), before + 5)
    }

    private func run(_ script: String, executable: String = "/bin/sh", timeout: TimeInterval = 30) throws -> ProcessResult {
        try LoginShellRunner().run(executable: executable, arguments: ["-c", script], environment: [:], timeout: timeout)
    }

    private func readKeyOffMain(_ shell: LoginShellEnvironment) throws -> String? {
        let done = expectation(description: "read")
        let answer = AnswerBox()
        DispatchQueue.global().async {
            answer.value = shell.value(for: "SOME_API_KEY")
            done.fulfill()
        }
        wait(for: [done], timeout: 30)
        return answer.value
    }

    private func openDescriptors() -> Int {
        (0..<getdtablesize()).count { fcntl($0, F_GETFD) != -1 }
    }
}

private final class AnswerBox: @unchecked Sendable {
    var value: String?
}
