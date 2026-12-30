import Foundation
import LearnCore

public struct PGField: Codable, Hashable, Sendable {
    public let name: String
    /// OID do tipo, como o `dataTypeID` das gravações do guia.
    public let type: UInt32

    public init(name: String, type: UInt32) {
        self.name = name
        self.type = type
    }

    enum CodingKeys: String, CodingKey { case name, type = "dataTypeID" }
}

/// O resultado de um comando: colunas e linhas em texto, como o psql mostra.
public struct PGResult: Hashable, Sendable {
    public var fields: [PGField]
    public var rows: [[String?]]
    /// A etiqueta do comando ("SELECT 3", "UPDATE 1", "BEGIN").
    public var command: String
    /// Linhas afetadas, quando o comando informa.
    public var affected: Int?

    public init(fields: [PGField] = [], rows: [[String?]] = [], command: String = "", affected: Int? = nil) {
        self.fields = fields
        self.rows = rows
        self.command = command
        self.affected = affected
    }

    public var hasRows: Bool { !fields.isEmpty }
}

/// Um erro do PostgreSQL, com SQLSTATE e a posição no comando (contando de 1, em caracteres).
public struct PGError: Error, Hashable, Sendable, CustomStringConvertible {
    public var code: String?
    public var message: String
    public var detail: String?
    public var hint: String?
    public var position: Int?

    public init(code: String? = nil, message: String, detail: String? = nil, hint: String? = nil, position: Int? = nil) {
        self.code = code
        self.message = message
        self.detail = detail
        self.hint = hint
        self.position = position
    }

    public var description: String { code.map { "\($0): \(message)" } ?? message }

    public static let canceledCode = "57014"

    /// O servidor interrompeu o comando pelo prazo. O mesmo código vale para o botão Parar, e só a
    /// mensagem os separa ("timeout" aparece nela também em português).
    public var timedOut: Bool { code == Self.canceledCode && message.contains("timeout") }

    /// O aluno apertou Parar: não é um erro do código dele.
    public var interrupted: Bool { code == Self.canceledCode && !timedOut }
}

/// Sem isto, `localizedDescription` diz só "SQLCore.PGError erro 1".
extension PGError: LocalizedError {
    public var errorDescription: String? { description }
}

/// Avisos (NOTICE, WARNING) que o servidor manda durante um comando.
final class NoticeBox: @unchecked Sendable {
    let pq: LibPQ
    var items: [String] = []

    init(pq: LibPQ) { self.pq = pq }

    /// O aviso com os rótulos sempre em inglês, como no psql. O texto pronto da libpq misturava os
    /// idiomas: "WARNING" vem do servidor, e "DICA" a biblioteca traduz pelo sistema.
    func add(_ result: OpaquePointer) {
        func field(_ letter: Character) -> String? {
            pq.resultErrorField(result, Int32(letter.asciiValue!)).map { String(cString: $0) }
        }
        var lines = ["\(field("V") ?? "NOTICE"):  \(field("M") ?? "")"]
        if let detail = field("D") { lines.append("DETAIL:  \(detail)") }
        if let hint = field("H") { lines.append("HINT:  \(hint)") }
        // Um laço com RAISE NOTICE manda milhões; ninguém lê além dos primeiros.
        guard items.count < 1000 else { return }
        items.append(lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

/// Uma conexão libpq. Cada conexão tem a sua fila: os comandos rodam fora da thread principal,
/// um de cada vez, e `cancel()` pode ser chamado de qualquer lugar enquanto um comando espera.
public final class PGConnection: @unchecked Sendable {
    private let pq: LibPQ
    private let conn: OpaquePointer
    private let queue: DispatchQueue
    private let notices: NoticeBox
    private let cancelHandle: OpaquePointer?
    public let backendPID: Int32

    init(_ pq: LibPQ, socketDirectory: String, port: Int, database: String, user: String = "postgres", applicationName: String = "Learn Things", options: [(String, String)] = []) throws {
        self.pq = pq
        notices = NoticeBox(pq: pq)
        let keys = ["host", "port", "dbname", "user", "application_name", "options", "client_encoding"]
        // Um espaço separa as opções, e a barra o escapa.
        let settings = [("TimeZone", "America/Sao_Paulo")] + options
        let line = settings.map { name, value in "-c \(name)=" + value.replacing("\\", with: "\\\\").replacing(" ", with: "\\ ") }.joined(separator: " ")
        let values = [socketDirectory, String(port), database, user, applicationName, line, "UTF8"]
        let c: OpaquePointer? = withCStrings(keys) { k in withCStrings(values) { v in pq.connectdbParams(k, v, 0) } }
        guard let c else {
            throw PGError(message: AppLanguage.current.t("Out of memory opening connection.", "Sem memória para abrir a conexão."))
        }
        guard pq.status(c) == LibPQ.connectionOK else {
            let message = String(cString: pq.errorMessage(c)).trimmingCharacters(in: .whitespacesAndNewlines)
            pq.finish(c)
            throw PGError(code: "08001", message: message)
        }
        conn = c
        backendPID = pq.backendPID(c)
        queue = DispatchQueue(label: "pg.\(database).\(backendPID)")
        cancelHandle = pq.getCancel(c)
        let box = Unmanaged.passUnretained(notices).toOpaque()
        _ = pq.setNoticeReceiver(c, { ctx, result in
            guard let ctx, let result else { return }
            Unmanaged<NoticeBox>.fromOpaque(ctx).takeUnretainedValue().add(result)
        }, box)
    }

    /// Um BEGIN sem o COMMIT ou o ROLLBACK dele, inclusive quando um erro já condenou a transação.
    public var isInTransaction: Bool { [LibPQ.inTransaction, LibPQ.inFailedTransaction].contains(pq.transactionStatus(conn)) }
    public var isInFailedTransaction: Bool { pq.transactionStatus(conn) == LibPQ.inFailedTransaction }

    deinit {
        if let cancelHandle { pq.freeCancel(cancelHandle) }
        pq.finish(conn)
    }

    /// Roda um comando (ou vários separados por `;`, devolvendo o último resultado).
    @discardableResult
    public func exec(_ sql: String) async throws -> PGResult {
        try await execWithNotices(sql).result
    }

    public func execWithNotices(_ sql: String) async throws -> (result: PGResult, notices: [String]) {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                continuation.resume(with: Result { try self.execNow(sql) })
            }
        }
    }

    /// Roda `body` na fila da conexão, sem nada intercalado: é como um script inteiro (BEGIN …
    /// ROLLBACK) fica isolado de outro que alguém peça na mesma conexão.
    public func perform<T: Sendable>(_ body: @escaping @Sendable (PGConnection) throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                continuation.resume(with: Result { try body(self) })
            }
        }
    }

    /// Versão bloqueante, para quem já está na fila da conexão (dentro de `perform`). Com vários comandos
    /// no texto, vale o último resultado, e o primeiro erro.
    ///
    /// As linhas chegam em blocos, e não num `PQexec`, para um resultado sem fim parar em `maxRows` em vez
    /// de encher a memória. O laço só termina quando a libpq diz que não há mais nada: a conexão sai daqui
    /// sempre pronta para o próximo comando.
    @discardableResult
    public func execNow(_ sql: String) throws -> (result: PGResult, notices: [String]) {
        notices.items.removeAll()
        let watchdog = startWatchdog()
        defer { watchdog?.cancel() }
        guard pq.sendQuery(conn, sql) == 1 else { throw Self.dropped }
        _ = pq.setChunkedRowsMode(conn, 1000)
        var last = PGResult(), partial: PGResult?
        var failure: PGError?
        var bytes = 0
        while let res = pq.getResult(conn) {
            defer { pq.clear(res) }
            switch pq.resultStatus(res) {
            case LibPQ.tuplesChunk, LibPQ.singleTuple, LibPQ.tuplesOK, LibPQ.commandOK, LibPQ.emptyQuery:
                // Depois de um erro ou do corte, o que ainda chega é descartado.
                guard failure == nil else { continue }
                let piece = read(res, &bytes)
                let status = pq.resultStatus(res)
                if partial == nil { partial = piece } else {
                    partial!.rows += piece.rows
                    // A libpq põe o "SELECT 6" no último bloco de linhas, e o fim, sem linhas, vem sem etiqueta.
                    if !piece.command.isEmpty {
                        partial!.command = piece.command
                        partial!.affected = piece.affected
                    }
                }
                if partial!.rows.count > Self.maxRows || bytes > Self.maxBytes {
                    failure = Self.tooLarge
                    partial = nil
                    cancel()
                } else if status != LibPQ.tuplesChunk, status != LibPQ.singleTuple {
                    last = partial!
                    partial = nil
                }
            case LibPQ.copyOut:
                // O `COPY 3` que vem depois completa este resultado, como nos blocos de linhas.
                do { partial = try copyOut(binary: pq.binaryTuples(res) == 1) } catch let e as PGError { failure = failure ?? e }
            case LibPQ.copyIn, LibPQ.copyBoth:
                let lang = AppLanguage.current
                _ = pq.putCopyEnd(conn, lang.t("COPY via STDIN is not supported in this app", "COPY por STDIN não é suportado neste app"))
                failure = failure ?? PGError(code: "0A000", message: lang.t(
                    "COPY … FROM STDIN only works in a client like psql, which sends the lines. Use COPY with a file or INSERT.",
                    "COPY … FROM STDIN só funciona num cliente como o psql, que envia as linhas. Use COPY com um arquivo ou INSERT."
                ))
            default:
                failure = failure ?? error(res)
            }
            // Sem conexão, a libpq pode repetir o mesmo estado: nada mais vai chegar.
            if !isAlive { break }
        }
        guard isAlive else { throw Self.dropped }
        if let failure { throw failure }
        return (last, notices.items)
    }

    /// As linhas de um `COPY … TO STDOUT`, como o psql as imprime: uma coluna só, uma linha por registro.
    /// Lê até o fim mesmo quando recusa, porque a conexão só aceita outro comando depois disso.
    private func copyOut(binary: Bool) throws -> PGResult {
        var out = PGResult(fields: [PGField(name: "stdout", type: 25)])
        var bytes = 0, cut = false
        var line: UnsafeMutablePointer<CChar>?
        while case let n = pq.getCopyData(conn, &line, 0), n > 0 {
            defer { pq.freemem(line.map(UnsafeMutableRawPointer.init)) }
            guard !binary, !cut, let line else { continue }
            bytes += Int(n)
            if out.rows.count >= Self.maxRows || bytes > Self.maxBytes {
                cut = true
                out.rows = []
                cancel()
                continue
            }
            var text = String(decoding: UnsafeRawBufferPointer(start: line, count: Int(n)), as: UTF8.self)
            if text.hasSuffix("\n") { text.removeLast() }
            out.rows.append([text])
        }
        if cut { throw Self.tooLarge }
        if binary {
            throw PGError(code: "0A000", message: AppLanguage.current.t(
                "COPY … TO STDOUT in binary format has nothing readable to show here. Use the text or csv format.",
                "COPY … TO STDOUT em formato binário não tem o que mostrar aqui. Use o formato text ou csv."
            ))
        }
        return out
    }

    /// O maior resultado que o app lê. A tela mostra algumas centenas de linhas, e a correção compara poucas mais.
    static let maxRows = 2_000_000
    static let maxBytes = 256 << 20

    private static var tooLarge: PGError {
        PGError(code: "54000", message: AppLanguage.current.t(
            "The result is too large, and the app stopped reading it. Add a LIMIT, or count the rows with count(*).",
            "O resultado é grande demais, e o app parou de lê-lo. Ponha um LIMIT, ou conte as linhas com count(*)."
        ))
    }

    /// O texto da libpq para isto sai no idioma do sistema e, sem locale no processo, com os acentos
    /// soltos ("conex~ao"). Quem pede a conexão ao `DatabaseService` ganha outra na execução seguinte.
    private static var dropped: PGError {
        PGError(code: "08006", message: AppLanguage.current.t("The database connection dropped. The app opens another one on the next run: run it again.",
                                                             "A conexão com o banco caiu. O app abre outra na próxima execução: rode de novo."))
    }

    /// Depois deste tempo num comando só, a conexão o interrompe. É para quem não tem o botão Interromper:
    /// o `statement_timeout` da correção não basta, porque a resposta do aluno pode desligá-lo.
    public var longestStatement: DispatchTimeInterval?

    private func startWatchdog() -> DispatchSourceTimer? {
        guard let longestStatement else { return nil }
        let timer = DispatchSource.makeTimerSource(queue: .global())
        timer.schedule(deadline: .now() + longestStatement, repeating: 5)
        timer.setEventHandler { [weak self] in self?.cancel() }
        timer.resume()
        return timer
    }

    /// Pede ao servidor para interromper o comando em andamento (vira o erro 57014).
    public func cancel() {
        guard let cancelHandle else { return }
        var buffer = [CChar](repeating: 0, count: 256)
        _ = pq.cancel(cancelHandle, &buffer, Int32(buffer.count))
    }

    public var isAlive: Bool { pq.status(conn) == LibPQ.connectionOK }

    private func read(_ res: OpaquePointer, _ bytes: inout Int) -> PGResult {
        let nf = Int(pq.nfields(res)), nr = Int(pq.ntuples(res))
        var fields: [PGField] = []
        fields.reserveCapacity(nf)
        for f in 0..<nf {
            fields.append(PGField(name: String(cString: pq.fname(res, Int32(f))), type: pq.ftype(res, Int32(f))))
        }
        var rows: [[String?]] = []
        rows.reserveCapacity(nr)
        for r in 0..<nr {
            var row: [String?] = []
            row.reserveCapacity(nf)
            for f in 0..<nf {
                if pq.getisnull(res, Int32(r), Int32(f)) == 1 { row.append(nil) }
                else {
                    let value = String(cString: pq.getvalue(res, Int32(r), Int32(f)))
                    bytes += value.utf8.count
                    row.append(value)
                }
            }
            rows.append(row)
        }
        let command = String(cString: pq.cmdStatus(res))
        let tuples = String(cString: pq.cmdTuples(res))
        return PGResult(fields: fields, rows: rows, command: command, affected: Int(tuples))
    }

    private func error(_ res: OpaquePointer) -> PGError {
        func field(_ code: Character) -> String? {
            guard let p = pq.resultErrorField(res, Int32(code.asciiValue!)) else { return nil }
            return String(cString: p)
        }
        let message = field("M") ?? String(cString: pq.resultErrorMessage(res)).trimmingCharacters(in: .whitespacesAndNewlines)
        return PGError(code: field("C"), message: message, detail: field("D"), hint: field("H"), position: field("P").flatMap { Int($0) })
    }
}

private func withCStrings<R>(_ strings: [String], _ body: (UnsafePointer<UnsafePointer<CChar>?>) -> R) -> R {
    var cStrings = strings.map { strdup($0) }
    defer { cStrings.forEach { free($0) } }
    cStrings.append(nil)
    return cStrings.map { UnsafePointer($0) }.withUnsafeBufferPointer { body($0.baseAddress!) }
}
