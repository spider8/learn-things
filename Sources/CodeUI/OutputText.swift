import AppKit
import CodeCore
import LearnCore
import LearnUI
import SwiftUI

/// A monospaced output, as much as the screen can take (`OutputHead`). What doesn't show is still
/// within reach: the footer says how much is missing and copies the whole output.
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
            if let tail = head.tail {
                if head.hiddenLines > 0 { OutputGap(lines: head.hiddenLines) }
                Text(tail)
                    .font(.system(size: max(12.5 * scale, Theme.minimumSize), design: .monospaced))
                    .foregroundStyle(color)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            OutputRest(head: head, size: size, output: text)
        }
    }
}

/// The middle of an interrupted output, between its start and its end.
private struct OutputGap: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let lines: Int

    var body: some View {
        Text(lines == 1 ? lang.t("… 1 line …", "… 1 linha …") : lang.t("… \(lines) lines …", "… \(lines) linhas …"))
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
            .foregroundStyle(Theme.secondary)
    }
}

/// The footer of a truncated output.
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
