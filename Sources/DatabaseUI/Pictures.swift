import DatabaseCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// The 4,096 bytes of a page in a bar: the file header (only on page 1), the page header, the
/// pointers, the free space and the cells, in proportion to bytes.
struct PageLayoutBar: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let layout: PageLayout
    var height: CGFloat = 26
    var showsLegend = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                let unit = proxy.size.width / CGFloat(PageLayout.size)
                HStack(spacing: 0) {
                    ForEach(layout.areas(lang)) { area in
                        Rectangle()
                            .fill(area.free ? Color.clear : area.color.opacity(0.85))
                            .overlay {
                                if area.free {
                                    Rectangle().strokeBorder(Theme.tertiary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                                }
                            }
                            .frame(width: max(CGFloat(area.bytes) * unit, area.bytes > 0 ? 2 : 0))
                            .help("\(area.name): \(lang.many(area.bytes, "byte", "bytes", "byte", "bytes"))")
                    }
                }
            }
            .frame(height: height)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Theme.hairline))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(layout.areas(lang).filter { $0.bytes > 0 }.map { "\($0.name) \(lang.many($0.bytes, "byte", "bytes", "byte", "bytes"))" }.joined(separator: ", "))
            if showsLegend {
                FlowLegend(items: layout.areas(lang).filter { $0.bytes > 0 })
            }
            if let warning = layout.warning(lang) {
                Text(warning)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.warn)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// The areas of a page, in bytes: what the figure of a test step and the inspector show.
struct PageLayout: Hashable {
    static let size = 4096
    var start: Int
    var header: Int
    var pointers: Int
    var free: Int
    var cells: Int
    /// The file header, on page 1, no longer starts with SQLite's text.
    var damaged = false

    /// The snapshot the `page` checkpoint tests take: `{ start, header, pointers, free, cells }`.
    init?(_ json: JSONValue) {
        guard let start = json["start"]?.int, let header = json["header"]?.int, let pointers = json["pointers"]?.int,
              let free = json["free"]?.int, let cells = json["cells"]?.int else { return nil }
        self.init(start: start, header: header, pointers: pointers, free: free, cells: cells)
        damaged = json["damaged"] == .bool(true)
    }

    init(start: Int, header: Int, pointers: Int, free: Int, cells: Int) {
        self.start = start
        self.header = header
        self.pointers = pointers
        self.free = free
        self.cells = cells
    }

    init(_ page: PageDetail) {
        self.init(start: page.start, header: page.headerSize, pointers: 2 * page.cellCount,
                  free: max(page.contentStart - page.pointersEnd, 0), cells: PageLayout.size - page.contentStart)
    }

    struct Area: Identifiable, Hashable {
        let id: String
        let name: String
        let bytes: Int
        let color: Color
        var free = false
    }

    /// The areas read from the header add up to the page. With garbage in it, the pointers or the
    /// cells exceed it.
    var fits: Bool { pointers >= 0 && free >= 0 && cells >= 0 && start + header + pointers + free + cells == PageLayout.size }

    func warning(_ lang: AppLanguage) -> String? {
        if !fits {
            return lang.t("The header of this page has invalid values: it gives \(lang.number(pointers)) bytes of cell pointers and \(lang.number(cells)) of cells. The drawing stops at 4,096 bytes.",
                          "O cabeçalho desta página tem valores inválidos: ele dá \(lang.number(pointers)) bytes de ponteiros e \(lang.number(cells)) de células. O desenho para em 4.096 bytes.")
        }
        return damaged ? lang.t("The file header was overwritten: it no longer begins with SQLite format 3.",
                                "O cabeçalho do arquivo foi sobrescrito: ele não começa mais com SQLite format 3.") : nil
    }

    func areas(_ lang: AppLanguage) -> [Area] {
        let room = max(PageLayout.size - start - header, 0)
        let pointers = min(max(pointers, 0), room)
        let cells = min(max(cells, 0), room - pointers)
        let free = room - pointers - cells
        return [
            Area(id: "file", name: lang.t("file header", "cabeçalho do arquivo"), bytes: start, color: PagePalette.fileHeader),
            Area(id: "header", name: lang.t("header", "cabeçalho"), bytes: header, color: PagePalette.header),
            Area(id: "pointers", name: lang.t("cell pointers", "ponteiros"), bytes: pointers, color: PagePalette.pointers),
            Area(id: "free", name: lang.t("free space", "espaço livre"), bytes: free, color: Theme.tertiary, free: true),
            Area(id: "cells", name: lang.t("cells", "células"), bytes: cells, color: PagePalette.cells),
        ]
    }
}

private struct FlowLegend: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let items: [PageLayout.Area]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { entries }
            VStack(alignment: .leading, spacing: 4) { entries }
        }
        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospacedDigit())
        .foregroundStyle(Theme.secondary)
    }

    @ViewBuilder private var entries: some View {
        ForEach(items) { area in
            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(area.free ? Color.clear : area.color)
                    .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(area.free ? Theme.tertiary : .clear, style: StrokeStyle(lineWidth: 1, dash: [2, 2])))
                    .frame(width: 10, height: 10)
                Text("\(area.name) \(lang.number(area.bytes))")
                    .fixedSize()
            }
        }
    }
}

/// A tree: the root on top, the leaves at the bottom, each node with the page and the keys, and a
/// line from each parent to each child. When it doesn't fit the width, it becomes rows by level,
/// with each page's children together. It serves the lab's tree and the test figure of part 2.
struct TreeLevels: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let levels: [[TreeBox]]
    var selected: Int?
    var highlighted: Set<Int> = []
    var select: ((Int) -> Void)?

    /// There are only lines to draw when every node below the root knows whose child it is.
    private var linked: Bool {
        levels.count > 1 && levels.first?.count == 1 && levels.dropFirst().joined().allSatisfy { $0.parent != nil }
    }

    var body: some View {
        if linked {
            ViewThatFits(in: .horizontal) {
                graph
                rows
            }
        } else {
            rows
        }
    }

    private var graph: some View {
        let boxes = levels.flatMap { $0 }
        return TreeLayout(parents: boxes.map { box in boxes.firstIndex { $0.page == box.parent } }) {
            ForEach(Array(boxes.enumerated()), id: \.offset) { _, box in
                node(box)
                    .fixedSize()
                    .anchorPreference(key: BoxAnchors.self, value: .bounds) { [box.page: $0] }
            }
        }
        .backgroundPreferenceValue(BoxAnchors.self) { anchors in
            GeometryReader { proxy in
                ForEach(boxes.filter { $0.parent != nil }) { box in
                    if let parent = box.parent.flatMap({ anchors[$0] }), let child = anchors[box.page] {
                        TreeEdge(from: proxy[parent], to: proxy[child])
                            .stroke(highlighted.contains(box.page) ? Theme.warn : Theme.tertiary, lineWidth: highlighted.contains(box.page) ? 2 : 1.25)
                    }
                }
            }
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(levels.enumerated()), id: \.offset) { depth, level in
                VStack(alignment: .leading, spacing: 5) {
                    caption(depth == 0 ? lang.t("root", "raiz") : (depth == levels.count - 1 ? lang.t("leaves", "folhas") : lang.t("level \(depth)", "nível \(depth)")))
                    let families = level.chunked { $0.parent == $1.parent }
                    ForEach(Array(families.enumerated()), id: \.offset) { _, family in
                        if families.count > 1, let parent = family.first?.parent {
                            Text(lang.t("children of page \(parent)", "filhas da página \(parent)"))
                                .font(Theme.scaled(11, scale: scale, maxFactor: 1.35).monospacedDigit())
                                .foregroundStyle(Theme.secondary)
                        }
                        FlowLayout(spacing: 6) {
                            ForEach(family) { node($0) }
                        }
                    }
                }
            }
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(Theme.label(10, scale: scale))
            .tracking(Theme.columnTracking)
            .foregroundStyle(Theme.tertiary)
    }

    @ViewBuilder private func node(_ box: TreeBox) -> some View {
        let isSelected = selected == box.page
        let lit = highlighted.contains(box.page)
        let content = HStack(spacing: 6) {
            Text("\(box.page)")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .bold).monospacedDigit())
                .foregroundStyle(PagePalette.color(box.kind))
            Text(box.label)
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced())
                .foregroundStyle(Theme.text)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(lit ? Theme.warn.opacity(0.18) : Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                .strokeBorder(isSelected ? Theme.link : (lit ? Theme.warn : PagePalette.color(box.kind).opacity(0.45)), lineWidth: isSelected ? 2 : 1)
        )
        if let select {
            Button { select(box.page) } label: { content }
                .buttonStyle(.plain)
                .help(lang.t("Page \(box.page), \(box.kind.name(lang))", "Página \(box.page), \(box.kind.name(lang))"))
                .accessibilityLabel(lang.t("Page \(box.page), \(box.kind.name(lang)), keys \(box.label)", "Página \(box.page), \(box.kind.name(lang)), chaves \(box.label)"))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
        } else {
            content
                .accessibilityElement(children: .combine)
        }
    }
}

private extension Array {
    /// The consecutive runs in which each element matches the previous one.
    func chunked(by belongs: (Element, Element) -> Bool) -> [[Element]] {
        reduce(into: []) { out, element in
            if let last = out.last?.last, belongs(last, element) {
                out[out.count - 1].append(element)
            } else {
                out.append([element])
            }
        }
    }
}

private struct BoxAnchors: PreferenceKey {
    static let defaultValue: [Int: Anchor<CGRect>] = [:]
    static func reduce(value: inout [Int: Anchor<CGRect>], nextValue: () -> [Int: Anchor<CGRect>]) {
        value.merge(nextValue()) { first, _ in first }
    }
}

/// From the parent's base to the child's top, leaving and arriving vertically.
private struct TreeEdge: Shape {
    let from: CGRect
    let to: CGRect

    func path(in _: CGRect) -> Path {
        let start = CGPoint(x: from.midX, y: from.maxY), end = CGPoint(x: to.midX, y: to.minY)
        let middle = (start.y + end.y) / 2
        return Path { p in
            p.move(to: start)
            p.addCurve(to: end, control1: CGPoint(x: start.x, y: middle), control2: CGPoint(x: end.x, y: middle))
        }
    }
}

/// Each parent centered over its children. The nodes come from root to leaves, with each one's parent index.
private struct TreeLayout: Layout {
    let parents: [Int?]
    private static let gap: CGFloat = 10
    private static let drop: CGFloat = 34

    private func frames(_ subviews: Subviews) -> [CGRect] {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        var children = [[Int]](repeating: [], count: sizes.count)
        var depth = [Int](repeating: 0, count: sizes.count)
        for (i, parent) in parents.enumerated() {
            guard let parent, parent < i else { continue }
            children[parent].append(i)
            depth[i] = depth[parent] + 1
        }
        func across(_ nodes: [Int], _ width: [CGFloat]) -> CGFloat {
            nodes.map { width[$0] }.reduce(0, +) + Self.gap * CGFloat(max(nodes.count - 1, 0))
        }
        var span = sizes.map(\.width)
        for i in sizes.indices.reversed() { span[i] = max(span[i], across(children[i], span)) }
        var left = [CGFloat](repeating: 0, count: sizes.count)
        for i in sizes.indices {
            var x = left[i] + (span[i] - across(children[i], span)) / 2
            for child in children[i] {
                left[child] = x
                x += span[child] + Self.gap
            }
        }
        let row = (sizes.map(\.height).max() ?? 0) + Self.drop
        return sizes.indices.map { i in
            CGRect(origin: CGPoint(x: left[i] + (span[i] - sizes[i].width) / 2, y: CGFloat(depth[i]) * row), size: sizes[i])
        }
    }

    func sizeThatFits(proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let frames = frames(subviews)
        return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        for (view, frame) in zip(subviews, frames(subviews)) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }
}

/// A tree node as the figure draws it.
struct TreeBox: Identifiable, Hashable {
    let page: Int
    /// The page that points to this one, when known.
    var parent: Int?
    let kind: PageKind
    let label: String

    var id: Int { page }

    init(page: Int, kind: PageKind, keys: [String], elided: Bool) {
        self.page = page
        self.kind = kind
        if elided, keys.count == 6 {
            // For a leaf, from where to where it goes is enough; in an interior node, the keys
            // separate the children.
            let ends = kind.isLeaf ? 1 : 2
            label = keys.prefix(ends).joined(separator: " ") + " … " + keys.suffix(ends).joined(separator: " ")
        } else {
            label = keys.isEmpty ? "∅" : keys.joined(separator: " ")
        }
    }

    init(_ node: TreeNode, parent: Int? = nil) {
        self.init(page: node.page, kind: node.pageKind, keys: node.keys, elided: node.elided)
        self.parent = parent
    }

    /// The levels of a tree, each node with its parent's page.
    static func levels(_ root: TreeNode) -> [[TreeBox]] {
        var out: [[TreeBox]] = []
        var level: [(node: TreeNode, parent: Int?)] = [(root, nil)]
        while !level.isEmpty {
            out.append(level.map { TreeBox($0.node, parent: $0.parent) })
            level = level.flatMap { item in item.node.children.map { ($0, item.node.page) } }
        }
        return out
    }

    /// The levels in the snapshot of the part 2 tests: `{ levels: [[{ page, leaf, keys }]] }`.
    static func levels(_ json: JSONValue) -> [[TreeBox]]? {
        guard let levels = json["levels"]?.array else { return nil }
        var counts: [[Int]] = []
        var out = levels.map { level in
            counts.append([])
            return (level.array ?? []).compactMap { node -> TreeBox? in
                guard let page = node["page"]?.int else { return nil }
                let leaf = node["leaf"]?.bool ?? false
                let keys = (node["keys"]?.array ?? []).compactMap(\.string)
                let index = node["index"]?.bool ?? false
                let kind: PageKind = index ? (leaf ? .indexLeaf : .indexInterior) : (leaf ? .tableLeaf : .tableInterior)
                counts[counts.count - 1].append(leaf ? 0 : keys.count + 1)
                return TreeBox(page: page, kind: kind, keys: keys, elided: false)
            }
        }
        // The snapshot doesn't say who is whose child: a node with n keys has n + 1 children, in
        // order. If the count doesn't add up, the learner's tree is broken and gets no lines.
        for depth in out.indices.dropFirst() {
            let owners = zip(out[depth - 1], counts[depth - 1]).flatMap { box, count in Array(repeating: box.page, count: count) }
            guard owners.count == out[depth].count else { break }
            for i in owners.indices { out[depth][i].parent = owners[i] }
        }
        return out.isEmpty ? nil : out
    }
}

