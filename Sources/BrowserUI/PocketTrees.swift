import LearnCore
import LearnUI
import SwiftUI

/// O DOM da página: um elemento, com os atributos, um texto ou um comentário por linha.
struct DOMTree: View {
    let rows: [PageState.DOMRow]
    let selected: Int?
    let pick: (Int) -> Void

    var body: some View {
        TreeRows(tree: .dom, depths: rows.map(\.depth), selected: selected, pick: pick, text: { String(line(rows[$0]).characters) }) { index in
            let line = line(rows[index])
            // O que passa do limite de linhas aparece inteiro sob o ponteiro.
            Text(line).help(String(line.characters))
        }
    }

    private func line(_ row: PageState.DOMRow) -> AttributedString {
        switch row.kind {
        case "element":
            var tag = colored("<\(row.text)", TokenPalette.identifier)
            for attribute in row.attrs {
                tag += colored(" \(attribute.name)", TokenPalette.type) + colored("=", TokenPalette.punctuation)
                    + colored(attribute.value, TokenPalette.string)
            }
            return tag + colored(">", TokenPalette.identifier)
        case "comment":
            return colored("<!--\(row.text)-->", TokenPalette.comment)
        default:
            // Um nó só de espaço existe na árvore, mas quase nunca é o que se procura.
            let blank = row.text.wholeMatch(of: /"(?:\s|\\[nrtf])*"/) != nil
            return colored(row.text, blank ? Theme.secondary : Theme.text)
        }
    }

    private func colored(_ text: String, _ color: Color) -> AttributedString {
        var part = AttributedString(text)
        part.foregroundColor = color
        return part
    }
}

/// As caixas que o layout montou: o que cada uma é e, nas que têm lugar próprio, onde ela ficou.
struct BoxTree: View {
    @Environment(\.appLanguage) private var lang
    let rows: [PageState.BoxRow]
    let selected: Int?
    let pick: (Int) -> Void

    var body: some View {
        TreeRows(tree: .boxes, depths: rows.map(\.depth), selected: selected, pick: pick, text: { rows[$0].label }) { index in
            BoxLine(row: rows[index], kind: kind(rows[index].kind))
        }
    }

    private func kind(_ kind: String) -> String {
        switch kind {
        case "block": lang.t("block", "bloco")
        case "anonymous": lang.t("anonymous block", "bloco anônimo")
        case "inline": lang.t("inline", "em linha")
        case "text": lang.t("text", "texto")
        case "break": lang.t("line break", "quebra de linha")
        default: kind
        }
    }
}

private struct BoxLine: View {
    let row: PageState.BoxRow
    let kind: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            if row.kind == "text" {
                Text(row.label)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    chip
                    if row.kind != "anonymous" {
                        Text(kind).foregroundStyle(Theme.secondary).fixedSize()
                    }
                }
            }
            if let frame = row.frame {
                Text(measures(frame))
            }
        }
        .help(row.kind == "text" ? row.label : "")
        .accessibilityHint(row.kind == "text" ? kind : "")
    }

    private var chip: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let anonymous = row.kind == "anonymous"
        return Text(anonymous ? kind : row.label)
            .fontWeight(anonymous ? .regular : .semibold)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(tint.opacity(anonymous ? 0 : 0.16), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: anonymous ? [3, 3] : [])))
    }

    private var tint: Color {
        switch row.kind {
        case "block": TokenPalette.identifier
        case "inline": TokenPalette.type
        default: Theme.tertiary
        }
    }

    /// Cada medida fica inteira: uma linha estreita quebra entre elas.
    private func measures(_ frame: PageState.BoxRow.Frame) -> AttributedString {
        func faint(_ text: String) -> AttributedString {
            var part = AttributedString(text)
            part.foregroundColor = Theme.secondary
            return part
        }
        return faint("x\u{A0}") + AttributedString(frame.x) + faint("  y\u{A0}") + AttributedString(frame.y)
            + AttributedString("  \(frame.width)") + faint("\u{A0}×\u{A0}") + AttributedString(frame.height)
    }
}

/// O id de uma linha para o painel rolar até ela. Um `Int` solto se confundiria com os das outras listas.
struct TreeRowID: Hashable {
    let tree: PocketLab.Tab
    let index: Int
}

/// Nós em profundidade, um por linha, com as hastes de cada pai aos filhos. A `OutlineTree` das figuras
/// monta todas as linhas de uma vez; esta só monta as que aparecem, porque uma página tem centenas.
private struct TreeRows<Row: View>: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let tree: PocketLab.Tab
    let depths: [Int]
    let selected: Int?
    let pick: (Int) -> Void
    /// O que o menu de uma linha copia.
    let text: (Int) -> String
    @ViewBuilder let row: (Int) -> Row

    var body: some View {
        let rails = TreeRail.rails(depths)
        let s = scale.figureScale
        // O recuo encolhe numa árvore funda, para o texto nunca ficar sem lugar.
        let step = max(3, min(12 * s, 110 / CGFloat(max(rails.map(\.goesOn.count).max() ?? 0, 1))))
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(depths.indices.map { TreeRowID(tree: tree, index: $0) }, id: \.self) { id in
                let index = id.index
                let rail = rails[index]
                Button { pick(index) } label: {
                    row(index)
                        .lineLimit(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 3)
                        .padding(.leading, step * CGFloat(rail.goesOn.count))
                        .background(alignment: .leading) {
                            RailShape(rail: rail, step: step, elbow: 11 * s)
                                .stroke(Theme.tertiary.opacity(0.7), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(index == selected ? Theme.selection : .clear,
                                    in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                        .contentShape(Rectangle())
                        .accessibilityElement(children: .combine)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button(lang.t("Copy", "Copiar"), systemImage: "doc.on.doc") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(text(index), forType: .string)
                    }
                }
                .accessibilityHint(lang.t("Selects this element on the page", "Escolhe este elemento na página"))
                .accessibilityValue(lang.t("level \(depths[index] + 1)", "nível \(depths[index] + 1)"))
                .accessibilityAddTraits(index == selected ? .isSelected : [])
            }
        }
        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
        .foregroundStyle(Theme.text)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }
}

/// As hastes à esquerda de um nó: uma por nível, e se ela segue até um irmão mais abaixo.
struct TreeRail: Equatable {
    /// Uma peça com defeito pode aninhar a página inteira; daqui para baixo o recuo não cresce.
    static let deepest = 36

    let goesOn: [Bool]

    /// De baixo para cima, para cada linha não procurar o próximo irmão na árvore toda.
    static func rails(_ depths: [Int]) -> [TreeRail] {
        var open = [Bool](repeating: false, count: deepest + 1)
        var rails: [TreeRail] = []
        for depth in depths.reversed().map({ min($0, deepest) }) {
            rails.append(TreeRail(goesOn: depth == 0 ? [] : Array(open[1...depth])))
            open[depth] = true
            for level in open.indices.dropFirst(depth + 1) { open[level] = false }
        }
        return rails.reversed()
    }
}

private struct RailShape: Shape {
    let rail: TreeRail
    let step: CGFloat
    let elbow: CGFloat

    func path(in rect: CGRect) -> Path {
        Path { path in
            for (level, goesOn) in rail.goesOn.enumerated() {
                let x = (CGFloat(level) + 0.4) * step
                let last = level == rail.goesOn.count - 1
                guard goesOn || last else { continue }
                path.move(to: CGPoint(x: x, y: rect.minY))
                path.addLine(to: CGPoint(x: x, y: goesOn ? rect.maxY : elbow))
                if last {
                    path.move(to: CGPoint(x: x, y: elbow))
                    path.addLine(to: CGPoint(x: x + step * 0.4, y: elbow))
                }
            }
        }
    }
}
