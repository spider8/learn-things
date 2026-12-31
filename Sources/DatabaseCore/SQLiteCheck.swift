import Foundation
import LearnCore

/// Confere o arquivo do laboratório com o SQLite do macOS: `PRAGMA integrity_check`, quantas
/// linhas cada tabela tem e, se pedido, as linhas de uma consulta. O arquivo (e o `-wal`, quando
/// há) vai para uma pasta temporária e some depois.
public enum SQLiteCheck {
    public static let tool = URL(fileURLWithPath: "/usr/bin/sqlite3")

    public struct Report: Sendable, Hashable {
        /// "ok", ou as linhas em que o SQLite diz o que está malformado.
        public let integrity: [String]
        public let counts: [String: Int]
        public let version: String
        /// As linhas da consulta pedida, como o SQLite as devolveu; nil sem consulta.
        public var query: QueryRows? = nil

        public var isOK: Bool { integrity == ["ok"] }
    }

    /// O que o SQLite respondeu à mesma consulta: as linhas, ou o erro dele.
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
                // A consulta roda antes da conferência: ao fechar, o sqlite3 faz o checkpoint do WAL
                // e o apaga, e as duas leituras precisam ver o mesmo log.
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

    /// As linhas do modo `-quote` do sqlite3: valores separados por vírgula, texto entre aspas
    /// simples (com `''` dentro), NULL e números como estão.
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
                // Depois de um valor vem uma vírgula ou o fim da linha.
                guard i < line.endIndex else { break }
                i = line.index(after: i)
            }
            return values
        }
    }

    /// As linhas do banco e as do SQLite são as mesmas: na ordem, quando a consulta tem ORDER BY,
    /// e como conjunto, quando não tem. Números com uma pequena tolerância, porque a soma de
    /// números reais do SQLite compensa o arredondamento e a do banco de bolso não.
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
