import LearnCore
import LearnUI
import ParsersCore
import Testing
@testable import ParsersUI

/// The error mark in the input and the trace in the Pratt lab, without drawing.
struct ParsersMarkTests {
    @Test func aPositionFindsItsCharacter() {
        #expect(InputPlace(0, in: "") == .end)
        #expect(InputPlace(1, in: "a\tb") == .character(1))
        #expect(InputPlace(3, in: "a\tb") == .end)
        #expect(InputPlace(4, in: "a\tb") == .outside)
        #expect(InputPlace(-1, in: "ab") == .outside)
        // JavaScript counts 2 for the emoji and for \r\n, which here are a single character.
        #expect(InputPlace(2, in: "😀x") == .character(1))
        #expect(InputPlace(2, in: "a\r\nb") == .character(1))
        #expect(InputPlace(3, in: "a\r\nb") == .character(2))
    }

    @Test func aLongInputKeepsWhatIsAroundTheMarks() {
        #expect(MarkedInput.excerpt(count: 186, around: [3]) == [0..<186])
        #expect(MarkedInput.excerpt(count: 5000, around: [5000]) == [4880..<5000])
        #expect(MarkedInput.excerpt(count: 5000, around: [3000, 10]) == [0..<130, 2880..<3120])
        #expect(MarkedInput.excerpt(count: 5000, around: [1000, 1100]) == [880..<1220])
    }

    /// The text comes from the JavaScript engine: if a sentence changes there, the tree would lose the token.
    @MainActor
    @Test(arguments: AppLanguage.allCases)
    func everyTraceLineIsUnderstood(_ language: AppLanguage) throws {
        let engine = try GuideEngine(jsDirectory: ResourceLocator.jsDirectory, language: language)
        let log = engine.pratt("-(1.5 + x) * 3 ^ 2 ^ 2 - 4").log
        #expect(log.contains { $0.text.contains("<") })
        for line in log where !line.text.hasPrefix("parseExpr(") {
            let read = PrattCallLine(line)
            #expect(read.note != nil, "\(line.text)")
            #expect(read.isPeek == line.text.contains("<"), "\(line.text)")
        }
    }
}
