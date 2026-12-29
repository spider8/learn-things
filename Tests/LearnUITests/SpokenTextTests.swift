import Testing
@testable import LearnUI

struct SpokenTextTests {
    @Test func markupLeavesAndCodeStays() {
        #expect(MarkdownText.plain("A `Limit` devolve a linha **1**.") == "A Limit devolve a linha 1.")
        #expect(MarkdownText.plain("count(*) e 2 * 3 * 4") == "count(*) e 2 * 3 * 4")
        #expect(MarkdownText.plain("`count(*)`") == "count(*)")
    }

    @Test func aBacktickCanBeCode() {
        #expect(MarkdownText.plain("o \(MarkdownText.code("`")) aqui") == "o ` aqui")
        #expect(MarkdownText.plain("o \(MarkdownText.code("$(")) aqui") == "o $( aqui")
    }
}
