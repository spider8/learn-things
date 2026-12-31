import Darwin
import Foundation
import LearnCore

/// What a process left: outputs, exit status, and whether it was interrupted.
public struct ProcessResult: Sendable, Hashable {
    /// The exit status; if killed by a signal, 128 + the signal number, as the shell shows in `$?`.
    public let status: Int32
    public let stdout: String
    public let stderr: String
    /// It went past the time limit and was terminated.
    public let timedOut: Bool
    /// It wrote more than the limit and was terminated: what went past the limit is lost.
    public let truncated: Bool
    public let duration: Duration

    public init(status: Int32, stdout: String, stderr: String, timedOut: Bool, truncated: Bool, duration: Duration) {
        self.status = status
        self.stdout = stdout
        self.stderr = stderr
        self.timedOut = timedOut
        self.truncated = truncated
        self.duration = duration
    }

    /// Terminated by the app, for the time limit or the output cap, and not on its own.
    public var stopped: Bool { timedOut || truncated }
    /// How much the program wrote, in KB; in a `truncated` one, it is the output cap.
    public var kilobytes: Int { (stdout.utf8.count + stderr.utf8.count + 1023) / 1024 }
    public var succeeded: Bool { status == 0 && !stopped }
}

/// Runs a program with a time limit, an output cap, and optional input. The learner's code may
/// never finish or may print without stopping: in both cases the process is terminated and the run
/// always ends.
///
/// The process is born in a session of its own (`posix_spawn` with `POSIX_SPAWN_SETSID`), and the
/// whole session dies at the end: a script that leaves a `sleep 100 &` behind, or that enters an
/// endless loop inside a pipeline, doesn't keep running after the run ends. The group alone isn't
/// enough: with `set -m`, bash puts each background command in a group of its own.
public enum ProcessRunner {
    /// `LocalizedError` so that `localizedDescription` gives the reason, not the name of this type.
    public enum SpawnError: LocalizedError, CustomStringConvertible {
        case failed(Int32)

        public var description: String {
            switch self {
            case .failed(let code): String(cString: strerror(code))
            }
        }

        public var errorDescription: String? { description }
    }

    /// Without `environment`, the process inherits the app's environment.
    public static func run(
        _ executable: URL,
        arguments: [String] = [],
        in directory: URL? = nil,
        environment: [String: String]? = nil,
        stdin: String? = nil,
        timeout: Duration = .seconds(10),
        outputLimit: Int = 256 * 1024
    ) async throws -> ProcessResult {
        try await run(executable.path, arguments: arguments, in: directory,
                      environment: environment ?? ProcessInfo.processInfo.environment,
                      stdin: stdin, timeout: timeout, outputLimit: outputLimit)
    }

    public static func run(
        _ executable: String,
        arguments: [String] = [],
        in directory: URL? = nil,
        environment: [String: String],
        stdin: String? = nil,
        timeout: Duration = .seconds(10),
        outputLimit: Int = 256 * 1024
    ) async throws -> ProcessResult {
        // Cancelled before starting: doesn't even launch the process.
        if Task.isCancelled {
            return ProcessResult(status: 128 + SIGKILL, stdout: "", stderr: "", timedOut: false, truncated: false, duration: .zero)
        }
        // Writing to a pipe the child already closed would send SIGPIPE to the whole app.
        signal(SIGPIPE, SIG_IGN)

        let (input, output, errors) = try openPipes(withInput: stdin != nil)

        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        if stdin != nil {
            posix_spawn_file_actions_adddup2(&actions, input[0], 0)
        } else {
            posix_spawn_file_actions_addopen(&actions, 0, "/dev/null", O_RDONLY, 0)
        }
        posix_spawn_file_actions_adddup2(&actions, output[1], 1)
        posix_spawn_file_actions_adddup2(&actions, errors[1], 2)
        if let directory {
            posix_spawn_file_actions_addchdir(&actions, directory.path)
        }

        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        // Its own session (and group), no app descriptor inherited, signals at their defaults: the
        // app ignores SIGPIPE, but a `yes | head` needs `yes` to die from it.
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETSID | POSIX_SPAWN_CLOEXEC_DEFAULT
                                                    | POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_SETSIGMASK))
        var defaults = sigset_t()
        sigfillset(&defaults)
        posix_spawnattr_setsigdefault(&attributes, &defaults)
        var mask = sigset_t()
        sigemptyset(&mask)
        posix_spawnattr_setsigmask(&attributes, &mask)

        let argv = ([executable] + arguments).map { strdup($0) } + [nil]
        let envp = environment.map { strdup("\($0.key)=\($0.value)") } + [nil]
        defer {
            argv.forEach { free($0) }
            envp.forEach { free($0) }
        }

        let clock = ContinuousClock()
        let start = clock.now
        var pid: pid_t = 0
        let spawned = posix_spawn(&pid, executable, &actions, &attributes, argv, envp)
        // The child's ends only serve the child.
        for fd in [input[0], output[1], errors[1]] where fd >= 0 { close(fd) }
        guard spawned == 0 else {
            for fd in [input[1], output[0], errors[0]] where fd >= 0 { close(fd) }
            throw SpawnError.failed(spawned)
        }
        let group = pid
        let child = pid

        let buffer = OutputBuffer(limit: outputLimit)
        // Each output is read to the end on its own queue while the process runs: a full pipe (64
        // KB) would block the writer. The result is only built after the reads reach the end,
        // otherwise the last chunk read may not be in the buffer yet.
        let readers = DispatchGroup()
        for (fd, stream) in [(output[0], OutputBuffer.Stream.stdout), (errors[0], .stderr)] {
            DispatchQueue.global().async(group: readers) {
                var chunk = [UInt8](repeating: 0, count: 16 * 1024)
                while true {
                    let n = read(fd, &chunk, chunk.count)
                    if n < 0, errno == EINTR { continue }
                    if n <= 0 { break }
                    guard buffer.append(Data(chunk[0..<n]), to: stream) else {
                        kill(-group, SIGKILL)
                        break
                    }
                }
                close(fd)
            }
        }
        if let stdin {
            let fd = input[1]
            DispatchQueue.global().async {
                let bytes = Array(stdin.utf8)
                var offset = 0
                while offset < bytes.count {
                    let n = bytes[offset...].withUnsafeBufferPointer { write(fd, $0.baseAddress, $0.count) }
                    if n < 0, errno == EINTR { continue }
                    if n <= 0 { break }
                    offset += n
                }
                close(fd)
            }
        }

        let finished = Flag()
        let watchdog = Task.detached {
            try? await Task.sleep(for: timeout)
            guard !finished.isSet else { return }
            buffer.markTimedOut()
            kill(-group, SIGTERM)
            // Whoever ignores SIGTERM gets SIGKILL right after.
            try? await Task.sleep(for: .milliseconds(300))
            if !finished.isSet { kill(-group, SIGKILL) }
        }
        // Cancelling the task terminates only this process. `WNOWAIT` waits for the end without
        // reaping the child: until `finished` changes, the pid is still the child's, and SIGKILL
        // doesn't reach another process that reused it.
        let status: Int32 = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                DispatchQueue.global().async {
                    var info = siginfo_t()
                    while waitid(P_PID, id_t(child), &info, WEXITED | WNOWAIT) < 0, errno == EINTR {}
                    finished.set()
                    var raw: Int32 = 0
                    while waitpid(child, &raw, 0) < 0, errno == EINTR {}
                    continuation.resume(returning: raw)
                }
            }
        } onCancel: {
            finished.ifUnset { kill(-group, SIGKILL) }
        }
        watchdog.cancel()
        let duration = clock.now - start
        // What the script left running in the background dies with it, and releases the pipes.
        kill(-group, SIGKILL)
        killSession(child)
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                _ = readers.wait(timeout: .now() + 2)
                continuation.resume()
            }
        }
        let (stdout, stderr, timedOut, truncated) = buffer.snapshot()
        return ProcessResult(status: exitCode(status), stdout: stdout, stderr: stderr, timedOut: timedOut,
                             truncated: truncated, duration: duration)
    }

    /// The pipes for output, errors, and, with `withInput`, input (without it, `[-1, -1]`). If one
    /// fails (the app out of free descriptors), the ones already opened are closed before the
    /// error: each run that failed this way would leave two or four descriptors open until the app
    /// quit.
    static func openPipes(
        withInput: Bool,
        pipe makePipe: (inout [Int32]) -> Int32 = { Darwin.pipe(&$0) },
        close closeDescriptor: (Int32) -> Int32 = { Darwin.close($0) }
    ) throws -> (input: [Int32], output: [Int32], errors: [Int32]) {
        var pairs = [[Int32]](repeating: [-1, -1], count: withInput ? 3 : 2)
        for i in pairs.indices {
            guard makePipe(&pairs[i]) != 0 else { continue }
            let code = errno
            for fd in pairs.joined() where fd >= 0 { _ = closeDescriptor(fd) }
            throw SpawnError.failed(code)
        }
        return (withInput ? pairs[2] : [-1, -1], pairs[0], pairs[1])
    }

    /// Kills what is left of the session, in any group. More than one pass, because a process may
    /// have created another while the list was being read.
    private static func killSession(_ session: pid_t) {
        for _ in 0..<5 {
            var pids = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
            let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
            let left = pids.prefix(Int(max(count, 0))).filter { $0 > 0 && getsid($0) == session }
            if left.isEmpty { return }
            left.forEach { kill($0, SIGKILL) }
        }
    }

    /// The status the shell would show in `$?`: the exit one, or 128 + the signal that killed.
    static func exitCode(_ raw: Int32) -> Int32 {
        let signal = raw & 0x7F
        return signal == 0 ? (raw >> 8) & 0xFF : 128 + signal
    }
}

private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    var isSet: Bool { lock.withLock { value } }
    func set() { lock.withLock { value = true } }
    /// Runs `action` while holding the lock: `set` waits for it to finish.
    func ifUnset(_ action: () -> Void) { lock.withLock { if !value { action() } } }
}

/// Both outputs together against a single cap.
private final class OutputBuffer: @unchecked Sendable {
    enum Stream { case stdout, stderr }

    private let lock = NSLock()
    private let limit: Int
    private var out = Data()
    private var err = Data()
    private var timedOut = false
    private var truncated = false

    init(limit: Int) { self.limit = limit }

    /// Stores the chunk; returns false when the cap has been reached.
    func append(_ data: Data, to stream: Stream) -> Bool {
        lock.withLock {
            let room = limit - out.count - err.count
            guard room > 0 else {
                truncated = true
                return false
            }
            let piece = data.prefix(room)
            if piece.count < data.count { truncated = true }
            switch stream {
            case .stdout: out.append(piece)
            case .stderr: err.append(piece)
            }
            return !truncated
        }
    }

    func markTimedOut() { lock.withLock { timedOut = true } }

    func snapshot() -> (String, String, Bool, Bool) {
        lock.withLock {
            (String(decoding: out, as: UTF8.self), String(decoding: err, as: UTF8.self), timedOut, truncated)
        }
    }
}
