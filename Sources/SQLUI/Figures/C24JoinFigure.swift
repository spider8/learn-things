import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// O preço de cada caminho em páginas, conforme o lado de fora cresce. O passo a passo dos algoritmos é a figura do
/// capítulo 5.
struct JoinPagesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var stop = 2

    var body: some View {
        let now = JoinPages.measured[stop], notes = JoinPages.measured.indices.map(note)
        VStack(spacing: 16) {
            StopSlider(name: lang.t("Customers on the outer side", "Clientes do lado de fora"), value: Numbers.integer(now.clients, language: lang), stop: $stop, count: JoinPages.measured.count)
            VStack(spacing: 12) {
                ForEach(JoinPages.Way.allCases, id: \.self) { way in bar(way, now) }
                FigureNote(lang.t("Pages touched. The ruler is logarithmic: each mark is 10 times the one before it.", "Páginas tocadas. A régua é logarítmica: cada marca vale 10 vezes a anterior."), lines: .center)
            }
            .frame(maxWidth: 560)
            .animation(still ? nil : .smooth(duration: 0.35), value: stop)
            FigureNote(notes[stop], color: Theme.text, reserving: notes, lines: .center).frame(maxWidth: 560)
        }
    }

    private func name(_ way: JoinPages.Way) -> String {
        switch way {
        case .index: lang.t("Nested Loop + index", "Nested Loop + índice")
        case .hash: "Hash Join"
        case .merge: "Merge Join"
        }
    }

    private func bar(_ way: JoinPages.Way, _ now: JoinPages) -> some View {
        let pages = now.pages(way), chosen = now.chosen == way
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .lastTextBaseline, spacing: 10) {
                FlowLayout(spacing: 6) {
                    FigureTitle(name(way), color: chosen ? Theme.pass : Theme.text)
                    if chosen {
                        Text(lang.t("the planner's choice", "o planner escolhe"))
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold))
                            .foregroundStyle(Theme.pass)
                            .padding(.horizontal, 6).padding(.vertical, 1.5)
                            .background(Theme.pass.opacity(0.14), in: Capsule())
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: Numbers.integer(pages, language: lang))
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                    .contentTransition(.numericText())
                    .fixedSize()
            }
            GeometryReader { proxy in
                let unit = proxy.size.width / 5.3
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Theme.fill)
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill((chosen ? Theme.pass : TokenPalette.identifier).opacity(chosen ? 0.75 : 0.45))
                        .frame(width: unit * log10(CGFloat(pages)))
                    ForEach(1..<6, id: \.self) { i in
                        Rectangle().fill(Theme.panel).frame(width: 1.5).offset(x: unit * CGFloat(i))
                    }
                }
            }
            .frame(height: 14 * scale.figureScale)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name(way))
        .accessibilityValue(lang.t("\(pages) pages", "\(pages) páginas") + (chosen ? lang.t(", the planner's choice", ", o planner escolhe") : ""))
    }

    private func note(_ i: Int) -> String {
        let now = JoinPages.measured[i], clients = Numbers.integer(now.clients, language: lang)
        switch now.clients {
        case 1: return lang.t("One customer: two searches down an index and a few pages. The Hash Join has to read all 1,274 pages of `ord` to find 12 orders.",
                              "Um cliente: a descida do índice e algumas páginas. O Hash Join tem de ler as 1.274 páginas de `ord` para achar 12 pedidos.")
        case 11: return lang.t("120 orders in 116 different pages: nearly every order costs a page, on top of the way down the index.",
                               "120 pedidos em 116 páginas diferentes: quase cada pedido custa uma página, fora a descida do índice.")
        case 100: return lang.t("Here the three meet. The 1,096 orders are spread over 749 pages, and with the searches in the index the bill is the same as reading the whole table.",
                                "Aqui os três se encontram. Os 1.096 pedidos estão espalhados por 749 páginas, e com as buscas no índice a conta dá o mesmo que ler a tabela inteira.")
        case 500: return lang.t("The Hash Join didn't move: it reads each table once, whatever comes from outside. The other two touch 1,256 of the 1,274 pages, and return to the same one again and again.",
                                "O Hash Join não saiu do lugar: lê cada tabela uma vez, venha o que vier de fora. Os outros dois tocam 1.256 das 1.274 páginas, e voltam à mesma várias vezes.")
        default: return lang.t("With \(clients) customers, the index path touches \(now.index / now.hash) times as many pages. In memory each one is cheap; on disk, each one may be a read.",
                               "Com \(clients) clientes, o caminho do índice toca \(now.index / now.hash) vezes mais páginas. Na memória cada uma sai barata; no disco, cada uma pode ser uma leitura.")
        }
    }
}
