import Darwin
import Foundation

/// Runs the user's login shell in a session of its own, without a terminal, the way a Finder launch does.
/// Foundation's `Process` would leave it in the background of the user's terminal, where job control
/// stops an interactive shell the moment it reaches for that terminal.
struct LoginShellRunner: ProcessRunning {
    var stopper = ProcessStopper()

    /// `stderr` is always empty; nobody reads a profile's complaints.
    func run(
        executable: String,
        arguments: [String],
        environment: [String: String],
        timeout: TimeInterval
    ) throws -> ProcessResult {
        AppLog.debug(.subprocess, "launch \((executable as NSString).lastPathComponent) (\(arguments.count) args)")
        var pipeEnds: [Int32] = [-1, -1]
        try check(pipe(&pipeEnds) == 0 ? 0 : errno)
        let output = pipeEnds[0]
        defer { close(output) }
        for end in pipeEnds { _ = fcntl(end, F_SETFD, FD_CLOEXEC) }
        _ = fcntl(output, F_SETFL, O_NONBLOCK)

        let pid: pid_t
        do {
            defer { close(pipeEnds[1]) }
            pid = try spawn([executable] + arguments, environment: environment, output: pipeEnds[1])
        }
        stopper.launched(pid)
        let (data, exited) = collect(output, until: pid, timeout: timeout)
        if !exited { SystemProcessRunner.killTree(pid) }
        stopper.exited()

        // Only now can the system give the PID to another process.
        var status: Int32 = 0
        while waitpid(pid, &status, 0) == -1, errno == EINTR {}
        guard exited else { throw ProcessRunnerError.timedOut(executable: executable, timeout: timeout) }
        let signal = status & 0x7f
        let exitCode = signal == 0 ? (status >> 8) & 0xff : signal
        AppLog.debug(.subprocess, "exit \(exitCode)")
        return ProcessResult(exitCode: exitCode, stdout: String(data: data, encoding: .utf8) ?? "", stderr: "")
    }

    private func spawn(_ command: [String], environment: [String: String], output: Int32) throws -> pid_t {
        var files: posix_spawn_file_actions_t?
        try check(posix_spawn_file_actions_init(&files))
        defer { posix_spawn_file_actions_destroy(&files) }
        try check(posix_spawn_file_actions_addopen(&files, STDIN_FILENO, "/dev/null", O_RDONLY, 0))
        try check(posix_spawn_file_actions_adddup2(&files, output, STDOUT_FILENO))
        try check(posix_spawn_file_actions_addopen(&files, STDERR_FILENO, "/dev/null", O_WRONLY, 0))

        var attributes: posix_spawnattr_t?
        try check(posix_spawnattr_init(&attributes))
        defer { posix_spawnattr_destroy(&attributes) }
        // Dispatch threads block most signals, and a child would inherit that.
        var blocked = sigset_t(), defaults = sigset_t()
        sigemptyset(&blocked)
        sigfillset(&defaults)
        try check(posix_spawnattr_setsigmask(&attributes, &blocked))
        try check(posix_spawnattr_setsigdefault(&attributes, &defaults))
        try check(posix_spawnattr_setflags(&attributes, Int16(
            POSIX_SPAWN_SETSID | POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF
        )))

        let variables = ProcessInfo.processInfo.environment.merging(environment) { $1 }.map { "\($0.key)=\($0.value)" }
        var argv = command.map { strdup($0) } + [nil]
        var envp = variables.map { strdup($0) } + [nil]
        defer { (argv + envp).forEach { free($0) } }
        var pid: pid_t = 0
        try check(posix_spawn(&pid, command[0], &files, &attributes, &argv, &envp))
        return pid
    }

    /// Reads until the shell exits, not until its output closes: a program the profile leaves running can
    /// hold that open for as long as it lives.
    private func collect(_ output: Int32, until pid: pid_t, timeout: TimeInterval) -> (Data, exited: Bool) {
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 65_536) // The most a pipe holds, so one read empties it.
        func readAvailable() -> Int {
            let count = read(output, &buffer, buffer.count)
            if count > 0 { data.append(contentsOf: buffer[..<count]) }
            return count
        }

        let queue = kqueue()
        guard queue >= 0 else { return (data, false) }
        defer { close(queue) }
        func watch(_ id: Int32, _ filter: Int32, _ flags: Int32, _ detail: UInt32 = 0) -> Bool {
            var change = kevent(
                ident: UInt(id), filter: Int16(filter), flags: UInt16(flags), fflags: detail, data: 0, udata: nil
            )
            return kevent(queue, &change, 1, nil, 0, nil) == 0
        }
        // Watching fails for a shell that is already gone.
        guard watch(pid, EVFILT_PROC, EV_ADD, UInt32(NOTE_EXIT)) else {
            let isGone = errno == ESRCH
            _ = readAvailable()
            return (data, isGone)
        }
        _ = watch(output, EVFILT_READ, EV_ADD)

        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        while true {
            let left = deadline - ProcessInfo.processInfo.systemUptime
            guard left > 0 else { return (data, false) }
            var wait = timespec(tv_sec: Int(left), tv_nsec: Int(left.truncatingRemainder(dividingBy: 1) * 1e9))
            var event = kevent()
            guard kevent(queue, nil, 0, &event, 1, &wait) == 1 else { continue }
            if event.filter == Int16(EVFILT_PROC) {
                _ = readAvailable()
                return (data, true)
            }
            if readAvailable() == 0 { _ = watch(output, EVFILT_READ, EV_DELETE) }
        }
    }

    private func check(_ code: Int32) throws {
        guard code == 0 else { throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO) }
    }
}

/// Lets another thread kill the shell a `LoginShellRunner` is waiting on.
final class ProcessStopper: @unchecked Sendable {
    private let lock = NSLock()
    private var runningPID: pid_t?
    private var stopped = false

    var isStopped: Bool { lock.withLock { stopped } }

    /// Kills while holding the lock: `exited()` waits for it, so the PID can't be reused meanwhile.
    func stop() {
        lock.withLock {
            stopped = true
            if let runningPID { SystemProcessRunner.killTree(runningPID) }
        }
    }

    fileprivate func launched(_ pid: pid_t) {
        lock.withLock {
            runningPID = pid
            if stopped { SystemProcessRunner.killTree(pid) }
        }
    }

    fileprivate func exited() {
        lock.withLock { runningPID = nil }
    }
}
