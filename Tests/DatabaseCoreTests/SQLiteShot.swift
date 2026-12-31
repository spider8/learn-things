import Foundation
import SQLite3

/// A connection to the system's SQLite, so the tests can check what the figures say about it.
final class SQLiteConnection {
    private var db: OpaquePointer?

    init(_ file: URL) throws {
        guard sqlite3_open(file.path, &db) == SQLITE_OK else { throw CocoaError(.fileReadUnknown) }
        sqlite3_extended_result_codes(db, 1)
    }

    deinit { sqlite3_close_v2(db) }

    /// SQLite's extended code: `SQLITE_OK`, or the error.
    @discardableResult
    func run(_ sql: String) -> Int32 { sqlite3_exec(db, sql, nil, nil, nil) }

    /// The column of each row, the first one if not specified.
    func column(_ sql: String, _ index: Int32 = 0) -> [String] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(statement) }
        var values: [String] = []
        while sqlite3_step(statement) == SQLITE_ROW { values.append(sqlite3_column_text(statement, index).map { String(cString: $0) } ?? "NULL") }
        return values
    }

    /// How many pages came from the file to answer the query, starting from an empty cache.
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

/// A folder just for the test, deleted at the end.
func withDatabaseFolder<T>(_ body: (URL) throws -> T) throws -> T {
    let folder = FileManager.default.temporaryDirectory.appending(path: "database-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    return try body(folder)
}
