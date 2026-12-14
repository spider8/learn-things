import Foundation
import Testing
@testable import LearnCore

private func kinds(_ spans: [HighlightSpan], in text: String) -> [String: HighlightKind] {
    var out: [String: HighlightKind] = [:]
    for s in spans { out[(text as NSString).substring(with: s.range)] = s.kind }
    return out
}

@Test func typeScriptHighlighting() {
    let code = "let s: Scanner; // cursor\nfunction parse(src: string) { return s.expect(/[0-9]+/, 'dígito'); }"
    let k = kinds(TypeScriptHighlighter.highlight(code), in: code)
    #expect(k["let"] == .keyword)
    #expect(k["Scanner"] == .type)
    #expect(k["// cursor"] == .comment)
    #expect(k["parse"] == .function)
    #expect(k["string"] == .type)
    #expect(k["/[0-9]+/"] == .regex)
    #expect(k["'dígito'"] == .string)
}

@Test func divisionIsNotARegex() {
    let code = "const x = a / b / c;"
    #expect(!TypeScriptHighlighter.highlight(code).contains { $0.kind == .regex })
}
