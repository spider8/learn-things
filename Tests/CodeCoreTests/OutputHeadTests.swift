import CodeCore
import Testing

@Suite struct OutputHeads {
    @Test func normalOutputIsWhole() {
        let head = OutputHead("um\n\ndois\n", size: .full)
        #expect(head.text == "um\n\ndois")
        #expect(head.lineCount == 3)
        #expect(head.hiddenLines == 0)
        #expect(!head.clipped)
        #expect(OutputHead("", size: .full).lineCount == 0)
        #expect(OutputHead("\n", size: .full).lineCount == 1)
        #expect(!OutputHead("sem quebra", size: .stage).clipped)
    }

    @Test func exactlyTheLimitIsNotClipped() {
        let eight = OutputHead(String(repeating: "x\n", count: 8), size: .stage)
        #expect(eight.lineCount == 8 && !eight.clipped)
        let nine = OutputHead(String(repeating: "x\n", count: 9), size: .stage)
        #expect(nine.clipped && nine.hiddenLines == 1 && nine.lineCount == 9)
        #expect(nine.text.split(separator: "\n").count == 8)
    }

    @Test func manyLinesAreCounted() {
        let head = OutputHead(String(repeating: "oi\n", count: 21_845), size: .compared)
        #expect(head.lineCount == 21_845)
        #expect(head.hiddenLines == 21_645)
        #expect(head.text.utf8.count < 1_000)
    }

    /// Uma linha só, sem fim, corta no meio, mas não no meio de um caractere.
    @Test(arguments: ["x", "ç", "xç", "xxç", "😀", "x😀"]) func oneEndlessLineIsCut(_ unit: String) {
        let head = OutputHead(String(repeating: unit, count: 50_000), size: .endless)
        #expect(head.clipped)
        #expect(head.hiddenLines == 0)
        #expect((1_990...2_000).contains(head.text.utf8.count))
        #expect(!head.text.contains("\u{FFFD}"))
    }
}
