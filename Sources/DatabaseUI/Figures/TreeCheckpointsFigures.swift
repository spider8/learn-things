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

    fileprivate var spoken: String {
        switch self {
        case .leaf(let name): name
        case .interior(let keys, let children):
            "[" + keys.map(String.init).joined(separator: ", ") + "]: " + children.map(\.spoken).joined(separator: "; ")
        }
    }
}

/// A árvore com cada página sobre os filhos dela. A chave fica na divisa entre os dois filhos que
/// separa, o que o `TreeLevels` não mostra, e o desenho cabe no painel em qualquer largura.
private struct KeyTreeView: View {
    let tree: KeyTree
    @State private var width: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(maxWidth: .infinity, minHeight: 0, maxHeight: 0)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            if width > 0 {
                KeyTreeNode(tree: tree, column: width / CGFloat(tree.leaves))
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
    /// A largura de uma folha, com o vão.
    let column: CGFloat

    var body: some View {
        switch tree {
        case .leaf(let name):
            text(name, color: Theme.text, strong: false)
                .modifier(PageBox(tint: PagePalette.color(.tableLeaf), column: column))
        case .interior(let keys, let children):
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(children.indices, id: \.self) { i in
                        slot(i < keys.count ? keys[i] : nil).frame(width: column * CGFloat(children[i].leaves))
                    }
                }
                .modifier(PageBox(tint: PagePalette.color(.tableInterior), column: column * CGFloat(tree.leaves)))
                HStack(alignment: .top, spacing: 0) {
                    ForEach(children.indices, id: \.self) { i in
                        VStack(spacing: 0) {
                            Rectangle().fill(Theme.tertiary).frame(width: 1.25, height: 14)
                            KeyTreeNode(tree: children[i], column: column)
                        }
                    }
                }
            }
        }
    }

    /// Uma célula: o filho embaixo dela e, na borda direita, a chave. O filho da direita não tem chave.
    @ViewBuilder private func slot(_ key: Int?) -> some View {
        if let key {
            HStack(spacing: 3) {
                Spacer(minLength: 0)
                text("\(key)", color: PagePalette.color(.tableInterior), strong: true)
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
    let column: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        content
            .frame(width: column, height: 26 * scale.figureScale)
            .background { shape.fill(tint.opacity(0.13)).padding(.horizontal, 2) }
            .overlay { shape.strokeBorder(tint.opacity(0.6)).padding(.horizontal, 2) }
    }
}

/// Uma raiz de duas chaves e três folhas: que rowids moram em cada uma.
private struct SeparatorsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(spacing: 7) {
            FigureTitle(lang.t("Root: an interior page", "Raiz: uma página interna"), color: PagePalette.color(.tableInterior))
            HStack(alignment: .bottom, spacing: 0) {
                part(lang.t("cell 0", "célula 0"))
                part(lang.t("cell 1", "célula 1"))
                part(lang.t("right child", "filho da direita"))
            }
            KeyTreeView(tree: .interior([40, 90], [.leaf("1…40"), .leaf("41…90"), .leaf("91…130")]))
            FigureTitle(lang.t("Leaves: the rows, by rowid", "Folhas: as linhas, por rowid"), color: PagePalette.color(.tableLeaf))
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 420)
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

/// A página do meio perde a última chave, e a irmã da esquerda empresta um filho.
private struct LendFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let frames = TreeStory.lending
        let stage = TreeStaging(slot: 25, leafSlots: 1, keySlots: 2, tray: 1, numbersBelow: true, words: .init(lang))
        let size = stage.size(frames)
        FigureSteps(notes: frames.map { removalNote($0, lang) ?? start }, pace: .milliseconds(2400)) { step in
            StageView(scene: stage.scene(frames[step], in: size), size: size, spoken: TreeStaging.spoken(frames[step].tree, lang))
        }
        .frame(maxWidth: 420)
    }

    private var start: String {
        lang.t("One row per leaf, to keep the drawing small. The number above or below each page is its number in the file. Row 35 is about to leave.",
               "Uma linha por folha, para o desenho ser pequeno. O número em cima ou embaixo de cada página é o dela no arquivo. A linha 35 vai sair.")
    }
}

/// Onde uma folha cheia se divide: a esquerda termina na célula em que a soma chega à metade.
nonisolated struct SplitCut: Equatable, Sendable {
    /// O tamanho de cada célula, já com os 2 bytes do ponteiro.
    let cells: [Int]

    var total: Int { cells.reduce(0, +) }
    var half: Double { Double(total) / 2 }
    var left: Int { min((1...cells.count).first { Double(sum($0)) >= half } ?? cells.count, cells.count - 1) }
    var right: Int { cells.count - left }
    func sum(_ n: Int) -> Int { cells.prefix(n).reduce(0, +) }

    /// 39 linhas de texto de 100 letras, e a mesma folha com uma linha de 2.000 letras numa das pontas.
    enum Sample: CaseIterable, Sendable { case even, largeFirst, largeLast }
    static let letters: [Sample: [Int]] = [
        .even: Array(repeating: 100, count: 39),
        .largeFirst: [2000] + Array(repeating: 100, count: 20),
        .largeLast: Array(repeating: 100, count: 20) + [2000],
    ]

    /// Tamanho do registro, rowid, cabeçalho do registro, letras e ponteiro.
    static func cell(letters: Int) -> Int {
        let header = letters < 58 ? 2 : 3, record = header + letters
        return (record < 128 ? 1 : 2) + 1 + record + 2
    }

    static func sample(_ sample: Sample) -> SplitCut { SplitCut(cells: letters[sample]!.map(cell)) }
}

private struct SplitCutFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var sample = SplitCut.Sample.even

    private var cut: SplitCut { .sample(sample) }
    private let tint = PagePalette.cells

    var body: some View {
        VStack(spacing: 12) {
            FigurePicker(label: lang.t("Row sizes", "Tamanho das linhas"), selection: $sample, options: [
                (.even, lang.t("All equal", "Todas iguais")),
                (.largeFirst, lang.t("A large one first", "Uma grande no começo")),
                (.largeLast, lang.t("A large one last", "Uma grande no fim")),
            ])
            VStack(spacing: 2) {
                FigureTitle(title(sample))
                FigureNote(lang.t("\(lang.number(cut.total)) bytes in all, pointers included", "\(lang.number(cut.total)) bytes ao todo, com os ponteiros"), lines: .center)
            }
            strip
            VStack(alignment: .leading, spacing: 6) {
                sum(cut.left - 1)
                sum(cut.left)
            }
            FigureNote(note(sample), reserving: SplitCut.Sample.allCases.map(note), lines: .center)
        }
        .multilineTextAlignment(.center)
        .animation(.smooth(duration: 0.35), value: sample)
        .frame(maxWidth: 420)
    }

    private func title(_ sample: SplitCut.Sample) -> String {
        let cells = SplitCut.sample(sample).cells
        return sample == .even ? lang.t("\(cells.count) cells of \(cells[0]) bytes", "\(cells.count) células de \(cells[0]) bytes")
            : lang.t("20 cells of 107 bytes, 1 of \(lang.number(cells.max()!))", "20 células de 107 bytes, 1 de \(lang.number(cells.max()!))")
    }

    private func note(_ sample: SplitCut.Sample) -> String {
        switch sample {
        case .even: lang.t("With equal rows, half of the bytes is also half of the cells.", "Com linhas iguais, a metade dos bytes é também a metade das células.")
        case .largeFirst: lang.t("The large row takes nearly half of the page by itself. Cutting by count would leave the left with 3,078 of the 4,148 bytes.", "A linha grande quase enche metade da página sozinha. Cortar pelo número de células deixaria a esquerda com 3.078 dos 4.148 bytes.")
        case .largeLast: lang.t("Same rows, other order, and the cut moves: 20 cells go to the left, and the large one is alone on the right.", "As mesmas linhas noutra ordem, e o corte anda: 20 células ficam na esquerda, e a grande vai sozinha para a direita.")
        }
    }

    private var strip: some View {
        VStack(spacing: 2) {
            Text(lang.t("half: ", "metade: ") + cut.half.formatted(.number.locale(lang.locale)))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold).monospacedDigit())
                .foregroundStyle(Theme.text)
            // Para em cima da barra: por cima dela, esconderia a célula que a metade corta.
            Rectangle().fill(Theme.text).frame(width: 1.5, height: 7)
            GeometryReader { proxy in
                let unit = proxy.size.width / CGFloat(cut.total)
                HStack(spacing: 0) {
                    ForEach(cut.cells.indices, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 1)
                            .fill(i == cut.left - 1 ? Theme.warn : tint.opacity(i < cut.left - 1 ? 0.75 : 0.3))
                            .padding(.trailing, 1)
                            .frame(width: CGFloat(cut.cells[i]) * unit)
                    }
                }
            }
            .frame(height: 26 * scale.figureScale)
            GeometryReader { proxy in
                let edge = proxy.size.width * CGFloat(cut.sum(cut.left)) / CGFloat(cut.total)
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
            Text(lang.count(cells, "cell", "cells", "célula", "células")).fontWeight(.semibold).foregroundStyle(tint)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
        .fixedSize()
    }

    private func sum(_ n: Int) -> some View {
        let there = Double(cut.sum(n)) >= cut.half
        return FlowLayout(spacing: 8) {
            Text(lang.count(n, "cell", "cells", "célula", "células") + ": \(lang.number(cut.sum(n)))")
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: there ? .bold : .regular, design: .monospaced))
                .foregroundStyle(there ? Theme.warn : Theme.text)
            FigureNote(there ? lang.t("reaches it", "chega lá") : lang.t("not yet", "ainda não"))
        }
        .accessibilityElement(children: .combine)
    }
}
