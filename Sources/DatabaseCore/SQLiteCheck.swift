import Foundation
import LearnCore

/// Checks the lab's file with macOS SQLite: `PRAGMA integrity_check`, how many rows each table has,
/// and, if asked, the rows of a query. The file (and the `-wal`, when there is one) goes to a
/// temporary folder and is removed afterwards.
public enum SQLiteCheck {
    public static let tool = URL(fileURLWithPath: "/usr/bin/sqlite3")

    public struct Report: Sendable, Hashable {
        /// "ok", or the lines in which SQLite says what is malformed.
        public let integrity: [String]
        public let counts: [String: Int]
        public let version: String
        /// The rows of the requested query, as SQLite returned them; nil with no query.
        public var query: QueryRows? = nil

        public var isOK: Bool { integrity == ["ok"] }
    }

    /// What SQLite answered to the same query: the rows, or its error.
    public enum QueryRows: Sendable, Hashable {
        case rows([[JSONValue]])
        case failed(String)
    }

    public enum Failure: Error, Sendable, Hashable {
        case missingTool
        case failed(String)
    }

    public static func run(bytes: Data, wal: Data? = nil, tables: [String], query: String? = nil) async -> Result<Report, Failure> {
        guard FileManager.default.isExecutableFile(atPath: tool.path) else { return .failure(.missingTool) }
        return await Task.detached {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("banco-de-bolso-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: folder) }
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let file = folder.appendingPathComponent("pocket.db")
                try bytes.write(to: file)
                if let wal, !wal.isEmpty { try wal.write(to: folder.appendingPathComponent("pocket.db-wal")) }
                // The query runs before the check: on closing, sqlite3 checkpoints the WAL and
                // deletes it, and both reads need to see the same log.
                var rows: QueryRows?
                if let query {
                    let (status, out, err) = try execute(arguments: ["-batch", "-quote", file.path, query])
                    rows = status == 0 && err.isEmpty ? .rows(parseQuote(out)) : .failed((err.isEmpty ? out : err).trimmingCharacters(in: .whitespacesAndNewlines))
                }
                let counts = tables.map { "SELECT 'count', '\($0)', count(*) FROM \"\($0)\";" }.joined()
                let sql = "SELECT 'version', sqlite_version(); PRAGMA integrity_check; " + counts
                let (status, out, err) = try execute(arguments: ["-batch", "-separator", "\t", file.path, sql])
                guard status == 0 else { return .failure(.failed(err.isEmpty ? out : err)) }
                var report = parse(out)
                report.query = rows
                return .success(report)
            } catch {
                return .failure(.failed("\(error)"))
            }
        }.value
    }

    static func parse(_ out: String) -> Report {
        var integrity: [String] = []
        var counts: [String: Int] = [:]
        var version = ""
        for line in out.split(separator: "\n", omittingEmptySubsequences: true) {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            if fields.first == "version", fields.count == 2 {
                version = fields[1]
            } else if fields.first == "count", fields.count == 3 {
                counts[fields[1]] = Int(fields[2]) ?? -1
            } else {
                integrity.append(String(line))
            }
        }
        return Report(integrity: integrity, counts: counts, version: version)
    }

    /// The lines of sqlite3's `-quote` mode: comma-separated values, text in single quotes (with
    /// `''` inside), NULL and numbers as they are.
    static func parseQuote(_ out: String) -> [[JSONValue]] {
        out.split(separator: "\n", omittingEmptySubsequences: true).map { line in
            var values: [JSONValue] = []
            var i = line.startIndex
            while i <= line.endIndex {
                if i < line.endIndex, line[i] == "'" {
                    var text = ""
                    var j = line.index(after: i)
                    while j < line.endIndex {
                        if line[j] == "'" {
                            let next = line.index(after: j)
                            if next < line.endIndex, line[next] == "'" {
                                text.append("'")
                                j = line.index(after: next)
                                continue
                            }
                            break
                        }
                        text.append(line[j])
                        j = line.index(after: j)
                    }
                    values.append(.string(text))
                    i = j < line.endIndex ? line.index(after: j) : line.endIndex
                } else {
                    let end = line[i...].firstIndex(of: ",") ?? line.endIndex
                    let word = String(line[i..<end])
                    values.append(word == "NULL" ? .null : Double(word).map(JSONValue.number) ?? .string(word))
                    i = end
                }
                // After a value comes a comma or the end of the line.
                guard i < line.endIndex else { break }
                i = line.index(after: i)
            }
            return values
        }
    }

    /// The database's rows and SQLite's are the same: in order, when the query has ORDER BY, and as
    /// a set, when it doesn't. Numbers with a small tolerance, because SQLite's sum of real numbers
    /// compensates for rounding and the pocket database's doesn't.
    public static func sameRows(_ ours: [[JSONValue]], _ theirs: [[JSONValue]], ordered: Bool) -> Bool {
        guard ours.count == theirs.count else { return false }
        if ordered { return zip(ours, theirs).allSatisfy(sameRow) }
        let key = { (row: [JSONValue]) in row.map(describe).joined(separator: "\u{1f}") }
        return zip(ours.sorted { key($0) < key($1) }, theirs.sorted { key($0) < key($1) }).allSatisfy(sameRow)
    }

    private static func sameRow(_ a: [JSONValue], _ b: [JSONValue]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { x, y in
            if case .number(let p) = x, case .number(let q) = y { return abs(p - q) <= 1e-9 * max(1, abs(p), abs(q)) }
            return x == y
        }
    }

    private static func describe(_ value: JSONValue) -> String {
        switch value {
        case .null: "N"
        case .number(let n): "n" + String(format: "%.9g", n)
        case .string(let s): "s" + s
        default: "?"
        }
    }

    private static func execute(arguments: [String]) throws -> (Int32, String, String) {
        let process = Process()
        process.executableURL = tool
        process.arguments = arguments
        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err
        process.standardInput = FileHandle.nullDevice
        try process.run()
        let outData = out.fileHandleForReading.readDataToEndOfFile()
        let errData = err.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: outData, as: UTF8.self), String(decoding: errData, as: UTF8.self))
    }
}
