import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum MarkupFigures: String, FigureGroup {
    case urlToPixel = "url-to-pixel"
    case forgivingTree = "forgiving-tree"

    var body: some View {
        switch self {
        case .urlToPixel: PipelineFigure()
        case .forgivingTree: ForgivingTreeFigure()
        }
    }
}

/// The page with a stray `</p>` and its tree, in the format of the piece tests.
struct ForgivenPage {
    let html: String
    let tree: [String]

    init(_ lang: AppLanguage) {
        let one = lang.t("one", "um"), two = lang.t("two", "dois")
        html = "<p>\(one)<div>\(two)</div></p>"
        tree = ["<html>", "  <head>", "  <body>", "    <p>", "      \"\(one)\"", "    <div>", "      \"\(two)\"", "    <p>"]
    }
}

/// What was written and the tree that came out, with the reason for each node nobody wrote.
private struct ForgivingTreeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let page = ForgivenPage(lang)
        VStack(spacing: 14) {
            source(page.html)
            FigureArrow(symbol: "arrow.down")
            OutlineTree(page.tree.enumerated().map { index, line in
                let title = line.trimmingCharacters(in: .whitespaces)
                return OutlineNode(index, depth: (line.count - title.count) / 2, title, note: note(index), tint: tint(index, title))
            })
        }
    }

    private func source(_ html: String) -> some View {
        let end = "</p>"
        return Text("\(Text(html.dropLast(end.count)))\(Text(end).foregroundStyle(TokenPalette.op))")
            .foregroundStyle(Theme.text)
            .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .fixedSize()
    }

    private func note(_ index: Int) -> String? {
        switch index {
        case 0...2: lang.t("implied", "implícito")
        case 5: lang.t("closed the `<p>`: they are siblings", "fechou o `<p>`: são irmãos")
        case 7: lang.t("empty, made by the `</p>` at the end", "vazio, criado pelo `</p>` do fim")
        default: nil
        }
    }

    private func tint(_ index: Int, _ title: String) -> Color? {
        switch index {
        case 0...2: nil
        case 7: TokenPalette.op
        default: title.hasPrefix("\"") ? TokenPalette.string : TokenPalette.identifier
        }
    }
}
