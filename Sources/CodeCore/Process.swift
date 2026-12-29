import Darwin
import Foundation
import LearnCore

/// O que um processo deixou: saídas, código de saída e se foi interrompido.
public struct ProcessResult: Sendable, Hashable {
    /// O código de saída; morto por um sinal, 128 + o número do sinal, como o shell mostra em `$?`.
    public let status: Int32
    public let stdout: String
    public let stderr: String
    /// Passou do prazo e foi encerrado.
    public let timedOut: Bool
    /// Escreveu mais que o limite e foi encerrado: o que passou do limite se perdeu.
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

    /// Encerrado pelo app, pelo prazo ou pelo teto de saída, e não por conta própria.
    public var stopped: Bool { timedOut || truncated }
    /// Quanto o programa escreveu, em KB; num `truncated`, é o teto de saída.
    public var kilobytes: Int { (stdout.utf8.count + stderr.utf8.count + 1023) / 1024 }
    public var succeeded: Bool { status == 0 && !stopped }
}

/// Roda um programa com prazo, com teto de saída e com entrada opcional. O código do aluno pode
/// nunca terminar ou imprimir sem parar: nos dois casos o processo é encerrado e a rodada sempre
/// termina.
///
/// O processo nasce numa sessão própria (`posix_spawn` com `POSIX_SPAWN_SETSID`), e é a sessão
/// inteira que morre no fim: um script que deixa um `sleep 100 &` para trás, ou que entra num laço
/// sem fim dentro de um pipeline, não fica rodando depois que a rodada termina. O grupo só não
/// basta: com `set -m`, o bash põe cada comando em segundo plano num grupo dele.
public enum ProcessRunner {
    /// `LocalizedError` para o `localizedDescription` dizer o motivo, e não o nome deste tipo.
    public enum SpawnError: LocalizedError, CustomStringConvertible {
        case failed(Int32)

        public var description: String {
            switch self {
            case .failed(let code): String(cString: strerror(code))
            }
        }

        public var errorDescription: String? { description }
    }

    /// Sem `environment`, o processo herda o ambiente do app.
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
        // Cancelada antes de começar: nem abre o processo.
        if Task.isCancelled {
            return ProcessResult(status: 128 + SIGKILL, stdout: "", stderr: "", timedOut: false, truncated: false, duration: .zero)
        }
        // Escrever num pipe que o filho já fechou daria SIGPIPE no app inteiro.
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
        // Sessão (e grupo) própria, nenhum descritor do app herdado, sinais no padrão: o app ignora SIGPIPE,
        // mas um `yes | head` precisa que o `yes` morra com ele.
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
        // As pontas do filho só servem a ele.
        for fd in [input[0], output[1], errors[1]] where fd >= 0 { close(fd) }
        guard spawned == 0 else {
            for fd in [input[1], output[0], errors[0]] where fd >= 0 { close(fd) }
            throw SpawnError.failed(spawned)
        }
        let group = pid
        let child = pid

        let buffer = OutputBuffer(limit: outputLimit)
        // Cada saída é lida até o fim numa fila própria, enquanto o processo roda: um pipe cheio
        // (64 KB) travaria quem escreve. O resultado só é montado depois que as leituras chegam ao
        // fim, senão o último pedaço lido pode ainda não estar no buffer.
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
            // Quem ignora o SIGTERM leva o SIGKILL logo depois.
            try? await Task.sleep(for: .milliseconds(300))
            if !finished.isSet { kill(-group, SIGKILL) }
        }
        // Cancelar a tarefa encerra só este processo. O `WNOWAIT` espera o fim sem recolher o filho: até
        // `finished` mudar, o pid ainda é dele, e o SIGKILL não alcança outro que o tenha reaproveitado.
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
        // O que o script deixou rodando em segundo plano morre com ele, e solta os pipes.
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

    /// Os pipes da saída, dos erros e, com `withInput`, da entrada (sem ela, `[-1, -1]`). Se um
    /// falha (o app sem descritores livres), os que já abriram são fechados antes do erro: cada
    /// rodada que falhasse assim deixaria dois ou quatro descritores abertos até o app sair.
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

    /// Mata o que sobrou da sessão, em qualquer grupo. Mais de uma passada, porque um processo pode
    /// ter criado outro enquanto a lista era lida.
    private static func killSession(_ session: pid_t) {
        for _ in 0..<5 {
            var pids = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
            let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
            let left = pids.prefix(Int(max(count, 0))).filter { $0 > 0 && getsid($0) == session }
            if left.isEmpty { return }
            left.forEach { kill($0, SIGKILL) }
        }
    }

    /// O código que o shell mostraria em `$?`: o de saída, ou 128 + o sinal que matou.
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
    /// Roda `action` com a trava na mão: `set` espera ela acabar.
    func ifUnset(_ action: () -> Void) { lock.withLock { if !value { action() } } }
}

/// As duas saídas juntas contra um teto só.
private final class OutputBuffer: @unchecked Sendable {
    enum Stream { case stdout, stderr }

    private let lock = NSLock()
    private let limit: Int
    private var out = Data()
    private var err = Data()
    private var timedOut = false
    private var truncated = false

    init(limit: Int) { self.limit = limit }

    /// Guarda o pedaço; devolve false quando o teto foi atingido.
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
