import DatabaseCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum TreeCheckpointsFigures: String, FigureGroup {
    case separators = "tree-separators"
    case cut = "split-cut"
    case lend = "sibling-lends"

    var body: some View {
        switch self {
        case .separators: SeparatorsFigure()
        case .cut: SplitCutFigure()
        case .lend: LendFigure()
        }
    }
}

/// Uma árvore pequena para desenhar: uma página interna com as chaves e um filho a mais que elas,
/// ou uma folha com o nome dela.
indirect enum KeyTree: Equatable {
    case leaf(String)
    case interior([Int], [KeyTree])

    var leaves: Int {
        switch self {
        case .leaf: 1
        case .interior(_, let children): children.reduce(0) { $0 + $1.leaves }
        }
    }

    /// As seis folhas do exemplo do `deleteRow`: a página do meio perdeu a última célula.
    static let beforeLending = KeyTree.interior([30, 40], [
        .interior([10, 20], [.leaf("A"), .leaf("B"), .leaf("C")]),
        .interior([], [.leaf("D")]),
        .interior([50], [.leaf("E"), .leaf("F")]),
    ])
    static let afterLending = KeyTree.interior([20, 40], [
        .interior([10], [.leaf("A"), .leaf("B")]),
        .interior([30], [.leaf("C"), .leaf("D")]),
        .interior([50], [.leaf("E"), .leaf("F")]),
    ])

    fileprivate var spoken: String {
        switch self {
        case .leaf(let name): name
        case .interior(let keys, let children):
            "[" + (keys.isEmpty ? "∅" : keys.map(String.init).joined(separator: ", ")) + "]: " + children.map(\.spoken).joined(separator: "; ")
        }
    }
}

/// A árvore com cada página sobre os filhos dela. A chave fica na divisa entre os dois filhos que
/// separa, o que o `TreeLevels` não mostra, e o desenho cabe no painel em qualquer largura.
private struct KeyTreeView: View {
    let tree: KeyTree
    /// O que mudou de lugar, com a seta que vai ao lado: uma chave ou o nome de uma folha.
    var moved: [String: String] = [:]
    /// O nome escrito na página de cima.
    var rootName: String?
    @State private var width: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(maxWidth: .infinity, minHeight: 0, maxHeight: 0)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            if width > 0 {
                KeyTreeNode(tree: tree, moved: moved, name: rootName, column: width / CGFloat(tree.leaves))
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tree.spoken)
    }
}

private struct KeyTreeNode: View {
    @Environment(\.textScale) private var scale
    let tree: KeyTree
    let moved: [String: String]
    var name: String?
    /// A largura de uma folha, com o vão.
    let column: CGFloat

    var body: some View {
        switch tree {
        case .leaf(let name):
            let arrow = moved[name]
            text(name + (arrow ?? ""), color: arrow == nil ? Theme.text : Theme.warn, strong: arrow != nil)
                .modifier(PageBox(tint: arrow == nil ? PagePalette.color(.tableLeaf) : Theme.warn, column: column))
        case .interior(let keys, let children):
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(children.indices, id: \.self) { i in
                        slot(i < keys.count ? keys[i] : nil).frame(width: column * CGFloat(children[i].leaves))
                    }
                }
                .overlay { if keys.isEmpty { text("∅", color: Theme.warn, strong: true) } }
                .overlay(alignment: .leading) {
                    if let name {
                        Text(name)
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
                            .foregroundStyle(Theme.secondary)
                            .fixedSize()
                            .padding(.leading, 9)
                    }
                }
                .modifier(PageBox(tint: keys.isEmpty ? Theme.warn : PagePalette.color(.tableInterior), dashed: keys.isEmpty, column: column * CGFloat(tree.leaves)))
                HStack(alignment: .top, spacing: 0) {
                    ForEach(children.indices, id: \.self) { i in
                        VStack(spacing: 0) {
                            Rectangle().fill(Theme.tertiary).frame(width: 1.25, height: 14)
                            KeyTreeNode(tree: children[i], moved: moved, column: column)
                        }
                    }
                }
            }
        }
    }

    /// Uma célula: o filho embaixo dela e, na borda direita, a chave. O filho da direita não tem chave.
    @ViewBuilder private func slot(_ key: Int?) -> some View {
        if let key {
            let arrow = moved["\(key)"]
            HStack(spacing: 3) {
                Spacer(minLength: 0)
                text("\(key)\(arrow ?? "")", color: arrow == nil ? PagePalette.color(.tableInterior) : Theme.warn, strong: true)
                Rectangle().fill(PagePalette.color(.tableInterior).opacity(0.6)).frame(width: 1)
            }
        } else {
            Color.clear
        }
    }

    private func text(_ text: String, color: Color, strong: Bool) -> some View {
        Text(text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: strong ? .bold : .regular, design: .monospaced))
            .foregroundStyle(color)
            .fixedSize()
    }
}

private struct PageBox: ViewModifier {
    @Environment(\.textScale) private var scale
    let tint: Color
    var dashed = false
    let column: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        content
            .frame(width: column, height: 26 * scale.figureScale)
            .background { shape.fill(tint.opacity(0.13)).padding(.horizontal, 2) }
            .overlay { shape.strokeBorder(tint.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: dashed ? [3, 3] : [])).padding(.horizontal, 2) }
    }
}

/// Uma raiz de duas chaves e três folhas: que rowids moram em cada uma.
private struct SeparatorsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            FigureTitle(lang.t("Root: an interior page", "Raiz: uma página interna"), color: PagePalette.color(.tableInterior))
            HStack(alignment: .bottom, spacing: 0) {
                part(lang.t("cell 0", "célula 0"))
                part(lang.t("cell 1", "célula 1"))
                part(lang.t("right child", "filho da direita"))
            }
            KeyTreeView(tree: .interior([40, 90], [.leaf("1…40"), .leaf("41…90"), .leaf("91…130")]))
            FigureTitle(lang.t("Leaves: the rows, by rowid", "Folhas: as linhas, por rowid"), color: PagePalette.color(.tableLeaf))
        }
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
    }

    private func part(_ name: String) -> some View {
        Text(name)
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
            .foregroundStyle(Theme.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
    }
}

/// A irmã da esquerda empresta o último filho: uma chave sobe para o pai e a de lá desce.
private struct LendFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FigureTitle(lang.t("Before: the middle page has no cells", "Antes: a página do meio está sem células"))
            KeyTreeView(tree: .beforeLending, moved: ["30": "↓", "20": "↑", "C": "→"], rootName: lang.t("root", "raiz"))
            VStack(alignment: .leading, spacing: 3) {
                FigureNote(lang.t("**30** comes down from the root", "**30** desce da raiz"))
                FigureNote(lang.t("**20** goes up to take its place", "**20** sobe para o lugar dela"))
                FigureNote(lang.t("**C** goes to the middle page", "**C** vai para a página do meio"))
            }
            .padding(.vertical, 4)
            FigureTitle(lang.t("After: the left sibling lent C", "Depois: a irmã da esquerda emprestou o C"))
            KeyTreeView(tree: .afterLending, moved: ["30": "", "20": "", "C": ""], rootName: lang.t("root", "raiz"))
        }
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
    }
}

/// Onde uma folha de células iguais se divide: a esquerda termina na célula em que a soma chega à metade.
struct SplitCut {
    /// O tamanho de cada célula, já com os 2 bytes do ponteiro.
    let cell: Int
    let count: Int

    var total: Int { cell * count }
    var half: Double { Double(total) / 2 }
    var left: Int { min((1...count).first { Double($0 * cell) >= half } ?? count, count - 1) }
    var right: Int { count - left }

    static let example = SplitCut(cell: 107, count: 39)
}

private struct SplitCutFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    private let cut = SplitCut.example
    private let tint = PagePalette.cells

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                FigureTitle(lang.t("\(cut.count) cells of \(cut.cell) bytes", "\(cut.count) células de \(cut.cell) bytes"))
                FigureNote(lang.t("with the pointer; total: \(lang.number(cut.total))", "com o ponteiro; total: \(lang.number(cut.total))"))
            }
            strip
            VStack(alignment: .leading, spacing: 6) {
                sum(cut.left - 1)
                sum(cut.left)
            }
        }
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
    }

    private var strip: some View {
        VStack(spacing: 2) {
            Text(lang.t("half: ", "metade: ") + cut.half.formatted(.number.locale(lang.locale)))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold).monospacedDigit())
                .foregroundStyle(Theme.text)
            // Para em cima da barra: por cima dela, esconderia a célula que a metade corta.
            Rectangle().fill(Theme.text).frame(width: 1.5, height: 7)
            HStack(spacing: 1) {
                ForEach(1...cut.count, id: \.self) { n in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(n == cut.left ? Theme.warn : tint.opacity(n < cut.left ? 0.75 : 0.3))
                }
            }
            .frame(height: 26 * scale.figureScale)
            GeometryReader { proxy in
                let edge = proxy.size.width * CGFloat(cut.left) / CGFloat(cut.count)
                HStack(alignment: .top, spacing: 0) {
                    side(lang.t("left", "esquerda"), cut.left).frame(width: edge)
                    side(lang.t("right", "direita"), cut.right).frame(width: proxy.size.width - edge)
                }
            }
            .frame(height: 36 * scale.figureScale)
            .padding(.top, 4)
        }
        .accessibilityElement(children: .combine)
    }

    private func side(_ name: String, _ cells: Int) -> some View {
        VStack(spacing: 1) {
            Text(name).foregroundStyle(Theme.secondary)
            Text(lang.t("\(cells) cells", "\(cells) células")).fontWeight(.semibold).foregroundStyle(tint)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
        .fixedSize()
    }

    private func sum(_ n: Int) -> some View {
        let there = Double(n * cut.cell) >= cut.half
        return FlowLayout(spacing: 8) {
            Text("\(n) × \(cut.cell) = \(lang.number(n * cut.cell))")
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: there ? .bold : .regular, design: .monospaced))
                .foregroundStyle(there ? Theme.warn : Theme.text)
            FigureNote(there ? lang.t("there", "chegou") : lang.t("not yet", "ainda não"))
        }
        .accessibilityElement(children: .combine)
    }
}
