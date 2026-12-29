import Foundation
import SQLite3

/// Uma conexão com o SQLite do sistema, para os testes conferirem o que as figuras dizem dele.
final class SQLiteConnection {
    private var db: OpaquePointer?

    init(_ file: URL) throws {
        guard sqlite3_open(file.path, &db) == SQLITE_OK else { throw CocoaError(.fileReadUnknown) }
        sqlite3_extended_result_codes(db, 1)
    }

    deinit { sqlite3_close_v2(db) }

    /// O código estendido do SQLite: `SQLITE_OK`, ou o erro.
    @discardableResult
    func run(_ sql: String) -> Int32 { sqlite3_exec(db, sql, nil, nil, nil) }

    /// A coluna de cada linha, a primeira se não disser qual.
    func column(_ sql: String, _ index: Int32 = 0) -> [String] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(statement) }
        var values: [String] = []
        while sqlite3_step(statement) == SQLITE_ROW { values.append(sqlite3_column_text(statement, index).map { String(cString: $0) } ?? "NULL") }
        return values
    }

    /// Quantas páginas vieram do arquivo para responder a consulta, a partir de um cache vazio.
    func pagesRead(_ sql: String) -> Int {
        var now: Int32 = 0, most: Int32 = 0
        sqlite3_db_release_memory(db)
        sqlite3_db_status(db, SQLITE_DBSTATUS_CACHE_MISS, &now, &most, 1)
        _ = column(sql)
        sqlite3_db_status(db, SQLITE_DBSTATUS_CACHE_MISS, &now, &most, 0)
        return Int(now)
    }

    func ints(_ sql: String) -> [Int] { column(sql).compactMap(Int.init) }
}

/// Uma pasta só do teste, apagada no fim.
func withDatabaseFolder<T>(_ body: (URL) throws -> T) throws -> T {
    let folder = FileManager.default.temporaryDirectory.appending(path: "database-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    return try body(folder)
}
