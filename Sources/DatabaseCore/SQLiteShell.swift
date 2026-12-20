import Darwin
import Foundation

/// O `/usr/bin/sqlite3` aberto num arquivo, como outro processo: recebe um comando por vez pela
/// entrada e devolve o que ele imprimiu. Depois de cada comando vai um `.print` com uma marca, e
/// a leitura para nela: o comando seguinte só sai quando o anterior terminou, e nada depende do
/// relógio. O prazo existe só para um sqlite3 que trave não travar o app junto.
final class SQLiteShell: @unchecked Sendable {
    let pid: pid_t
    private let input: Int32
    private let output: Int32
    private var buffer = Data()
    private var count = 0
    private var closed = false

    enum Failure: Error, CustomStringConvertible {
        case missingTool
        case spawn(Int32)
        case stopped(String)

        var description: String {
            switch self {
            case .missingTool: "/usr/bin/sqlite3 is missing"
            case .spawn(let code): "sqlite3 did not start: \(String(cString: strerror(code)))"
            case .stopped(let detail): "sqlite3 stopped answering: \(detail)"
            }
        }
    }

    /// O processo nasce com `posix_spawn`, e não com `Process`: o `waitpid` do fim é deste código, e
    /// o filho não herda nenhum outro descritor do app (nem os do banco, que carregam as travas).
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
        // Um sqlite3 que já saiu não derruba o app com SIGPIPE: a escrita devolve EPIPE.
        _ = fcntl(input, F_SETNOSIGPIPE, 1)
        // Sem espera por trava: uma trava que outro processo segura vira "database is locked" na
        // hora, como o laboratório quer mostrar.
        do {
            _ = try run(".timeout 0")
        } catch {
            close()
            throw error
        }
    }

    deinit { close() }

    /// As linhas que o comando imprimiu, a saída de erro junto, na ordem em que saíram.
    func run(_ command: String, deadline: TimeInterval = 15) throws -> [String] {
        count += 1
        let mark = "@@learn-things-\(count)@@"
        var text = command.trimmingCharacters(in: .whitespacesAndNewlines)
        // Um comando SQL sem ; no fim deixaria o sqlite3 esperando o resto, e o .print entraria nele.
        if !text.hasPrefix("."), !text.hasSuffix(";") { text += ";" }
        guard write(text + "\n.print \(mark)\n") else { throw Failure.stopped(String(cString: strerror(errno))) }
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
            guard left > 0 else { throw Failure.stopped("no answer to \(text)") }
            var poller = pollfd(fd: output, events: Int16(POLLIN), revents: 0)
            guard poll(&poller, 1, Int32(min(left, 1) * 1000)) >= 0 else { throw Failure.stopped("poll") }
            guard poller.revents != 0 else { continue }
            var chunk = [UInt8](repeating: 0, count: 65536)
            let got = Darwin.read(output, &chunk, chunk.count)
            guard got > 0 else { throw Failure.stopped("the process ended") }
            buffer.append(contentsOf: chunk[0..<got])
        }
    }

    /// "Runtime error near line 7: database is locked (5)" fica "Runtime error: database is locked
    /// (5)": a linha conta as marcas que o laboratório mandou, e não diz nada ao aluno.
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

    /// Manda `.quit`, fecha a entrada (o sqlite3 sai no fim dela de qualquer jeito) e espera o
    /// processo terminar.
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
