import CodeCore
import Testing

struct LineDiffTests {
    @Test func anExtraHeaderIsTheOnlyLineMarked() {
        let diff = LineDiff(expected: ["ana", "bia", "caio"], got: ["nome", "ana", "bia", "caio"])
        #expect(diff.extra == [0] && diff.missing.isEmpty)
    }

    @Test func aMissingLineIsMarkedInWhatWasExpected() {
        let diff = LineDiff(expected: ["ana", "bia", "caio"], got: ["ana", "caio"])
        #expect(diff.missing == [1] && diff.extra.isEmpty)
    }

    @Test func aChangedLineIsMarkedOnBothSides() {
        let diff = LineDiff(expected: ["a", "b", "c"], got: ["a", "x", "c"])
        #expect(diff.missing == [1] && diff.extra == [1])
        let empty = LineDiff(expected: [], got: ["a"])
        #expect(empty.extra == [0] && empty.missing.isEmpty)
    }
}
