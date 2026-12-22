import AppKit
import SwiftUI
import Testing
@testable import LearnUI

/// Código que não cabe na largura do editor.
@MainActor
struct WrappedCodeTests {
    private struct Card: View {
        let code: String
        var body: some View {
            CodeEditor(text: .constant(code), language: EditorBench.language, palette: EditorBench.palette, editable: false)
                .frame(width: 300, height: 400)
        }
    }

    /// Onde começa cada linha desenhada, e o texto dela.
    private func fragments(_ code: String) throws -> [(x: CGFloat, text: String)] {
        let editor = try #require(EditorBench(Card(code: code)).editors.first)
        let layout = try #require(editor.layoutManager), container = try #require(editor.textContainer)
        var result: [(CGFloat, String)] = []
        layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(for: container)) { _, _, _, glyphs, _ in
            let text = (code as NSString).substring(with: layout.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil))
            result.append((layout.location(forGlyphAt: glyphs.location).x, text))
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
}
