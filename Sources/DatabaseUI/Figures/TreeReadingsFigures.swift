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
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                FigureTitle(lang.t("Find rowid", "Achar o rowid"))
                FigurePicker(label: lang.t("Rowid to find", "Rowid procurado"), selection: $rowid, options: Self.rowids.map { ($0, String($0)) })
            }
            TreeLevels(levels: levels, highlighted: Set(path(rowid)))
            FigureNote(steps(rowid), color: Theme.text, reserving: Self.rowids.map(steps), lines: .center)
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
            // Espaços que não quebram: a comparação fica inteira numa linha.
            let reason = (below + "\(rowid)" + (keys.first { rowid <= $0 }.map { " ≤ \($0)" } ?? "")).replacing(" ", with: "\u{A0}")
            return lang.t("on page \(page), \(reason), so go to page **\(child)**", "na página \(page), \(reason), então vá à página **\(child)**")
        }
        let text = hops.joined(separator: "; ")
        return text.prefix(1).uppercased() + text.dropFirst()
            + lang.t(". \(pages.count) pages read on the way down, out of 12.", ". \(pages.count) páginas lidas na descida, de 12.")
    }
}

/// Quantas páginas há em cada nível de uma tabela, da raiz às folhas.
nonisolated struct TreeReach: Equatable, Sendable {
    let rows: Int
    let rowBytes: Int

    static let fanOut = 400
    /// O cache de 2 MB que o SQLite usa por padrão, em páginas de 4 KB.
    static let cache = 500
    static let rowBytesRange = 50...1000

    /// As linhas que cabem numa folha, cada uma com os 2 bytes do ponteiro dela.
    var perLeaf: Int { (4096 - 8) / (rowBytes + 2) }

    var levels: [Int] {
        var out = [up(rows, perLeaf)]
        while out[0] > 1 { out.insert(up(out[0], Self.fanOut), at: 0) }
        return out
    }

    /// Os níveis de cima que cabem inteiros no cache.
    var cached: Int {
        var room = Self.cache
        return levels.prefix { room -= $0; return room >= 0 }.count
    }

    /// O que a tabela maior e mais larga dos controles pede: a figura reserva essa altura.
    static let mostLevels = TreeReach(rows: 10_000_000_000, rowBytes: rowBytesRange.upperBound).levels.count

    private func up(_ n: Int, _ per: Int) -> Int { (n + per - 1) / per }
}

/// A árvore de uma tabela do tamanho escolhido, um nível por faixa.
private struct TreeReachFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    /// O número de linhas em potências de dez.
    @State private var power = 7.0
    @State private var rowBytes = 100.0

    private var tree: TreeReach { TreeReach(rows: Int(pow(10, power).rounded()), rowBytes: Int(rowBytes)) }

    var body: some View {
        let tree = tree
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                control(lang.t("Rows", "Linhas"), lang.number(tree.rows)) {
                    LogSlider(label: $0, value: Double(tree.rows), text: $1, exponent: $power, range: 3...10, step: 1)
                }
                control(lang.t("Bytes per row", "Bytes por linha"), "\(tree.rowBytes)") {
                    Slider(value: $rowBytes, in: 50...1000, step: 50).labelsHidden().figureControls().accessibilityLabel($0).accessibilityValue($1)
                }
            }
            .frame(maxWidth: 460 * scale.figureScale)
            pyramid(tree)
            FigureNote(note(tree), reserving: [note(TreeReach(rows: 10_000_000_000, rowBytes: 1000)), note(TreeReach(rows: 1000, rowBytes: 100))], lines: .center)
                .frame(maxWidth: 560)
        }
    }

    private func control(_ name: String, _ value: String, @ViewBuilder slider: (String, String) -> some View) -> some View {
        let number = figure(value, widest: lang.number(10_000_000_000))
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                FigureNote(name).frame(width: 96 * scale.figureScale, alignment: .leading)
                slider(name, value).frame(minWidth: 110)
                number
            }
            VStack(spacing: 4) {
                HStack {
                    FigureNote(name)
                    Spacer()
                    number
                }
                slider(name, value)
            }
        }
    }

    /// O número com o lugar do maior: a letra dele cresce mais que a figura, e numa largura fixa ele quebrava.
    private func figure(_ value: String, widest: String) -> some View {
        ZStack(alignment: .trailing) {
            FigureTitle(widest, mono: true).hidden()
            FigureTitle(value, mono: true)
        }
        .fixedSize()
    }

    private func pyramid(_ tree: TreeReach) -> some View {
        let levels = tree.levels, cached = tree.cached, most = TreeReach.mostLevels
        return VStack(spacing: 5) {
            HStack {
                FigureNote(lang.t("level", "nível"))
                Spacer()
                FigureNote(lang.t("pages", "páginas"))
            }
            ForEach(Array(levels.enumerated()), id: \.offset) { i, pages in
                band(name(i, of: levels.count), pages, leaf: i == levels.count - 1, cached: i < cached)
            }
            // As faixas que esta tabela não tem guardam o lugar das que outra teria.
            ForEach(levels.count..<max(most, levels.count), id: \.self) { _ in Color.clear.frame(height: 24 * scale.figureScale) }
        }
        .animation(.smooth(duration: 0.3), value: levels)
        .frame(maxWidth: 560 * scale.figureScale)
    }

    private func band(_ name: String, _ pages: Int, leaf: Bool, cached: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let tint = PagePalette.color(leaf ? .tableLeaf : .tableInterior)
        // Em escala linear a raiz não apareceria: a largura cresce com o número de algarismos.
        let share = min(0.05 + 0.95 * log10(Double(pages)) / 9.4, 1)
        return HStack(spacing: 10) {
            FigureNote(name).frame(width: 52 * scale.figureScale, alignment: .leading)
            GeometryReader { proxy in
                shape.fill(tint.opacity(cached ? 0.55 : 0.12))
                    .overlay(shape.strokeBorder(tint.opacity(cached ? 1 : 0.55), style: StrokeStyle(lineWidth: cached ? 1.5 : 1, dash: cached ? [] : [4, 3])))
                    .frame(width: proxy.size.width * share)
                    .frame(maxWidth: .infinity)
            }
            figure(lang.number(pages), widest: lang.number(TreeReach(rows: 10_000_000_000, rowBytes: 1000).levels.max() ?? pages))
        }
        .frame(height: 24 * scale.figureScale)
        .accessibilityElement(children: .combine)
        .accessibilityValue(cached ? lang.t("in memory", "na memória") : lang.t("on disk", "no disco"))
    }

    private func name(_ level: Int, of count: Int) -> String {
        level == count - 1 ? lang.t("leaves", "folhas") : level == 0 ? lang.t("root", "raiz") : "\(level + 1)"
    }

    private func note(_ tree: TreeReach) -> String {
        let count = tree.levels.count, cached = tree.cached
        let reads = lang.many(count, "page", "pages", "página", "páginas"), disk = count == cached ? lang.t("none comes", "nenhuma vem") : lang.many(count - cached, "comes", "come", "vem", "vêm")
        return lang.t("\(tree.perLeaf) rows per leaf. A lookup reads **\(reads)**, one per level. With the solid bands in a 2 MB cache, \(disk) from the disk.",
                      "\(tree.perLeaf) linhas por folha. Uma busca lê **\(reads)**, uma por nível. Com as faixas cheias num cache de 2 MB, \(disk) do disco.")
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

/// A árvore do índice, com a página de cada entrada acesa quando o cursor passa por ela.
private struct IndexTreeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    private struct Stop {
        let entry: TreeReadingsFigures.Entry
        let page: Int
        let kind: PageKind
    }

    private let stops = TreeReadingsFigures.indexPages.flatMap { page in page.entries.map { Stop(entry: $0, page: page.page, kind: page.kind) } }

    var body: some View {
        FigureSteps(notes: stops.indices.map(note)) { step in
            VStack(spacing: 14) {
                TreeLevels(levels: levels, highlighted: [stops[step].page])
                PageLegend(items: [
                    (.indexInterior, lang.t("interior page: holds entries too", "página interna: também guarda entradas")),
                    (.indexLeaf, lang.t("leaf", "folha")),
                ])
                Divider()
                FigureTitle(lang.t("Walking in order", "Andando em ordem"))
                FlowLayout(spacing: 8) {
                    ForEach(stops.indices, id: \.self) { i in
                        HStack(spacing: 8) {
                            if i > 0 { FigureArrow() }
                            chip(stops[i], lit: i == step, passed: i <= step)
                        }
                    }
                }
            }
        }
    }

    private func note(_ i: Int) -> String {
        let stop = stops[i], key = "`\(stop.entry.key)`"
        guard i > 0 else { return lang.t("The walk starts at the leftmost leaf, page \(stop.page), with \(key).", "O passeio começa na folha mais à esquerda, a página \(stop.page), em \(key).") }
        if stop.page == stops[i - 1].page { return lang.t("\(key) is in the same leaf: no other page is read.", "\(key) está na mesma folha: nenhuma outra página é lida.") }
        return stop.kind == .indexInterior
            ? lang.t("The leaf is over. The next entry is not in another leaf but **above**, in the root: \(key).", "A folha acabou. A entrada seguinte não está noutra folha, e sim **em cima**, na raiz: \(key).")
            : lang.t("After an interior entry comes the child to its right: down to page \(stop.page), at \(key).", "Depois de uma entrada interna vem o filho à direita dela: desce à página \(stop.page), em \(key).")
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

    private func chip(_ stop: Stop, lit: Bool, passed: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let tint = lit ? Theme.warn : PagePalette.color(stop.kind)
        return VStack(alignment: .leading, spacing: 1) {
            Text(stop.entry.key)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                .foregroundStyle(Theme.text)
            Text(lang.t("page \(stop.page)", "página \(stop.page)"))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                .foregroundStyle(tint)
        }
        .fixedSize()
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(tint.opacity(lit ? 0.24 : 0.12), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(lit ? 1 : 0.5)))
        .opacity(passed ? 1 : 0.45)
        .accessibilityElement(children: .combine)
    }
}
