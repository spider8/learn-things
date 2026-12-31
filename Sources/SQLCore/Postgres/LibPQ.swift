import Foundation
import Synchronization

/// The libpq of Homebrew's PostgreSQL, opened with `dlopen` when the server is started, not by dyld
/// when the app launches. That way the app opens and compiles without PostgreSQL, and a PostgreSQL
/// installed while the app is open works on "Try Again", without reopening the app.
///
/// These are only the functions `PGConnection` uses, with the types from `libpq-fe.h`. Once opened,
/// the library stays loaded until the app quits; a failed attempt is not cached.
struct LibPQ: @unchecked Sendable {
    typealias Conn = OpaquePointer
    typealias Result = OpaquePointer
    typealias Cancel = OpaquePointer
    typealias NoticeReceiver = @convention(c) (UnsafeMutableRawPointer?, Result?) -> Void

    // ConnStatusType and ExecStatusType: C enums, the size of an int.
    static let connectionOK: UInt32 = 0
    static let emptyQuery: UInt32 = 0
    static let commandOK: UInt32 = 1
    static let tuplesOK: UInt32 = 2
    static let copyOut: UInt32 = 3
    static let copyIn: UInt32 = 4
    static let copyBoth: UInt32 = 8
    static let singleTuple: UInt32 = 9
    static let tuplesChunk: UInt32 = 12

    // PGTransactionStatusType.
    static let inTransaction: UInt32 = 2
    static let inFailedTransaction: UInt32 = 3

    let connectdbParams: @convention(c) (UnsafePointer<UnsafePointer<CChar>?>, UnsafePointer<UnsafePointer<CChar>?>, Int32) -> Conn?
    let status: @convention(c) (Conn) -> UInt32
    let transactionStatus: @convention(c) (Conn) -> UInt32
    let errorMessage: @convention(c) (Conn) -> UnsafePointer<CChar>
    let finish: @convention(c) (Conn) -> Void
    let backendPID: @convention(c) (Conn) -> Int32
    let getCancel: @convention(c) (Conn) -> Cancel?
    let freeCancel: @convention(c) (Cancel) -> Void
    let cancel: @convention(c) (Cancel, UnsafeMutablePointer<CChar>, Int32) -> Int32
    let setNoticeReceiver: @convention(c) (Conn, NoticeReceiver?, UnsafeMutableRawPointer?) -> NoticeReceiver?
    let sendQuery: @convention(c) (Conn, UnsafePointer<CChar>) -> Int32
    let setChunkedRowsMode: @convention(c) (Conn, Int32) -> Int32
    let clear: @convention(c) (Result) -> Void
    let resultStatus: @convention(c) (Result) -> UInt32
    let putCopyEnd: @convention(c) (Conn, UnsafePointer<CChar>?) -> Int32
    let getCopyData: @convention(c) (Conn, UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>, Int32) -> Int32
    let freemem: @convention(c) (UnsafeMutableRawPointer?) -> Void
    let binaryTuples: @convention(c) (Result) -> Int32
    let getResult: @convention(c) (Conn) -> Result?
    let nfields: @convention(c) (Result) -> Int32
    let ntuples: @convention(c) (Result) -> Int32
    let fname: @convention(c) (Result, Int32) -> UnsafePointer<CChar>
    let ftype: @convention(c) (Result, Int32) -> UInt32
    let getisnull: @convention(c) (Result, Int32, Int32) -> Int32
    let getvalue: @convention(c) (Result, Int32, Int32) -> UnsafePointer<CChar>
    let cmdStatus: @convention(c) (Result) -> UnsafePointer<CChar>
    let cmdTuples: @convention(c) (Result) -> UnsafePointer<CChar>
    let resultErrorField: @convention(c) (Result, Int32) -> UnsafePointer<CChar>?
    let resultErrorMessage: @convention(c) (Result) -> UnsafePointer<CChar>

    /// The library didn't open, or a function is missing from it.
    struct LoadError: Error, Equatable {
        let path: String
        let reason: String
    }

    /// Where libpq is, starting from the `bin` folder of Homebrew's PostgreSQL.
    static func path(forBin bin: URL) -> URL {
        bin.deletingLastPathComponent().appendingPathComponent("lib/postgresql/libpq.5.dylib")
    }

    private static let loaded = Mutex<[String: LibPQ]>([:])

    static func load(_ url: URL) throws(LoadError) -> LibPQ {
        let path = url.standardizedFileURL.path
        if let lib = loaded.withLock({ $0[path] }) { return lib }
        guard let handle = dlopen(path, RTLD_NOW | RTLD_LOCAL) else {
            throw LoadError(path: path, reason: dlerror().map { String(cString: $0) } ?? "dlopen")
        }
        do {
            let lib = try LibPQ(handle: handle, path: path)
            loaded.withLock { $0[path] = lib }
            return lib
        } catch {
            dlclose(handle)
            throw error
        }
    }

    private init(handle: UnsafeMutableRawPointer, path: String) throws(LoadError) {
        func symbol<T>(_ name: String) throws(LoadError) -> T {
            guard let pointer = dlsym(handle, name) else { throw LoadError(path: path, reason: "\(name) not found") }
            return unsafeBitCast(pointer, to: T.self)
        }
        connectdbParams = try symbol("PQconnectdbParams")
        status = try symbol("PQstatus")
        transactionStatus = try symbol("PQtransactionStatus")
        errorMessage = try symbol("PQerrorMessage")
        finish = try symbol("PQfinish")
        backendPID = try symbol("PQbackendPID")
        getCancel = try symbol("PQgetCancel")
        freeCancel = try symbol("PQfreeCancel")
        cancel = try symbol("PQcancel")
        setNoticeReceiver = try symbol("PQsetNoticeReceiver")
        sendQuery = try symbol("PQsendQuery")
        setChunkedRowsMode = try symbol("PQsetChunkedRowsMode")
        clear = try symbol("PQclear")
        resultStatus = try symbol("PQresultStatus")
        putCopyEnd = try symbol("PQputCopyEnd")
        getCopyData = try symbol("PQgetCopyData")
        freemem = try symbol("PQfreemem")
        binaryTuples = try symbol("PQbinaryTuples")
        getResult = try symbol("PQgetResult")
        nfields = try symbol("PQnfields")
        ntuples = try symbol("PQntuples")
        fname = try symbol("PQfname")
        ftype = try symbol("PQftype")
        getisnull = try symbol("PQgetisnull")
        getvalue = try symbol("PQgetvalue")
        cmdStatus = try symbol("PQcmdStatus")
        cmdTuples = try symbol("PQcmdTuples")
        resultErrorField = try symbol("PQresultErrorField")
        resultErrorMessage = try symbol("PQresultErrorMessage")
    }
}
