import Foundation

/// Confere o arquivo do laboratório com o SQLite do macOS: `PRAGMA integrity_check` e quantas
/// linhas cada tabela tem. O arquivo vai para uma pasta temporária e some depois.
public enum SQLiteCheck {
    public static let tool = URL(fileURLWithPath: "/usr/bin/sqlite3")

    public struct Report: Sendable, Hashable {
        /// "ok", ou as linhas em que o SQLite diz o que está malformado.
        public let integrity: [String]
        public let counts: [String: Int]
        public let version: String

        public var isOK: Bool { integrity == ["ok"] }
    }

    public enum Failure: Error, Sendable, Hashable {
        case missingTool
        case failed(String)
    }

    public static func run(bytes: Data, tables: [String]) async -> Result<Report, Failure> {
        guard FileManager.default.isExecutableFile(atPath: tool.path) else { return .failure(.missingTool) }
        return await Task.detached {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("banco-de-bolso-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: folder) }
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let file = folder.appendingPathComponent("bolso.db")
                try bytes.write(to: file)
                let counts = tables.map { "SELECT 'count', '\($0)', count(*) FROM \"\($0)\";" }.joined()
                let sql = "SELECT 'version', sqlite_version(); PRAGMA integrity_check; " + counts
                let (status, out, err) = try execute(arguments: ["-batch", "-separator", "\t", file.path, sql])
                guard status == 0 else { return .failure(.failed(err.isEmpty ? out : err)) }
                return .success(parse(out))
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
