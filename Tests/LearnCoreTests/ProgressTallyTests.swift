import Foundation
import Testing
import LearnCore

struct ProgressTallyTests {
    @Test func countsOnlyTheCourseItemsAndFindsTheFirstUnsolved() {
        let tally = ProgressTally(items: ["a", "b", "c", "d"], solved: ["a", "c", "removed"])
        #expect(tally == ProgressTally(items: ["a", "b", "c", "d"], solved: ["c", "a"]))
        #expect(tally.done == 2)
        #expect(tally.total == 4)
        #expect(tally.next == "b")
    }

    @Test func everythingSolvedHasNoNext() {
        let tally = ProgressTally(items: ["a", "b"], solved: ["a", "b"])
        #expect(tally.done == 2)
        #expect(tally.next == nil)
    }

    @Test func solvingCountsAsStarted() {
        #expect(!ProgressTally(items: ["a", "b"], solved: []).started)
        #expect(ProgressTally(items: ["a", "b"], solved: ["a"]).started)
        #expect(ProgressTally(items: ["a", "b"], solved: [], touched: true).started)
    }

    @Test func readsSolvedIdsUnderTheKey() throws {
        let url = try progressFile(#"""
        {"lastRoute": "exercise:b",
         "exercises": {"a": {"solved": true, "code": "x"}, "b": {"solved": false}, "c": {"passed": 2}},
         "checkpoints": {"z": {"solved": true}}}
        """#)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(ProgressTally(items: ["a", "b", "z"], progressFile: url, under: "exercises").done == 1)
        #expect(ProgressTally(items: ["a", "b", "z"], progressFile: url, under: "checkpoints").next == "a")
        #expect(ProgressTally(items: ["a", "b", "z"], progressFile: url, under: "missing").done == 0)
    }

    @Test func anAttemptOrAScreenBeyondTheOverviewIsStarted() throws {
        let attempted = try progressFile(#"{"lastRoute": "welcome", "exercises": {"a": {"code": "draft"}}}"#)
        let reading = try progressFile(#"{"lastRoute": "chapter:intro", "exercises": {}}"#)
        let overview = try progressFile(#"{"lastRoute": "welcome", "exercises": {}}"#)
        defer { [attempted, reading, overview].forEach { try? FileManager.default.removeItem(at: $0) } }
        #expect(ProgressTally(items: ["a"], progressFile: attempted, under: "exercises").started)
        #expect(ProgressTally(items: ["a"], progressFile: reading, under: "exercises").started)
        #expect(!ProgressTally(items: ["a"], progressFile: overview, under: "exercises").started)
    }

    @Test func countsWhatWasSolvedInTheOtherLanguage() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("learn-things-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data(#"{"exercises": {"a": {"solved": true}}}"#.utf8).write(to: root.appendingPathComponent("progress-en.json"))
        let tally = ProgressTally(items: ["a", "b"], progressFile: root.appendingPathComponent("progresso.json"), under: "exercises")
        #expect(tally.done == 1 && tally.next == "b" && tally.started)
    }

    @Test func aMissingOrBrokenFileIsNoProgressAndStaysPut() throws {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("learn-things-tally-\(UUID().uuidString).json")
        #expect(ProgressTally(items: ["a"], progressFile: missing, under: "exercises") == ProgressTally(items: ["a"], solved: []))
        let broken = try progressFile("{not json")
        defer { try? FileManager.default.removeItem(at: broken) }
        #expect(ProgressTally(items: ["a"], progressFile: broken, under: "exercises") == ProgressTally(items: ["a"], solved: []))
        #expect(FileManager.default.fileExists(atPath: broken.path))
    }

    private func progressFile(_ json: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("learn-things-tally-\(UUID().uuidString).json")
        try Data(json.utf8).write(to: url)
        return url
    }
}
