import Foundation
import LearnCore
import PieceCore
import Testing
@testable import BrowserUI

@Test func letterPairsComeFromTheFont() async throws {
    struct Font: Decodable, Sendable { let upem: Int; let advances: [[Int]]; let kerning: [Int]; let ligatures: [Int?]; let widths: [Double] }
    let font = try await pageEngine("""
        const f = FONT_FACES['Times|normal|normal'], pairs = \(jsJSON(LetterPair.all.map(\.text)));
        return { upem: f.upem, advances: pairs.map(p => [...p].map(c => f.advances[c])), kerning: pairs.map(p => f.kerning[p] ?? 0),
          ligatures: pairs.map(p => f.ligatures[p] ?? null), widths: pairs.map(p => measureText(p, { family: 'Times', size: 16, weight: 400, style: 'normal' })) };
        """, as: Font.self)
    #expect(font.upem == LetterPair.upem)
    #expect(font.advances == LetterPair.all.map(\.advances) && font.kerning == LetterPair.all.map(\.kerning) && font.ligatures == LetterPair.all.map(\.ligature))
    #expect(font.widths == LetterPair.all.map { LetterPair.pixels($0.units(adjusted: true), 16) })
}

@Test func greedyFigureBreaksLikeTheEngine() async throws {
    let texts: [(MeasuredText, [Double])] = AppLanguage.allCases.map { (.paragraph($0), Array(stride(from: 140, through: 320, by: 3))) }
        + [(.hanging, Array(stride(from: 36, through: 72, by: 0.125)))]
    for (text, widths) in texts {
        let whole = text.words.map(\.text).joined(separator: " ")
        let lines = try await pageEngine("""
            const run = { text: \(PieceRunner.jsString(whole)), box: null, font: { family: 'Times', size: 16, weight: 400, style: 'normal' } };
            return \(jsJSON(widths)).map(w => P.breakLines([run], w).map(l => [l.items.length, l.width]));
            """, as: [[[Double]]].self)
        for (width, real) in zip(widths, lines) {
            #expect(text.greedy(width).map { [Double($0.range.count), $0.width] } == real, "\(whole.prefix(8)) \(width)")
        }
    }
}

/// O melhor conjunto, contra todas as divisões possíveis de um trecho do parágrafo.
@Test(arguments: AppLanguage.allCases)
func bestLinesAreTheCheapest(lang: AppLanguage) {
    let whole = MeasuredText.paragraph(lang)
    let text = MeasuredText(whole.words.prefix(13).map(\.text).joined(separator: " "), whole.words.prefix(13).map(\.width))
    func cheapest(from start: Int, _ limit: Double) -> Double {
        if start == text.words.count { return 0 }
        return (start + 1...text.words.count).map { end -> Double in
            let last = end == text.words.count
            let width = text.words[start..<end].reduce(0) { $0 + $1.width } - (last ? 0 : MeasuredText.space)
            if end > start + 1, width > limit { return .infinity }
            return (last ? 0 : pow(max(limit - width, 0), 2)) + cheapest(from: end, limit)
        }.min()!
    }
    for limit in stride(from: 140.0, through: 240, by: 7) {
        #expect(abs(MeasuredText.price(text.best(limit), limit) - cheapest(from: 0, limit)) < 1e-6, "\(limit)")
    }
    // Os números do texto e da largura inicial da figura.
    let width = lang == .pt ? 202.0 : 223
    let prices = [whole.greedy(width), whole.best(width)].map { Int(MeasuredText.price($0, width).rounded()) }
    #expect(prices == (lang == .pt ? [3292, 2089] : [2050, 898]))
}

@Test func lineAnatomyFigureMatchesTheEngine() async throws {
    let cases = AppLanguage.allCases.flatMap { lang in
        LineAnatomy.Height.allCases.flatMap { height in stride(from: 8.0, through: 40, by: 4).map { LineAnatomy(lang, height: height, middle: $0) } }
    }
    let html = cases.map { "<div style=\"line-height: \($0.css)\">\($0.texts[0]) <span style=\"font-size: \($0.middle)px\">\($0.texts[1])</span> <span style=\"font-size: 11px\">\($0.texts[2])</span></div>" }
    let lines = try await pageEngine("""
        return \(jsJSON(html)).map(h => { const l = blocks(page(h, 800).root).at(-1).lines[0];
          const words = l.fragments.filter(f => f.text.trim()); return [l.height, l.baseline - l.y, ...words.map(f => f.x - l.x)]; });
        """, as: [[Double]].self)
    for (line, real) in zip(cases, lines) {
        // O WebKit faz estas contas em float de 32 bits.
        let drawn = [line.total, line.above] + line.pieces.map(\.x)
        #expect(zip(drawn, real).allSatisfy { abs($0 - $1) < 1e-4 }, "\(line.css) \(line.middle): \(drawn) \(real)")
    }
}
