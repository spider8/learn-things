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

    @Test func readsSolvedIdsUnderTheKey() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("learn-things-tally-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let json = #"""
        {"lastRoute": "exercise:b",
         "exercises": {"a": {"solved": true, "code": "x"}, "b": {"solved": false}, "c": {"passed": 2}},
         "checkpoints": {"z": {"solved": true}}}
        """#
        try Data(json.utf8).write(to: url)
        #expect(ProgressTally.solved(in: url, under: "exercises") == ["a"])
        #expect(ProgressTally.solved(in: url, under: "checkpoints") == ["z"])
        #expect(ProgressTally.solved(in: url, under: "missing").isEmpty)
    }

    @Test func aMissingOrBrokenFileIsNoProgressAndStaysPut() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("learn-things-tally-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(ProgressTally.solved(in: url, under: "exercises").isEmpty)
        try Data("{not json".utf8).write(to: url)
        #expect(ProgressTally.solved(in: url, under: "exercises").isEmpty)
        #expect(FileManager.default.fileExists(atPath: url.path))
    }
}
