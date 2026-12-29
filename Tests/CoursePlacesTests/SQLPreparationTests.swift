import Foundation
import LearnCore
import Testing
@testable import SQLCore

/// Dois preparos do mesmo servidor ao mesmo tempo, como o app reaberto enquanto o servidor ainda
/// termina o `CREATE DATABASE` do app anterior. Um servidor próprio, numa pasta temporária.
@Suite(.enabled(if: PostgresServer.candidates.contains { FileManager.default.isExecutableFile(atPath: $0 + "/postgres") }))
struct SQLPreparationTests {
    @Test func twoPreparationsWaitForEachOther() async throws {
        // Curto: o caminho de um socket Unix tem no máximo 103 bytes.
        let root = URL(fileURLWithPath: "/tmp/lt-\(UUID().uuidString.prefix(8))")
        defer { try? FileManager.default.removeItem(at: root) }
        let server = try PostgresServer(root: root, port: 54317)
        try server.start()
        defer { server.stop() }
        let json = #"{"bootstrap":"SELECT 1","seed":"CREATE TABLE t (a int)","extensions":[],"setups":{},"schema":[],"er":{}}"#
        let info = try JSONDecoder().decode(DatabaseInfo.self, from: Data(json.utf8))
        try await withThrowingTaskGroup { group in
            for _ in 0..<3 {
                group.addTask { _ = try StoreDatabase(server: server, info: info).prepare() }
            }
            try await group.waitForAll()
        }
        let names = try server.connect(database: "postgres").execNow("SELECT datname FROM pg_database WHERE datname LIKE 'loja%' ORDER BY 1")
        #expect(names.result.rows.compactMap(\.first) == ["loja", "loja_correcao", "loja_modelo"])
    }
}
