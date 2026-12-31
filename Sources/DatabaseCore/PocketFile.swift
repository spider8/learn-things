import Foundation

/// The Pocket database file from one session to the next: the database and its `-wal`. They go in a
/// single file, written at once, so that both are always from the same moment.
public struct PocketFile: Codable, Sendable, Hashable {
    public let database: Data
    public let wal: Data?

    public init(database: Data, wal: Data?) {
        self.database = database
        self.wal = wal
    }

    /// `nil` when there is no file, or when it isn't one of these.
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
