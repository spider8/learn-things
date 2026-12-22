import AppKit
import CodeCore
import LearnCore
import LearnUI
import SwiftUI

/// Uma saída monoespaçada, até onde a tela aguenta (`OutputHead`). O que não aparece continua ao
/// alcance: o rodapé diz quanto falta e copia a saída inteira.
struct OutputText: View {
    @Environment(\.textScale) private var scale
    let text: String
    let color: Color
    let size: OutputHead.Size

    var body: some View {
        let head = OutputHead(text, size: size)
        VStack(alignment: .leading, spacing: 6) {
            Text(head.text)
                .font(.system(size: max(12.5 * scale, Theme.minimumSize), design: .monospaced))
                .foregroundStyle(color)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            OutputRest(head: head, size: size, output: text)
        }
    }
}

/// O rodapé de uma saída cortada.
struct OutputRest: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let head: OutputHead
    let size: OutputHead.Size
    let output: String

    var body: some View {
        if head.clipped {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(rest).foregroundStyle(Theme.secondary)
                if size != .endless {
                    Button(lang.t("Copy All", "Copiar tudo")) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(output, forType: .string)
                    }
                    .buttonStyle(.link)
                }
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
        }
    }

    private var rest: String {
        if size == .endless { return lang.t("… and it kept printing", "… e continuou imprimindo") }
        let hidden = head.hiddenLines
        if hidden == 0 { return lang.t("… and the rest of this line", "… e o resto desta linha") }
        return lang.t("… and \(hidden) more \(hidden == 1 ? "line" : "lines") (\(head.lineCount) in all)",
                      "… e mais \(hidden) \(hidden == 1 ? "linha" : "linhas") (\(head.lineCount) ao todo)")
    }
}
