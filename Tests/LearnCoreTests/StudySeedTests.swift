import Foundation
import Testing
@testable import LearnCore

struct StudySeedTests {
    private func write(_ json: String, in root: URL, _ name: String) throws -> URL {
        let url = root.appendingPathComponent(name)
        try Data(json.utf8).write(to: url)
        return url
    }

    @Test func readsBothLanguagesAndMergesThem() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("learn-things-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let pt = try write("""
        {"exercises": {
            "clean": {"solved": true},
            "hinted": {"solved": true, "hintsShown": 2},
            "compared": {"solved": true, "sawSolution": true},
            "tried": {"solved": false, "passed": 1, "total": 3, "hintsShown": 1},
            "wrong-prediction": {"solved": false, "prediction": "b"},
            "right-prediction": {"solved": true, "prediction": "a"}
        }}
        """, in: root, "progresso.json")
        let en = try write("""
        {"exercises": {
            "only-english": {"solved": true},
            "clean": {"solved": true, "hintsShown": 1}
        }}
        """, in: root, "progress-en.json")
        let missing = root.appendingPathComponent("nope.json")

        let seeds = StudySeed.read(files: [pt, en, missing], under: "exercises")
        let byID = Dictionary(uniqueKeysWithValues: seeds.map { ($0.id, $0) })

        #expect(byID["tried"] == nil)
        #expect(byID["clean"] == StudySeed(id: "clean", solved: true, help: .hints))
        #expect(byID["hinted"]?.help == .hints)
        // Outside the SQL guide, the solution may have been opened after succeeding.
        #expect(byID["compared"]?.help == .hints)
        #expect(byID["wrong-prediction"] == StudySeed(id: "wrong-prediction", solved: false, missed: 1))
        #expect(byID["right-prediction"] == StudySeed(id: "right-prediction", solved: true))
        #expect(byID["only-english"]?.solved == true)
        #expect(seeds.count == 6)

        let strict = StudySeed.read(files: [pt], under: "exercises", solutionIsHelp: { $0 == "compared" })
        #expect(strict.first { $0.id == "compared" }?.help == .solution)
    }

    @Test func mergingKeepsTheStrongestSignal() {
        let merged = StudySeed.merging([
            [StudySeed(id: "a", solved: false, missed: 1)],
            [StudySeed(id: "a", solved: true, help: .solution), StudySeed(id: "b", solved: true)],
        ])
        #expect(merged == [StudySeed(id: "a", solved: true, help: .solution, missed: 1), StudySeed(id: "b", solved: true)])
    }
}
