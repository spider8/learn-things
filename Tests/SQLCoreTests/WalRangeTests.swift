import LearnCore
import Testing
@testable import SQLCore
@testable import SQLUI

extension DatabaseTests {
    /// Cada verificação gasta um segmento de WAL, e depois de umas 17 a faixa que o capítulo 22 lê já foi reciclada.
    /// Um script pesado entre a cópia e a correção faz o mesmo com o banco dos corretores.
    @MainActor @Test func theRangeOfChapter22OutlivesTheWAL() async throws {
        let guide = try Guide.load(from: ResourceLocator.content(.pt)), chapter = try #require(guide.chapter(id: "c22"))
        let blocks = chapter.sections.flatMap(\.blocks), path = Self.searchPath(forChapter: "c22")
        let example = try #require(blocks.lazy.compactMap { if case .example(let e) = $0, e.id == "c22-x31" { e } else { nil } }.first)
        let exercises = chapter.exercises.filter { ["c22-e17", "c22-e18", "c22-e19"].contains($0.id) }
        #expect(exercises.count == 3)
        let db = DatabaseService(ready: Self.shared, language: .pt)
        func spend() async throws {
            _ = try await db.run { c in
                for _ in 0..<24 { _ = try c.execNow("SELECT pg_switch_wal(), pg_logical_emit_message(false, 'teste', 'gasta')") }
                _ = try c.execNow("CHECKPOINT")
                _ = try c.execNow("CHECKPOINT")
            }
        }
        try await spend()
        #expect(Self.shared.hasLostWALRanges(in: StoreDatabase.name) && Self.shared.hasLostWALRanges(in: StoreDatabase.gradingName))
        let run = try await db.run { c in try ScriptRunner.run(c, example.sql, searchPath: path, mode: .rollback) }
        #expect(run.error == nil && run.last?.rows.count == 12, "\(run.error?.message ?? "")")
        for exercise in exercises {
            try await spend()
            let run = try await db.run { c in try ScriptRunner.run(c, exercise.solution, searchPath: path, mode: .rollback) }
            #expect(run.error == nil, "\(exercise.id), Executar: \(run.error?.message ?? "")")
            let verdict = try await db.grade { c in try GuideGrader.check(c, exercise, code: exercise.solution, searchPath: path, language: .pt) }
            #expect(verdict.ok, "\(exercise.id), Verificar: \(verdict.reason)")
        }
        // Também espera a cópia de correção, que é trocada em segundo plano: o teste seguinte a acharia pela metade.
        await db.resetStore()
    }
}
