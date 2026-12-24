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

    init(_ pq: LibPQ, socketDirectory: String, port: Int, database: String, user: String = "postgres", applicationName: String = "Learn Things") throws {
        self.pq = pq
        notices = NoticeBox(pq: pq)
        let keys = ["host", "port", "dbname", "user", "application_name", "options", "client_encoding"]
        let values = [socketDirectory, String(port), database, user, applicationName, "-c TimeZone=America/Sao_Paulo", "UTF8"]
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

    /// Versão bloqueante, para quem já está na fila da conexão (dentro de `perform`).
    @discardableResult
    public func execNow(_ sql: String) throws -> (result: PGResult, notices: [String]) {
        notices.items.removeAll()
        guard let res = pq.exec(conn, sql) else {
            throw PGError(code: "08006", message: String(cString: pq.errorMessage(conn)).trimmingCharacters(in: .whitespacesAndNewlines))
        }
        defer { pq.clear(res) }
        let seen = notices.items
        switch pq.resultStatus(res) {
        case LibPQ.tuplesOK, LibPQ.commandOK, LibPQ.emptyQuery, LibPQ.singleTuple:
            return (read(res), seen)
        case LibPQ.copyIn, LibPQ.copyOut, LibPQ.copyBoth:
            // COPY FROM STDIN / TO STDOUT precisa de um cliente como o psql; aqui encerramos a cópia.
            let lang = AppLanguage.current
            _ = pq.putCopyEnd(conn, lang.t("COPY via STDIN/STDOUT is not supported in this app", "COPY por STDIN/STDOUT não é suportado neste app"))
            while let r = pq.getResult(conn) { pq.clear(r) }
            throw PGError(
                code: "0A000",
                message: lang.t(
                    "COPY … FROM STDIN and TO STDOUT only work in a client like psql. Use COPY with a file or INSERT.",
                    "COPY … FROM STDIN e TO STDOUT só funcionam num cliente como o psql. Use COPY com um arquivo ou INSERT."
                )
            )
        default:
            throw error(res)
        }
    }

    /// Pede ao servidor para interromper o comando em andamento (vira o erro 57014).
    public func cancel() {
        guard let cancelHandle else { return }
        var buffer = [CChar](repeating: 0, count: 256)
        _ = pq.cancel(cancelHandle, &buffer, Int32(buffer.count))
    }

    public var isAlive: Bool { pq.status(conn) == LibPQ.connectionOK }

    private func read(_ res: OpaquePointer) -> PGResult {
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
                else { row.append(String(cString: pq.getvalue(res, Int32(r), Int32(f)))) }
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
