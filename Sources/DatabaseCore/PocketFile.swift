import Foundation

/// O arquivo do Banco de bolso entre uma sessão e outra: o banco e o `-wal` dele. Vão num arquivo só,
/// gravado de uma vez, para os dois serem sempre do mesmo momento.
public struct PocketFile: Codable, Sendable, Hashable {
    public let database: Data
    public let wal: Data?

    public init(database: Data, wal: Data?) {
        self.database = database
        self.wal = wal
    }

    /// `nil` quando não há arquivo, ou quando ele não é um destes.
    public init?(contentsOf url: URL) {
        guard let data = try? Data(contentsOf: url),
              let file = try? PropertyListDecoder().decode(PocketFile.self, from: data) else { return nil }
        self = file
    }

    public func write(to url: URL) throws {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(self).write(to: url, options: .atomic)
    }
}
