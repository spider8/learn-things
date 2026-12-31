import Foundation
import LearnCore
import Testing
@testable import SQLCore

/// Two setups of the same server at once, like the app reopened while the server is still finishing
/// the previous app's `CREATE DATABASE`. A server of its own, in a temporary folder.
@Suite(.enabled(if: PostgresServer.candidates.contains { FileManager.default.isExecutableFile(atPath: $0 + "/postgres") }))
struct SQLPreparationTests {
    @Test func twoPreparationsWaitForEachOther() async throws {
        // Short: a Unix socket path is at most 103 bytes.
        let root = URL(fileURLWithPath: "/tmp/lt-\(UUID().uuidString.prefix(8))")
        defer { try? FileManager.default.removeItem(at: root) }
        let server = try PostgresServer(root: root, port: 54317)
        try server.start()
        defer { server.stop() }
        let json = #"{"bootstrap":"SELECT 1","seed":"CREATE TABLE t (a int)","extensions":[],"setups":{},"schema":[]}"#
        let info = try JSONDecoder().decode(DatabaseInfo.self, from: Data(json.utf8))
        try await withThrowingTaskGroup { group in
            for _ in 0..<3 {
                group.addTask { _ = try StoreDatabase(server: server, info: info).prepare() }
            }
            try await group.waitForAll()
        }
        let names = try server.connect(database: "postgres").execNow("SELECT datname FROM pg_database WHERE datname LIKE 'store%' ORDER BY 1")
        #expect(names.result.rows.compactMap(\.first) == ["store", "store_grading", "store_template"])
    }
}
