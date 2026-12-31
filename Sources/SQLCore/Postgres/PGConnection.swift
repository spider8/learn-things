import Foundation
import LearnCore

public struct PGField: Codable, Hashable, Sendable {
    public let name: String
    /// Type OID, like the `dataTypeID` of the guide's recordings.
    public let type: UInt32

    public init(name: String, type: UInt32) {
        self.name = name
        self.type = type
    }

    enum CodingKeys: String, CodingKey { case name, type = "dataTypeID" }
}

/// The result of a statement: columns and rows as text, as psql shows them.
public struct PGResult: Hashable, Sendable {
    public var fields: [PGField]
    public var rows: [[String?]]
    /// The command tag ("SELECT 3", "UPDATE 1", "BEGIN").
    public var command: String
    /// Affected rows, when the statement reports them.
    public var affected: Int?

    public init(fields: [PGField] = [], rows: [[String?]] = [], command: String = "", affected: Int? = nil) {
        self.fields = fields
        self.rows = rows
        self.command = command
        self.affected = affected
    }

    public var hasRows: Bool { !fields.isEmpty }
}

/// A PostgreSQL error, with SQLSTATE and the position in the statement (counting from 1, in characters).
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

    /// The server interrupted the statement because of the timeout. The same code applies to the
    /// Stop button, and only the message tells them apart ("timeout" appears in it in Portuguese
    /// too).
    public var timedOut: Bool { code == Self.canceledCode && message.contains("timeout") }

    /// The learner pressed Stop: it is not an error in their code.
    public var interrupted: Bool { code == Self.canceledCode && !timedOut }
}

/// Without this, `localizedDescription` only says "SQLCore.PGError erro 1".
extension PGError: LocalizedError {
    public var errorDescription: String? { description }
}

/// Notices (NOTICE, WARNING) the server sends during a statement.
final class NoticeBox: @unchecked Sendable {
    let pq: LibPQ
    var items: [String] = []

    init(pq: LibPQ) { self.pq = pq }

    /// The notice with the labels always in English, as in psql. libpq's ready-made text mixed
    /// languages: "WARNING" comes from the server, and "DICA" the library translates according to
    /// the system.
    func add(_ result: OpaquePointer) {
        func field(_ letter: Character) -> String? {
            pq.resultErrorField(result, Int32(letter.asciiValue!)).map { String(cString: $0) }
        }
        var lines = ["\(field("V") ?? "NOTICE"):  \(field("M") ?? "")"]
        if let detail = field("D") { lines.append("DETAIL:  \(detail)") }
        if let hint = field("H") { lines.append("HINT:  \(hint)") }
        // A loop with RAISE NOTICE sends millions; nobody reads past the first ones.
        guard items.count < 1000 else { return }
        items.append(lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

/// A libpq connection. Each connection has its own queue: statements run off the main thread, one
/// at a time, and `cancel()` can be called from anywhere while a statement is waiting.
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
        // A space separates the options, and the backslash escapes it.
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

    /// A BEGIN without its COMMIT or ROLLBACK, including when an error has already doomed the transaction.
    public var isInTransaction: Bool { [LibPQ.inTransaction, LibPQ.inFailedTransaction].contains(pq.transactionStatus(conn)) }
    public var isInFailedTransaction: Bool { pq.transactionStatus(conn) == LibPQ.inFailedTransaction }

    deinit {
        if let cancelHandle { pq.freeCancel(cancelHandle) }
        pq.finish(conn)
    }

    /// Runs one statement (or several separated by `;`, returning the last result).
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

    /// Runs `body` on the connection's queue, with nothing interleaved: that is how a whole script
    /// (BEGIN … ROLLBACK) stays isolated from another one someone requests on the same connection.
    public func perform<T: Sendable>(_ body: @escaping @Sendable (PGConnection) throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                continuation.resume(with: Result { try body(self) })
            }
        }
    }

    /// Blocking version, for whoever is already on the connection's queue (inside `perform`). With
    /// several statements in the text, the last result counts, and the first error.
    ///
    /// Rows arrive in chunks, not through a `PQexec`, so that an endless result stops at `maxRows`
    /// instead of filling memory. The loop only ends when libpq says there is nothing more: the
    /// connection always leaves here ready for the next statement.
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
                // After an error or the cutoff, whatever still arrives is discarded.
                guard failure == nil else { continue }
                let piece = read(res, &bytes)
                let status = pq.resultStatus(res)
                if partial == nil { partial = piece } else {
                    partial!.rows += piece.rows
                    // libpq puts "SELECT 6" on the last chunk of rows, and the end, with no rows,
                    // comes without a tag.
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
                // The `COPY 3` that comes afterwards completes this result, as with the row chunks.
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
            // With no connection, libpq may repeat the same state: nothing else will arrive.
            if !isAlive { break }
        }
        guard isAlive else { throw Self.dropped }
        if let failure { throw failure }
        return (last, notices.items)
    }

    /// The rows of a `COPY … TO STDOUT`, as psql prints them: a single column, one row per record.
    /// Reads to the end even when it rejects, because the connection only accepts another statement
    /// after that.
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

    /// The largest result the app reads. The screen shows a few hundred rows, and grading compares
    /// a few more.
    static let maxRows = 2_000_000
    static let maxBytes = 256 << 20

    private static var tooLarge: PGError {
        PGError(code: "54000", message: AppLanguage.current.t(
            "The result is too large, and the app stopped reading it. Add a LIMIT, or count the rows with count(*).",
            "O resultado é grande demais, e o app parou de lê-lo. Ponha um LIMIT, ou conte as linhas com count(*)."
        ))
    }

    /// libpq's text for this comes out in the system language and, with no locale in the process,
    /// with the accents detached ("conex~ao"). Whoever asks `DatabaseService` for the connection
    /// gets another one on the next run.
    private static var dropped: PGError {
        PGError(code: "08006", message: AppLanguage.current.t("The database connection dropped. The app opens another one on the next run: run it again.",
                                                             "A conexão com o banco caiu. O app abre outra na próxima execução: rode de novo."))
    }

    /// After this time on a single statement, the connection interrupts it. It is for those without
    /// the Stop button: the grading `statement_timeout` is not enough, because the learner's answer
    /// can turn it off.
    public var longestStatement: DispatchTimeInterval?

    private func startWatchdog() -> DispatchSourceTimer? {
        guard let longestStatement else { return nil }
        let timer = DispatchSource.makeTimerSource(queue: .global())
        timer.schedule(deadline: .now() + longestStatement, repeating: 5)
        timer.setEventHandler { [weak self] in self?.cancel() }
        timer.resume()
        return timer
    }

    /// Asks the server to interrupt the statement in progress (it becomes error 57014).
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
