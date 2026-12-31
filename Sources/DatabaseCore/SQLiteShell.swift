import Darwin
import Foundation
import LearnCore
import SQLite3

/// `/usr/bin/sqlite3` open on a file, as another process: it receives one command at a time on its
/// input and returns what it printed. After each command goes a `.print` with a mark, and reading
/// stops at it: the next command is only sent when the previous one has finished, and nothing
/// depends on the clock. The time limit exists only so that a sqlite3 that hangs doesn't hang the
/// app with it.
final class SQLiteShell: @unchecked Sendable {
    let pid: pid_t
    private let input: Int32
    private let output: Int32
    private var buffer = Data()
    private var count = 0
    private var closed = false
    /// The process exited or was terminated: only another run brings a sqlite3 back.
    private(set) var ended = false

    enum Failure: Error, Equatable {
        case missingTool
        case spawn(Int32)
        /// The command has an unclosed quote or comment. sqlite3 doesn't even receive it: it would
        /// wait for the rest, and the mark's `.print` would end up in the text.
        case unfinished
        case tooLong
        case ended

        func text(_ lang: AppLanguage) -> String {
            switch self {
            case .missingTool: lang.t("/usr/bin/sqlite3 is missing", "falta o /usr/bin/sqlite3")
            case .spawn(let code): lang.t("sqlite3 did not start: \(String(cString: strerror(code)))", "o sqlite3 não abriu: \(String(cString: strerror(code)))")
            case .unfinished: lang.t("The command was not sent: a quote or a comment in it is not closed.",
                                     "O comando não foi enviado: falta fechar uma aspa ou um comentário nele.")
            case .tooLong: lang.t("sqlite3 did not answer in time and was closed. Press Start over to open another one.",
                                  "O sqlite3 não respondeu a tempo e foi encerrado. Aperte Recomeçar para abrir outro.")
            case .ended: lang.t("sqlite3 has exited. Press Start over to open another one.",
                                "O sqlite3 saiu. Aperte Recomeçar para abrir outro.")
            }
        }
    }

    /// The process is created with `posix_spawn`, not with `Process`: the final `waitpid` belongs
    /// to this code, and the child inherits no other descriptor of the app (not even those of the
    /// database, which carry the locks).
    init(database: URL) throws {
        let tool = SQLiteCheck.tool.path
        guard FileManager.default.isExecutableFile(atPath: tool) else { throw Failure.missingTool }
        var toChild: [Int32] = [0, 0], fromChild: [Int32] = [0, 0]
        guard pipe(&toChild) == 0 else { throw Failure.spawn(errno) }
        guard pipe(&fromChild) == 0 else {
            Darwin.close(toChild[0]); Darwin.close(toChild[1])
            throw Failure.spawn(errno)
        }
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_adddup2(&actions, toChild[0], 0)
        posix_spawn_file_actions_adddup2(&actions, fromChild[1], 1)
        posix_spawn_file_actions_adddup2(&actions, fromChild[1], 2)
        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_CLOEXEC_DEFAULT))
        let arguments = [tool, "-batch", database.path]
        var argv: [UnsafeMutablePointer<CChar>?] = arguments.map { strdup($0) } + [nil]
        defer { argv.forEach { free($0) } }
        var child: pid_t = 0
        let code = posix_spawn(&child, tool, &actions, &attributes, &argv, environ)
        Darwin.close(toChild[0])
        Darwin.close(fromChild[1])
        guard code == 0 else {
            Darwin.close(toChild[1]); Darwin.close(fromChild[0])
            throw Failure.spawn(code)
        }
        pid = child
        input = toChild[1]
        output = fromChild[0]
        // A sqlite3 that has already exited doesn't bring the app down with SIGPIPE: the write returns EPIPE.
        _ = fcntl(input, F_SETNOSIGPIPE, 1)
        // No waiting for a lock: a lock another process holds becomes "database is locked" right
        // away, as the lab wants to show.
        do {
            _ = try run(".timeout 0")
        } catch {
            close()
            throw error
        }
    }

    deinit { close() }

    /// The lines the command printed, standard error included, in the order they came out.
    func run(_ command: String, deadline: TimeInterval = 15) throws -> [String] {
        guard !ended else { throw Failure.ended }
        let text = try Self.whole(command)
        count += 1
        let mark = "@@learn-things-\(count)@@"
        guard write(text + "\n.print \(mark)\n") else { throw stop(.ended) }
        let end = Date().addingTimeInterval(deadline)
        while true {
            if let range = buffer.range(of: Data((mark + "\n").utf8)) {
                let before = buffer[buffer.startIndex..<range.lowerBound]
                buffer.removeSubrange(buffer.startIndex..<range.upperBound)
                return String(decoding: before, as: UTF8.self)
                    .split(separator: "\n", omittingEmptySubsequences: false)
                    .dropLast()
                    .map { Self.tidy(String($0)) }
            }
            let left = end.timeIntervalSinceNow
            guard left > 0 else { throw stop(.tooLong) }
            var poller = pollfd(fd: output, events: Int16(POLLIN), revents: 0)
            guard poll(&poller, 1, Int32(min(left, 1) * 1000)) >= 0 else { throw stop(.ended) }
            guard poller.revents != 0 else { continue }
            var chunk = [UInt8](repeating: 0, count: 65536)
            let got = Darwin.read(output, &chunk, chunk.count)
            guard got > 0 else { throw stop(.ended) }
            buffer.append(contentsOf: chunk[0..<got])
        }
    }

    /// The command with the missing `;`: without it sqlite3 would wait for the rest, and the
    /// `.print` would become part of the command. After a line comment the `;` only counts on the
    /// next line.
    static func whole(_ command: String) throws -> String {
        let text = command.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix(".") { return text }
        guard let closed = [text, text + ";", text + "\n;"].first(where: { sqlite3_complete($0) != 0 }) else { throw Failure.unfinished }
        return closed
    }

    /// Terminates a sqlite3 that is still running: with no answer, it would go on holding its locks
    /// and `close` would wait for it forever.
    private func stop(_ failure: Failure) -> Failure {
        ended = true
        kill(pid, SIGKILL)
        return failure
    }

    /// "Runtime error near line 7: database is locked (5)" becomes "Runtime error: database is
    /// locked (5)": the line number counts the marks the lab sent, and tells the learner nothing.
    static func tidy(_ line: String) -> String {
        line.replacing(/\ near line \d+:/, with: ":")
    }

    private func write(_ text: String) -> Bool {
        var bytes = Array(text.utf8)[...]
        while !bytes.isEmpty {
            let sent = bytes.withUnsafeBytes { Darwin.write(input, $0.baseAddress, $0.count) }
            if sent < 0 && errno == EINTR { continue }
            guard sent > 0 else { return false }
            bytes = bytes.dropFirst(sent)
        }
        return true
    }

    /// Sends `.quit`, closes the input (sqlite3 exits at its end anyway), and waits for the process
    /// to finish.
    func close() {
        guard !closed else { return }
        closed = true
        _ = write(".quit\n")
        Darwin.close(input)
        var status: Int32 = 0
        while waitpid(pid, &status, 0) < 0 && errno == EINTR {}
        Darwin.close(output)
    }
}
