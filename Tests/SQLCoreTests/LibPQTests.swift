import Foundation
import Testing
@testable import SQLCore

/// A libpq aberta com `dlopen`: todas as funções achadas na do Homebrew, e um lugar sem ela vira
/// um erro, e não um salto para o endereço zero.
struct LibPQTests {
    @Test func loadsEveryFunctionFromTheInstalledLibrary() throws {
        let bin = try #require(PostgresServer.candidates.first { FileManager.default.isExecutableFile(atPath: $0 + "/postgres") })
        let path = LibPQ.path(forBin: URL(fileURLWithPath: bin))
        #expect(path.lastPathComponent == "libpq.5.dylib")
        let first = try LibPQ.load(path)
        let again = try LibPQ.load(path)
        #expect(unsafeBitCast(first.sendQuery, to: UnsafeRawPointer.self) == unsafeBitCast(again.sendQuery, to: UnsafeRawPointer.self))
    }

    @Test func aMissingLibraryIsAnError() {
        let bin = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("sem-postgres-\(UUID())/bin")
        #expect(throws: LibPQ.LoadError.self) { try LibPQ.load(LibPQ.path(forBin: bin)) }
    }

    /// Uma biblioteca que abre mas não é a libpq: falta a primeira função.
    @Test func aLibraryWithoutTheFunctionsIsAnError() {
        do {
            _ = try LibPQ.load(URL(fileURLWithPath: "/usr/lib/libz.dylib"))
            Issue.record("a libz não é a libpq")
        } catch {
            #expect(error.reason.contains("PQconnectdbParams"))
        }
    }
}
