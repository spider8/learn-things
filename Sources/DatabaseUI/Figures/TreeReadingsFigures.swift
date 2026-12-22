import DatabaseCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum TreeReadingsFigures: String, FigureGroup {
    case tableTree = "table-tree"
    case treeReach = "tree-reach"
    case indexEntries = "index-entries"
    case indexTree = "index-tree"

    var body: some View {
        switch self {
        case .tableTree: TableTreeFigure()
        case .treeReach: TreeReachFigure()
        case .indexEntries: IndexEntriesFigure()
        case .indexTree: IndexTreeFigure()
        }
    }

    /// Uma página interna: a chave i é o maior rowid do filho i, e o último filho fica com o resto.
    struct Interior {
        let keys: [Int]
        let children: [Int]
    }

    static let tableRoot = 2
    static let interiors = [
        2: Interior(keys: [4000, 8000], children: [3, 4, 5]),
        3: Interior(keys: [1300, 2700], children: [6, 7, 8]),
        4: Interior(keys: [5300, 6600], children: [9, 10, 11]),
        5: Interior(keys: [9300], children: [12, 13]),
    ]

    /// As páginas que uma busca lê, da raiz à folha.
    static func path(to rowid: Int, from root: Int, in interiors: [Int: Interior]) -> [Int] {
        guard let page = interiors[root] else { return [root] }
        let slot = page.keys.firstIndex { rowid <= $0 } ?? page.keys.count
        return [root] + path(to: rowid, from: page.children[slot], in: interiors)
    }

    /// As linhas ao alcance de uma árvore, com 400 filhos por página interna e 40 linhas por folha.
    static func reach(levels: Int) -> Int {
        (1..<levels).reduce(40) { rows, _ in rows * 400 }
    }

    struct Entry: Hashable {
        let name: String?
        let rowid: Int

        var value: String { name.map { "'\($0)'" } ?? "NULL" }
        var key: String { "[\(value), \(rowid)]" }
    }

    static let entries = [
        Entry(name: nil, rowid: 40), Entry(name: "ana", rowid: 7), Entry(name: "ana", rowid: 31),
        Entry(name: "bia", rowid: 2), Entry(name: "caio", rowid: 18),
    ]

    static let indexPages: [(page: Int, kind: PageKind, entries: [Entry])] = [
        (5, .indexLeaf, [Entry(name: "ana", rowid: 7), Entry(name: "ana", rowid: 31), Entry(name: "bia", rowid: 2)]),
        (3, .indexInterior, [Entry(name: "caio", rowid: 18)]),
        (6, .indexLeaf, [Entry(name: "dora", rowid: 5), Entry(name: "eva", rowid: 11)]),
    ]
}

/// O que quer dizer a cor de cada página.
private struct PageLegend: View {
    let items: [(kind: PageKind, text: String)]

    var body: some View {
        FlowLayout(spacing: 14) {
            ForEach(items, id: \.kind) { item in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    PageGlyph(kind: item.kind, height: 12)
                    FigureNote(item.text)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct PageGlyph: View {
    @Environment(\.textScale) private var scale
    let kind: PageKind
    var height: CGFloat = 18

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 2.5, style: .continuous)
        let tint = PagePalette.color(kind)
        shape.fill(tint.opacity(0.3))
            .overlay(shape.strokeBorder(tint, lineWidth: 1.25))
            .frame(width: height * 0.78 * scale.figureScale, height: height * scale.figureScale)
            .accessibilityHidden(true)
    }
}

/// A árvore da tabela, com o caminho de uma busca aceso.
private struct TableTreeFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var rowid = 5000
    private static let rowids = [1000, 2700, 5000, 9500]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                FigureTitle(lang.t("Find rowid", "Achar o rowid"))
                FigurePicker(label: lang.t("Rowid to find", "Rowid procurado"), selection: $rowid, options: Self.rowids.map { ($0, String($0)) })
            }
            TreeLevels(levels: levels, highlighted: Set(path(rowid)))
                .frame(maxWidth: .infinity, alignment: .leading)
            FigureNote(steps(rowid), color: Theme.text, reserving: Self.rowids.map(steps))
            PageLegend(items: [
                (.tableInterior, lang.t("interior page: its number and its keys", "página interna: o número dela e as chaves")),
                (.tableLeaf, lang.t("leaf: its number and how far its rowids go", "folha: o número dela e até que rowid ela vai")),
            ])
        }
    }

    private func path(_ rowid: Int) -> [Int] {
        TreeReadingsFigures.path(to: rowid, from: TreeReadingsFigures.tableRoot, in: TreeReadingsFigures.interiors)
    }

    private var levels: [[TreeBox]] {
        var out: [[TreeBox]] = []
        var level: [(page: Int, parent: Int?, label: String)] = [(TreeReadingsFigures.tableRoot, nil, "")]
        while !level.isEmpty {
            out.append(level.map { item in
                let keys = TreeReadingsFigures.interiors[item.page]?.keys.map(String.init).joined(separator: " | ")
                var box = TreeBox(page: item.page, kind: keys == nil ? .tableLeaf : .tableInterior, keys: [keys ?? item.label], elided: false)
                box.parent = item.parent
                return box
            })
            level = level.flatMap { item -> [(page: Int, parent: Int?, label: String)] in
                guard let node = TreeReadingsFigures.interiors[item.page] else { return [] }
                return node.children.enumerated().map { slot, child in
                    // Depois da última chave vale o limite que veio de cima; na ponta da árvore não há limite.
                    let label = slot < node.keys.count ? "≤ \(node.keys[slot])" : item.label.hasPrefix("≤") ? item.label : "> \(node.keys[slot - 1])"
                    return (child, item.page, label)
                }
            }
        }
        return out
    }

    private func steps(_ rowid: Int) -> String {
        let pages = path(rowid)
        let hops = zip(pages, pages.dropFirst()).compactMap { page, child -> String? in
            guard let keys = TreeReadingsFigures.interiors[page]?.keys else { return nil }
            let below = keys.last { $0 < rowid }.map { "\($0) < " } ?? ""
            let reason = below + "\(rowid)" + (keys.first { rowid <= $0 }.map { " ≤ \($0)" } ?? "")
            return lang.t("on page \(page), \(reason), so go to page **\(child)**", "na página \(page), \(reason), então vá à página **\(child)**")
        }
        let text = hops.joined(separator: "; ")
        return text.prefix(1).uppercased() + text.dropFirst()
            + lang.t(". \(pages.count) pages read on the way down, out of 12.", ". \(pages.count) páginas lidas na descida, de 12.")
    }
}

/// O que uma busca lê ao lado do que ela alcança, para uma árvore de um a quatro níveis.
private struct TreeReachFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FlexTable(
                header: [
                    label(lang.t("Levels", "Níveis"), title: true),
                    label(lang.t("One lookup reads", "Uma busca lê"), title: true),
                    label(lang.t("Calculation", "Conta"), title: true),
                    label(lang.t("Rows in reach", "Linhas ao alcance"), title: true),
                ],
                rows: (1...4).map(row),
                trailing: [3],
                insets: EdgeInsets(top: 8, leading: 7, bottom: 8, trailing: 7)
            )
            PageLegend(items: [
                (.tableInterior, lang.t("interior page: 400 children", "página interna: 400 filhos")),
                (.tableLeaf, lang.t("leaf: 40 rows", "folha: 40 linhas")),
            ])
        }
    }

    private func row(_ levels: Int) -> [FlexCell] {
        let sums = [lang.t("the root is a leaf", "a raiz é uma folha"), "400 × 40", "400 × 400 × 40", "400³ × 40"]
        let side = 14 * scale.figureScale
        return [
            label("\(levels)"),
            FlexCell(minWidth: 4 * side + 9) {
                HStack(spacing: 3) {
                    ForEach(1...levels, id: \.self) { PageGlyph(kind: $0 == levels ? .tableLeaf : .tableInterior) }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(lang.count(levels, "page", "pages", "página", "páginas"))
            },
            label(sums[levels - 1]),
            label(lang.number(TreeReadingsFigures.reach(levels: levels)), title: true),
        ]
    }

    private func label(_ text: String, title: Bool = false) -> FlexCell {
        FlexCell(minWidth: FlexColumns.longestWord(text, font: .systemFont(ofSize: 13 * min(scale, 1.6), weight: .bold))) {
            if title { FigureTitle(text) } else { FigureNote(text, color: Theme.text) }
        }
    }
}

/// As mesmas cinco linhas em duas ordens: o índice pelo nome, a tabela pelo rowid.
private struct IndexEntriesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let entries = TreeReadingsFigures.entries
        HStack(alignment: .top, spacing: 0) {
            column(lang.t("Index", "Índice"), lang.t("in order of name", "na ordem do nome"), entries, .indexLeaf)
            Spacer(minLength: 36).frame(maxWidth: 190)
            column(lang.t("Table", "Tabela"), lang.t("in order of rowid", "na ordem do rowid"), entries.sorted { $0.rowid < $1.rowid }, .tableLeaf)
        }
        .backgroundPreferenceValue(EntryAnchors.self) { anchors in
            GeometryReader { proxy in
                ForEach(entries, id: \.self) { entry in
                    if let from = anchors[.init(entry: entry, kind: .indexLeaf)], let to = anchors[.init(entry: entry, kind: .tableLeaf)] {
                        EntryLink(from: proxy[from], to: proxy[to])
                            .stroke(lit(entry) ? Theme.warn : Theme.tertiary, lineWidth: lit(entry) ? 2 : 1.25)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Index, in order of name: ", "Índice, na ordem do nome: ") + entries.map(\.key).joined(separator: ", ")
            + lang.t(". Each entry leads to the table row with the same rowid.", ". Cada entrada leva à linha da tabela com o mesmo rowid."))
    }

    private func lit(_ entry: TreeReadingsFigures.Entry) -> Bool { entry.name == "ana" }

    private func column(_ title: String, _ order: String, _ entries: [TreeReadingsFigures.Entry], _ kind: PageKind) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            FigureTitle(title, color: PagePalette.color(kind))
            FigureNote(order)
            Grid(horizontalSpacing: 0, verticalSpacing: 6) {
                ForEach(entries, id: \.self) { entry in
                    GridRow {
                        if kind == .indexLeaf {
                            cell(entry.value, entry, kind)
                            rowid(entry, kind)
                        } else {
                            rowid(entry, kind)
                            cell(entry.value, entry, kind)
                        }
                    }
                }
            }
        }
        .fixedSize()
    }

    /// A ligação sai e chega na célula do rowid.
    private func rowid(_ entry: TreeReadingsFigures.Entry, _ kind: PageKind) -> some View {
        cell("\(entry.rowid)", entry, kind, number: true)
            .anchorPreference(key: EntryAnchors.self, value: .bounds) { [.init(entry: entry, kind: kind): $0] }
    }

    private func cell(_ text: String, _ entry: TreeReadingsFigures.Entry, _ kind: PageKind, number: Bool = false) -> some View {
        Text(text)
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: number ? .semibold : .regular, design: .monospaced))
            .foregroundStyle(entry.name == nil && !number ? Theme.secondary : Theme.text)
            .fixedSize()
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: number ? .trailing : .leading)
            .background(PagePalette.color(kind).opacity(number ? 0.26 : 0.12))
            .overlay(Rectangle().strokeBorder(lit(entry) ? Theme.warn : PagePalette.color(kind).opacity(0.45)))
    }
}

private struct EntryAnchors: PreferenceKey {
    struct Key: Hashable {
        let entry: TreeReadingsFigures.Entry
        let kind: PageKind
    }

    static let defaultValue: [Key: Anchor<CGRect>] = [:]
    static func reduce(value: inout [Key: Anchor<CGRect>], nextValue: () -> [Key: Anchor<CGRect>]) {
        value.merge(nextValue()) { first, _ in first }
    }
}

private struct EntryLink: Shape {
    let from: CGRect
    let to: CGRect

    func path(in _: CGRect) -> Path {
        let start = CGPoint(x: from.maxX, y: from.midY), end = CGPoint(x: to.minX, y: to.midY)
        let middle = (start.x + end.x) / 2
        return Path { path in
            path.move(to: start)
            path.addCurve(to: end, control1: CGPoint(x: middle, y: start.y), control2: CGPoint(x: middle, y: end.y))
        }
    }
}

/// A árvore do índice e, embaixo, a ordem em que o cursor passa pelas entradas dela.
private struct IndexTreeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TreeLevels(levels: levels)
                .frame(maxWidth: .infinity)
            PageLegend(items: [
                (.indexInterior, lang.t("interior page: holds entries too", "página interna: também guarda entradas")),
                (.indexLeaf, lang.t("leaf", "folha")),
            ])
            Divider()
            FigureTitle(lang.t("Walking in order", "Andando em ordem"))
            FlowLayout(spacing: 8) {
                ForEach(TreeReadingsFigures.indexPages, id: \.page) { stop in
                    ForEach(stop.entries, id: \.self) { entry in
                        HStack(spacing: 8) {
                            if entry != TreeReadingsFigures.indexPages[0].entries[0] { FigureArrow() }
                            chip(entry, stop.page, stop.kind)
                        }
                    }
                }
            }
        }
    }

    private var levels: [[TreeBox]] {
        let boxes = TreeReadingsFigures.indexPages.map { TreeBox(page: $0.page, kind: $0.kind, keys: $0.entries.map(\.key), elided: false) }
        let root = boxes[1]
        return [[root], [boxes[0], boxes[2]].map { leaf in
            var leaf = leaf
            leaf.parent = root.page
            return leaf
        }]
    }

    private func chip(_ entry: TreeReadingsFigures.Entry, _ page: Int, _ kind: PageKind) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let tint = PagePalette.color(kind)
        return VStack(alignment: .leading, spacing: 1) {
            Text(entry.key)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                .foregroundStyle(Theme.text)
            Text(lang.t("page \(page)", "página \(page)"))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                .foregroundStyle(tint)
        }
        .fixedSize()
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(tint.opacity(0.14), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.5)))
        .accessibilityElement(children: .combine)
    }
}
