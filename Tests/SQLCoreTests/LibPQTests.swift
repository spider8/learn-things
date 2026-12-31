import Foundation
import Testing
@testable import SQLCore

/// libpq opened with `dlopen`: every function found in Homebrew's, and a place without it becomes
/// an error, not a jump to address zero.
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

    /// A library that opens but isn't libpq: the first function is missing.
    @Test func aLibraryWithoutTheFunctionsIsAnError() {
        do {
            _ = try LibPQ.load(URL(fileURLWithPath: "/usr/lib/libz.dylib"))
            Issue.record("a libz não é a libpq")
        } catch {
            #expect(error.reason.contains("PQconnectdbParams"))
        }
    }
}
