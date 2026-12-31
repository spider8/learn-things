import AppKit
import LearnCore
import SwiftUI
import Testing
@testable import LearnUI

/// Code that doesn't fit the editor's width.
@MainActor
struct WrappedCodeTests {
    private struct Card: View {
        let code: String
        var size: CGFloat = 13
        var body: some View {
            CodeEditor(text: .constant(code), language: EditorBench.language, palette: EditorBench.palette, fontSize: size, editable: false)
                .frame(width: 300, height: 400)
        }
    }

    /// Where each drawn line starts, not counting its spaces, and the text.
    private func fragments(_ code: String, size: CGFloat = 13) throws -> [(x: CGFloat, text: String)] {
        let editor = try #require(EditorBench(Card(code: code, size: size)).editors.first)
        let layout = try #require(editor.layoutManager), container = try #require(editor.textContainer)
        var result: [(CGFloat, String)] = []
        layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(for: container)) { _, _, _, glyphs, _ in
            let range = layout.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
            let text = (code as NSString).substring(with: range)
            let ink = range.location + text.prefix { $0 == " " || $0 == "\t" }.utf16.count
            result.append((layout.location(forGlyphAt: layout.glyphIndexForCharacter(at: min(ink, NSMaxRange(range) - 1))).x, text))
        }
        return result
    }

    @Test func aContinuacaoFicaDepoisDoRecuo() throws {
        let lines = try fragments("    SELECT nome, preco, estoque, categoria_id, criado_em, ativo FROM produtos")
        #expect(lines.count > 1)
        #expect(lines.dropFirst().allSatisfy { $0.x > 4 * 7 })
    }

    @Test func umaPalavraLongaNaoDeixaALinhaNumeradaEmBranco() throws {
        let lines = try fragments("        pg_column_size(jsonb_build_object('uma_chave_bem_comprida_mesmo'))")
        #expect(lines.first?.text.contains("pg_column") == true)
    }

    /// The editor of a card with text at the largest size: 20-odd letters per line.
    @Test(arguments: [
        "count=0\nfor file in *; do\n  if [[ -f $file ]]; then\n    found[${#found[@]}]=$file\n  fi\ndone",
        "fn main() {\n    for item in items {\n        if item.price > limit {\n            println!(\"{}\", item.name);\n        }\n    }\n}",
        "func main() {\n\tfor _, name := range names {\n\t\tif len(name) > longest {\n\t\t\tfmt.Println(name, longest)\n\t\t}\n\t}\n}",
    ]) func nenhumaPalavraSeParte(_ code: String) throws {
        let lines = try fragments(code, size: 19.5)
        #expect(lines.count > code.split(separator: "\n").count)
        for (line, next) in zip(lines, lines.dropFirst()) {
            guard let last = line.text.last, let first = next.text.first else { continue }
            #expect(!(isWord(last) && isWord(first)), "\(line.text)|\(next.text)")
        }
    }

    /// With the indent shrunk, each line is still to the right of the one that contains it, and the
    /// continuation to the right of its own line.
    @Test func oRecuoEncolheSemPerderAOrdem() throws {
        let code = (0..<7).map { String(repeating: "  ", count: $0) + "if value\($0) > limit\($0) && other\($0) {" }.joined(separator: "\n")
        let lines = try fragments(code, size: 19.5)
        var level = -CGFloat.infinity, start = true
        for line in lines {
            if start {
                #expect(line.x > level, "\(line.text)")
                level = line.x
            } else {
                #expect(line.x > level, "\(line.text)")
            }
            #expect(line.x < 150, "\(line.text)")
            start = line.text.hasSuffix("\n")
        }
    }

    @Test func aQuebraENumEspacoOuNumSimbolo() {
        func pieces(_ line: String, _ width: Int) -> [String] {
            let text = line as NSString
            var parts: [String] = [], start = 0
            while start + width < text.length {
                let end = CodeWrap.breakPoint(in: text, from: start, overflow: start + width)
                parts.append(text.substring(with: NSRange(location: start, length: end - start)))
                start = end
            }
            return parts + [text.substring(from: start)]
        }
        #expect(pieces("total = first + second", 18) == ["total = first + ", "second"])
        #expect(pieces("found[${#found[@]}]=$file", 22) == ["found[${#found[@]}]=", "$file"])
        #expect(pieces("items.iter().map(first)", 15) == ["items.iter()", ".map(first)"])
        #expect(pieces("price=1234567.25", 14) == ["price=", "1234567.25"])
        #expect(pieces(String(repeating: "x", count: 25), 10).map(\.count) == [10, 10, 5])
        // With no space or symbol after the indent, the word splits: the numbered line isn't left blank.
        #expect(pieces("    abcdefghijkl", 10) == ["    abcdef", "ghijkl"])
    }

    private func isWord(_ letter: Character) -> Bool { letter.isLetter || letter.isNumber || letter == "_" }
}
