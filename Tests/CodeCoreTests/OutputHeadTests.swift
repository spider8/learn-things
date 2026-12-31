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

    /// Interrupted output also shows where it stopped.
    @Test func anEndlessOutputKeepsItsLastLines() {
        let head = OutputHead((1...100).map { "\($0)\n" }.joined(), size: .endless)
        #expect(head.text.hasPrefix("1\n2\n") && head.text.hasSuffix("\n20"))
        #expect(head.tail == "96\n97\n98\n99\n100")
        #expect(head.hiddenLines == 75)
        #expect(OutputHead("1\n2\n", size: .endless).tail == nil)
        #expect(OutputHead((1...22).map { "\($0)\n" }.joined(), size: .endless).tail == "21\n22")
        #expect(OutputHead(String(repeating: "x\n", count: 100), size: .full).tail == nil)
        let wide = OutputHead(String(repeating: "x\n", count: 30) + String(repeating: "ç", count: 9_000), size: .endless)
        #expect((1_990...2_000).contains(wide.tail?.utf8.count ?? 0))
    }

    /// A single endless line is cut in the middle, but not in the middle of a character.
    @Test(arguments: ["x", "ç", "xç", "xxç", "😀", "x😀"]) func oneEndlessLineIsCut(_ unit: String) {
        let head = OutputHead(String(repeating: unit, count: 50_000), size: .endless)
        #expect(head.clipped)
        #expect(head.hiddenLines == 0)
        #expect((1_990...2_000).contains(head.text.utf8.count))
        #expect(!head.text.contains("\u{FFFD}"))
    }
}
