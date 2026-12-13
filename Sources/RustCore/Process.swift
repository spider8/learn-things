import Foundation
import LearnCore

/// O que um processo deixou: saídas, código de saída e se foi interrompido.
public struct ProcessResult: Sendable {
    public let status: Int32
    public let stdout: String
    public let stderr: String
    /// Passou do prazo e foi encerrado.
    public let timedOut: Bool
    /// Escreveu mais que o limite e foi encerrado: o que passou do limite se perdeu.
    public let truncated: Bool
    public let duration: Duration

    public var succeeded: Bool { status == 0 && !timedOut }
}

/// Roda um programa com prazo e com teto de saída. O código do aluno pode nunca terminar ou
/// imprimir sem parar: nos dois casos o processo é encerrado e a rodada sempre termina.
public enum ProcessRunner {
    public static func run(
        _ executable: URL,
        arguments: [String] = [],
        in directory: URL? = nil,
        environment: [String: String]? = nil,
        stdin: String? = nil,
        timeout: Duration = .seconds(10),
        outputLimit: Int = 256 * 1024
    ) async throws -> ProcessResult {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.currentDirectoryURL = directory
        if let environment { process.environment = environment }
        let inputPipe: Pipe?
        let inputData: Data?
        if let stdin, !stdin.isEmpty {
            let pipe = Pipe()
            process.standardInput = pipe
            inputPipe = pipe
            inputData = Data(stdin.utf8)
        } else {
            process.standardInput = FileHandle.nullDevice
            inputPipe = nil
            inputData = nil
        }
        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err

        let buffer = OutputBuffer(limit: outputLimit)
        // Cada saída é lida até o fim numa fila própria, enquanto o processo roda: um pipe cheio
        // (64 KB) travaria quem escreve. O resultado só é montado depois que as duas leituras
        // chegam ao fim do arquivo, senão o último pedaço lido pode ainda não estar no buffer.
        let readers = DispatchGroup()
        for (pipe, stream) in [(out, OutputBuffer.Stream.stdout), (err, .stderr)] {
            DispatchQueue.global().async(group: readers) {
                let handle = pipe.fileHandleForReading
                while case let data = handle.availableData, !data.isEmpty {
                    if !buffer.append(data, to: stream) { process.terminate() }
                }
            }
        }

        let clock = ContinuousClock()
        let start = clock.now
        let finished = Flag()
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            process.terminationHandler = { _ in continuation.resume() }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                try? inputPipe?.fileHandleForWriting.close()
                continuation.resume(throwing: error)
                return
            }
            if let inputPipe, let inputData {
                DispatchQueue.global().async {
                    let handle = inputPipe.fileHandleForWriting
                    // Evita SIGPIPE se o processo terminar antes de ler toda a entrada padrão.
                    _ = fcntl(handle.fileDescriptor, F_SETNOSIGPIPE, 1)
                    _ = try? handle.write(contentsOf: inputData)
                    try? handle.close()
                }
            }
            Task.detached {
                try? await Task.sleep(for: timeout)
                guard !finished.isSet, process.isRunning else { return }
                buffer.markTimedOut()
                process.terminate()
                // Quem ignora o SIGTERM leva o SIGKILL meio segundo depois.
                try? await Task.sleep(for: .milliseconds(500))
                if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            }
        }
        finished.set()
        // Um neto que herdou o pipe pode mantê-lo aberto depois do fim do processo: aí a espera
        // tem limite, e vale o que já foi lido.
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                _ = readers.wait(timeout: .now() + 2)
                continuation.resume()
            }
        }
        let (stdout, stderr, timedOut, truncated) = buffer.snapshot()
        return ProcessResult(
            status: process.terminationStatus,
            stdout: stdout,
            stderr: stderr,
            timedOut: timedOut,
            truncated: truncated,
            duration: clock.now - start
        )
    }
}

private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    var isSet: Bool { lock.withLock { value } }
    func set() { lock.withLock { value = true } }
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
    @discardableResult
    func append(_ data: Data, to stream: Stream) -> Bool {
        lock.withLock {
            let room = limit - out.count - err.count
            guard room > 0 else {
                if !data.isEmpty { truncated = true }
                return data.isEmpty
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
