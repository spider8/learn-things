import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// The figures of the two HTML machines: the tokenizer and the tree builder.
enum MachineFigures: String, FigureGroup {
    case tokenizerStates = "tokenizer-states"
    case stackAndMode = "stack-and-mode"
    case strictOrForgiving = "strict-or-forgiving"

    var body: some View {
        switch self {
        case .tokenizerStates: TokenizerFigure()
        case .stackAndMode: StackFigure()
        case .strictOrForgiving: StrictFigure()
        }
    }
}

/// The same list with an error, read as XML and as HTML. The XML side is what WebKit shows: the
/// error box on top, and the page up to the error. The test checks against `XMLParser` and the
/// engine.
nonisolated enum StrictPages {
    enum Mistake: CaseIterable, Sendable { case none, unclosed, ampersand, bare }

    static func html(_ mistake: Mistake, _ lang: AppLanguage) -> [String] {
        let bread = lang.t("bread", "pão"), milk = lang.t("milk", "leite")
        return switch mistake {
        case .none: ["<ul>", "<li>", bread, "</li>", "<li>", milk, "</li>", "</ul>"]
        case .unclosed: ["<ul>", "<li>", bread, "<li>", milk, "</ul>"]
        case .ampersand: ["<ul>", "<li>", bread + " & " + milk, "</li>", "</ul>"]
        case .bare: ["<ul>", "<li>", bread, "</li>", "<li class=a>", milk, "</li>", "</ul>"]
        }
    }

    /// The piece at which the XML reader stops.
    static func stop(_ mistake: Mistake) -> Int? {
        switch mistake {
        case .none: nil
        case .unclosed: 5
        case .ampersand: 2
        case .bare: 4
        }
    }

    /// The items WebKit leaves on the page read as XML: the text of the node where it stopped is lost.
    static func xmlItems(_ mistake: Mistake, _ lang: AppLanguage) -> [String] {
        let bread = lang.t("bread", "pão"), milk = lang.t("milk", "leite")
        return switch mistake {
        case .none: [bread, milk]
        case .unclosed: [bread, ""]
        case .ampersand: [""]
        case .bare: [bread]
        }
    }

    static func htmlItems(_ mistake: Mistake, _ lang: AppLanguage) -> [String] {
        let bread = lang.t("bread", "pão"), milk = lang.t("milk", "leite")
        return mistake == .ampersand ? [bread + " & " + milk] : [bread, milk]
    }
}

private struct StrictFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var mistake = StrictPages.Mistake.unclosed

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Mistake", "Erro"), selection: $mistake, options: [
                (.none, lang.t("none", "nenhum")),
                (.unclosed, lang.t("missing </li>", "falta </li>")),
                (.ampersand, lang.t("loose &", "& solto")),
                (.bare, lang.t("no quotes", "sem aspas")),
            ])
            TileGrid(minimum: 270) {
                tile(lang.t("Read as XML", "Lida como XML"), xml: true)
                tile(lang.t("Read as HTML", "Lida como HTML"), xml: false)
            }
        }
        .motionSafeAnimation(.snappy(duration: 0.3), value: mistake)
    }

    private func tile(_ title: String, xml: Bool) -> some View {
        let stop = xml ? StrictPages.stop(mistake) : nil
        let pieces = StrictPages.html(mistake, lang)
        return FigureTile {
            VStack(alignment: .leading, spacing: 12) {
                FigureTitle(title)
                FlowLayout(spacing: 4) {
                    ForEach(pieces.indices, id: \.self) { i in
                        let failed = i == stop
                        CodeChip(pieces[i], tint: failed ? Theme.fail : pieces[i].hasPrefix("<") ? EngineInk.html : TokenPalette.string,
                                 lit: stop.map { i <= $0 } ?? true, strong: failed)
                            .opacity(stop.map { i > $0 } ?? false ? 0.45 : 1)
                    }
                }
                .frame(minHeight: 56 * scale.figureScale, alignment: .top)
                HStack(spacing: 6) {
                    Image(systemName: stop == nil ? "checkmark.circle.fill" : "xmark.octagon.fill").accessibilityRemoveTraits(.isSelected).foregroundStyle(stop == nil ? Theme.pass : Theme.fail)
                    FigureNote(stop.map { _ in reason } ?? lang.t("Read to the end.", "Lida até o fim."), color: Theme.text,
                               reserving: StrictPages.Mistake.allCases.map { complaint($0) })
                }
                page(xml: xml)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var reason: String { complaint(mistake) }

    private func complaint(_ mistake: StrictPages.Mistake) -> String {
        switch mistake {
        case .none: ""
        case .unclosed: lang.t("Stops: `</ul>` arrived with an `li` still open.", "Para: veio `</ul>` com um `li` ainda aberto.")
        case .ampersand: lang.t("Stops: `&` starts a name, and none came.", "Para: o `&` começa um nome, e não veio nenhum.")
        case .bare: lang.t("Stops: an attribute value must be in quotes.", "Para: o valor de um atributo tem de vir entre aspas.")
        }
    }

    /// The page as the browser paints it, in its paper color.
    private func page(xml: Bool) -> some View {
        let s = scale.figureScale
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let failed = xml && mistake != .none
        let items = xml ? StrictPages.xmlItems(mistake, lang) : StrictPages.htmlItems(mistake, lang)
        return VStack(alignment: .leading, spacing: 5) {
            if failed {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "This page contains the following errors:").fontWeight(.semibold)
                    Text(verbatim: "Below is a rendering of the page up to the first error.")
                }
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(.black)
                .fixedSize(horizontal: false, vertical: true)
                .padding(7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(hex: 0xFFDDDD))
                .border(Color(hex: 0xCC7777))
            }
            ForEach(items.indices, id: \.self) { i in
                HStack(spacing: 7) {
                    Circle().fill(.black).frame(width: 5 * s, height: 5 * s)
                    Text(items[i].isEmpty ? " " : items[i])
                        .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, design: .serif))
                        .foregroundStyle(.black)
                }
                .padding(.leading, 12)
            }
        }
        .padding(9)
        .frame(maxWidth: .infinity, minHeight: 118 * s, alignment: .topLeading)
        .background(.white, in: shape)
        .overlay(shape.strokeBorder(Theme.tertiary.opacity(0.5)))
    }
}
