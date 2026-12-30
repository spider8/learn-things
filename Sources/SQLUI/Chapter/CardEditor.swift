import AppKit
import LearnCore
import SQLCore
import LearnUI
import SwiftUI

/// O editor de um cartão do capítulo (exemplo ou exercício). Mostra o código inteiro, contando as
/// linhas que quebram na largura que tem. O código como veio no guia aparece sempre inteiro; só o que
/// o aluno acrescenta rola por dentro, quando passa de boa parte da altura da tela.
struct CardEditor: View {
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    @AppStorage(SettingsKey.vimMode) private var vimMode = false
    @Binding var text: String
    /// O código como veio no guia: é ele que pede largura, para o cartão não mudar enquanto se digita.
    let original: String
    var language = EditorLanguage.sql
    var marks: [LineMark] = []
    var revealLine: LineReveal?
    var fontSize: CGFloat = 13
    var minimumLines = 3
    /// Linhas vazias no fim, para continuar a escrever.
    var spareLines = 0
    let onRun: () -> Void
    @State private var width: CGFloat = 0

    /// A margem de números, o respiro do texto e a folga da barra de rolagem.
    private static let chrome: CGFloat = 72

    var body: some View {
        let font = EditorPalette.font(fontSize * scale)
        let advance = ("0" as NSString).size(withAttributes: [.font: font]).width
        CodeEditor(text: $text, language: language, palette: CodePalette.editor, marks: marks, revealLine: revealLine,
                   fontSize: fontSize, sharesPage: true, onRun: onRun)
            .frame(height: height(font: font, advance: advance))
            .frame(idealWidth: idealWidth(advance: advance), maxWidth: .infinity)
            .editorFrame()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func idealWidth(advance: CGFloat) -> CGFloat {
        let longest = original.split(separator: "\n").map(\.count).max() ?? 0
        return (CGFloat(longest) * advance).rounded(.up) + Self.chrome
    }

    private func height(font: NSFont, advance: CGFloat) -> CGFloat {
        let perLine = width > 0 ? max(Int((width - Self.chrome) / advance), 20) : Int.max
        func rows(_ code: String) -> Int {
            code.split(separator: "\n", omittingEmptySubsequences: false)
                .reduce(spareLines) { $0 + CodeWrap.rows(of: $1, width: perLine) }
        }
        let lines = rows(text)
        let line = Self.lineHeight(font)
        let limit = max(pane.height(0.6, atLeast: 18 * line), CGFloat(rows(original)) * line)
        let vimBar = vimMode ? CodeEditor.vimBarHeight(fontSize: fontSize * scale) : 0
        return min(CGFloat(max(lines, minimumLines)) * line, limit) + 26 + vimBar
    }

    private static var lineHeights: [CGFloat: CGFloat] = [:]

    private static func lineHeight(_ font: NSFont) -> CGFloat {
        if let hit = lineHeights[font.pointSize] { return hit }
        let height = NSLayoutManager().defaultLineHeight(for: font)
        lineHeights[font.pointSize] = height
        return height
    }
}
