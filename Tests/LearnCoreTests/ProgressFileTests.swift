import Foundation
import Testing
@testable import LearnCore

@MainActor
struct ProgressFileTests {
    struct State: Codable, Equatable {
        var done: [String] = []
    }

    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("learn-things-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func flushWritesWhatIsPending() throws {
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        let file = ProgressFile<State>(url: root.appendingPathComponent("progresso.json"))
        #expect(file.load() == nil)

        file.save(State(done: ["a"]))
        file.save(State(done: ["a", "b"]))
        // Antes do atraso nada foi gravado; `flush` grava a última versão.
        #expect(!FileManager.default.fileExists(atPath: file.url.path))
        file.flush()
        #expect(ProgressFile<State>(url: file.url).load() == State(done: ["a", "b"]))
    }

    /// As Boas-vindas pedem a cada curso aberto que grave antes de contar; sem nada esperando,
    /// isso não pode reescrever o arquivo.
    @Test func flushWithNothingPendingWritesNothing() throws {
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        let file = ProgressFile<State>(url: root.appendingPathComponent("progresso.json"))

        file.flush()
        #expect(!FileManager.default.fileExists(atPath: file.url.path))

        file.save(State(done: ["a"]))
        file.flush()
        try FileManager.default.removeItem(at: file.url)
        file.flush()
        #expect(!FileManager.default.fileExists(atPath: file.url.path))
    }

    @Test func movingFlushesToTheOldFile() throws {
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        let pt = root.appendingPathComponent("progresso.json")
        let en = root.appendingPathComponent("progress-en.json")
        let file = ProgressFile<State>(url: pt)

        file.save(State(done: ["pt"]))
        file.move(to: en)
        #expect(ProgressFile<State>(url: pt).load() == State(done: ["pt"]))
        #expect(file.load() == nil)
    }

    @Test func unreadableFileIsSetAsideNotOverwritten() throws {
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("progresso.json")
        try Data("{ not json".utf8).write(to: url)
        let file = ProgressFile<State>(url: url)

        #expect(file.load() == nil)
        file.save(State())
        file.flush()
        let names = try FileManager.default.contentsOfDirectory(atPath: root.path)
        let aside = try #require(names.first { $0.hasPrefix("progresso.unreadable-") })
        #expect(try String(contentsOf: root.appendingPathComponent(aside), encoding: .utf8) == "{ not json")
    }
}
