import Foundation
import Testing
@testable import LearnCore

private func kinds(_ spans: [HighlightSpan], in text: String) -> [String: HighlightKind] {
    Dictionary(spans.map { ((text as NSString).substring(with: $0.range), $0.kind) }, uniquingKeysWith: { first, _ in first })
}

@Test func svgHighlighting() {
    let code = "<svg viewBox=\"0 0 640 400\">\n  <circle cx=\"320\" />\n</svg>"
    let k = kinds(MarkupHighlighter.markup(code), in: code)
    #expect(k["svg"] == .keyword && k["circle"] == .keyword)
    #expect(k["viewBox"] == .key && k["cx"] == .key)
    #expect(k["\"0 0 640 400\""] == .string)
    #expect(k["/>"] == .punctuation && k["</"] == .punctuation)
}

@Test func htmlColorsItsStyleAndLeavesTheTextAlone() {
    let code = "<!doctype html>\n<style>p { color: navy }</style>\n<p>Hello, <b>world</b>!</p><!-- end -->"
    let k = kinds(MarkupHighlighter.markup(code), in: code)
    #expect(k["doctype"] == .keyword && k["color"] == .key && k["{"] == .punctuation)
    #expect(k["Hello"] == nil && k["world"] == nil && k["navy"] == nil)
    #expect(k["<!-- end -->"] == .comment)
}

@Test func cssHighlighting() {
    let code = "p   { font-size: 1.5em; margin-left: 1em } /* em */"
    let k = kinds(MarkupHighlighter.css(code), in: code)
    #expect(k["p"] == .keyword && k["font-size"] == .key && k["margin-left"] == .key)
    #expect(k["1.5em"] == .number && k["/* em */"] == .comment)
}

@Test(arguments: ["<", "<a", "<a href=\"", "<style>", "<style>p {", "é <b>ã</b>", "<!--"])
func unfinishedMarkupStaysInsideTheText(code: String) {
    #expect(MarkupHighlighter.markup(code).allSatisfy { NSMaxRange($0.range) <= code.utf16.count })
}
