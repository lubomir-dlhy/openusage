import Darwin
import os
import XCTest
@testable import OpenUsage

/// A login shell slower than the time a launch may wait for it.
@MainActor
final class SlowLoginShellTests: XCTestCase {
    func testSlowShellIsSavedForTheNextLaunchFromOneRun() async throws {
        let store = ShellEnvironmentSnapshotStore(defaults: makeScratchDefaults())
        let runner = HeldShell()
        let shell = LoginShellEnvironment(runner: runner, readerTimeout: 0.05)
        let save = store.startRefreshTask(shellEnvironment: shell)

        let inTime = await Task.detached { shell.ensureCaptured() }.value
        XCTAssertFalse(inTime)
        XCTAssertNil(store.load(), "Nothing may be saved before the shell has answered")

        runner.finish(["PATH": "/usr/bin", "CODEX_HOME": "/work/codex", "SOME_API_KEY": "sk-late"])
        await save.value

        XCTAssertEqual(runner.runs, 1, "The slow shell must be kept, not killed and started again")
        XCTAssertEqual(store.load()?.values, ["CODEX_HOME": "/work/codex"])

        let snapshot = store.load()
        let nextRunner = HeldShell()
        let nextLaunch = ProcessEnvironmentReader(
            processEnvironment: [:], shellEnvironment: LoginShellEnvironment(runner: nextRunner), launchSnapshot: { snapshot }
        )
        let home = await Task.detached { nextLaunch.value(for: "CODEX_HOME") }.value
        XCTAssertEqual(home, "/work/codex")
        XCTAssertEqual(nextRunner.runs, 0, "The next launch must not wait for the shell again")
    }

    /// The launch already read accounts without the folder settings; mixing them in later would show one
    /// account's usage under another.
    func testLateShellAddsAPIKeysButNeverFoldersToTheRunningSession() async {
        let runner = HeldShell()
        let shell = LoginShellEnvironment(runner: runner, readerTimeout: 0.05)
        let reader = ProcessEnvironmentReader(processEnvironment: [:], shellEnvironment: shell, launchSnapshot: { nil })
        let early = await Task.detached { reader.value(for: "SOME_API_KEY") }.value
        XCTAssertNil(early)

        let folders = Dictionary(uniqueKeysWithValues: ShellEnvironmentSnapshot.capturedKeys.map { ($0, "/late") })
        runner.finish(folders.merging(["SOME_API_KEY": "sk-late"]) { $1 })
        _ = await shell.finishedEnvironment()

        XCTAssertEqual(reader.value(for: "SOME_API_KEY"), "sk-late")
        for key in ShellEnvironmentSnapshot.capturedKeys { XCTAssertNil(reader.value(for: key), key) }
        XCTAssertFalse(shell.capturedSuccessfully, "Account discovery must keep treating the settings as unknown")
        XCTAssertNil(ShellEnvironmentSnapshot.current(shellEnvironment: shell))
    }

    func testAllReadersShareOneShellAndOneDeadline() async {
        let runner = HeldShell()
        let shell = LoginShellEnvironment(runner: runner, readerTimeout: 0.05)
        await withTaskGroup(of: String?.self) { group in
            for _ in 0..<20 { group.addTask { shell.value(for: "SOME_API_KEY") } }
            for await value in group { XCTAssertNil(value) }
        }
        XCTAssertEqual(runner.runs, 1)
        XCTAssertEqual(runner.timeouts, [LoginShellEnvironment.captureTimeout])
        runner.finish([:])
    }

    func testShellThatFailsLateKeepsThePreviousSnapshot() async {
        let store = ShellEnvironmentSnapshotStore(defaults: makeScratchDefaults())
        let previous = ShellEnvironmentSnapshot(values: ["CODEX_HOME": "/old"], capturedAt: Date())
        store.save(previous)
        let runner = HeldShell()
        let shell = LoginShellEnvironment(runner: runner, readerTimeout: 0.05)
        let save = store.startRefreshTask(shellEnvironment: shell)
        _ = await Task.detached { shell.ensureCaptured() }.value

        runner.finish(nil)
        await save.value

        XCTAssertEqual(store.load(), previous)
    }

    func testAnswerFromAStoppedShellIsNotSaved() async {
        let store = ShellEnvironmentSnapshotStore(defaults: makeScratchDefaults())
        let runner = HeldShell()
        let shell = LoginShellEnvironment(runner: runner, readerTimeout: 0.05)
        let save = store.startRefreshTask(shellEnvironment: shell)

        shell.stopCapture()
        runner.finish(["PATH": "/usr/bin"])
        await save.value

        XCTAssertNil(store.load(), "A profile cut short would read as having no folder settings")
    }

    func testCommandLineReadStopsAShellItNoLongerWaitsFor() async throws {
        for answersInTime in [false, true] {
            let runner = HeldShell()
            if answersInTime { runner.finish(["PATH": "/usr/bin"]) }
            let stopper = ProcessStopper()
            let reader = UsageReader(
                userDefaults: makeScratchDefaults(),
                shellEnvironment: LoginShellEnvironment(
                    runner: runner, stopper: stopper, readerTimeout: answersInTime ? 30 : 0.05
                ),
                assemble: { _, _ in ProviderAccountAssembly(identityKeysByCard: [:]) },
                makeProviders: { _ in [] }
            )

            _ = try await reader.read()

            XCTAssertEqual(stopper.isStopped, !answersInTime)
            XCTAssertEqual(runner.runs, 1)
            if !answersInTime { runner.finish(nil) }
        }
    }

    func testStoppingKillsAnInteractiveShellAndItsChildren() async throws {
        let stopper = ProcessStopper()
        let pidFile = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: pidFile) }
        let run = Task.detached {
            try LoginShellRunner(stopper: stopper).run(
                executable: "/bin/sh",
                // Interactive shells ignore SIGTERM too.
                arguments: ["-c", "trap '' TERM; sleep 60 & echo $! > '\(pidFile.path)'; wait; sleep 60"],
                environment: [:], timeout: 30
            )
        }
        var child: Int32?
        for _ in 0..<1_000 where child == nil {
            child = (try? String(contentsOf: pidFile, encoding: .utf8))
                .flatMap { Int32($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
            try await Task.sleep(for: .milliseconds(10))
        }

        stopper.stop()

        let result = try await run.value
        XCTAssertFalse(result.succeeded)
        let pid = try XCTUnwrap(child)
        for _ in 0..<200 where kill(pid, 0) == 0 { try await Task.sleep(for: .milliseconds(10)) } // launchd reaps it.
        XCTAssertEqual(kill(pid, 0), -1, "The profile's own child must not be left behind")
    }

    func testStoppingBeforeTheLaunchStillKillsTheShell() throws {
        let stopper = ProcessStopper()
        stopper.stop()
        let result = try LoginShellRunner(stopper: stopper).run(
            executable: "/bin/sleep", arguments: ["60"], environment: [:], timeout: 30
        )
        XCTAssertFalse(result.succeeded)
    }

    private func makeScratchDefaults() -> UserDefaults {
        let suiteName = "OpenUsageTests.SlowLoginShell.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        addTeardownBlock { defaults.removePersistentDomain(forName: suiteName) }
        return defaults
    }
}

/// A shell that answers only when the test says so; `finish(nil)` is a shell that got killed.
private final class HeldShell: ProcessRunning {
    private let calls = OSAllocatedUnfairLock<[TimeInterval]>(initialState: [])
    private let answer = OSAllocatedUnfairLock<[String: String]?>(initialState: nil)
    private let released = DispatchSemaphore(value: 0)
    var timeouts: [TimeInterval] { calls.withLock { $0 } }
    var runs: Int { timeouts.count }

    func finish(_ environment: [String: String]?) {
        answer.withLock { $0 = environment }
        released.signal()
    }

    func run(executable: String, arguments: [String], environment: [String: String], timeout: TimeInterval) throws -> ProcessResult {
        calls.withLock { $0.append(timeout) }
        released.wait()
        guard let environment = answer.withLock({ $0 }) else {
            throw ProcessRunnerError.timedOut(executable: executable, timeout: timeout)
        }
        let tokens = ["__OPENUSAGE_ENV_BEGIN__"] + environment.map { "\($0.key)=\($0.value)" } + ["__OPENUSAGE_ENV_END__"]
        return ProcessResult(exitCode: 0, stdout: tokens.joined(separator: "\0"), stderr: "")
    }
}
