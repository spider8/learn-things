import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// An open heap page: the line pointers at the top, the free space, the versions rising from the
/// bottom and `t_ctid` as an arrow. The color is the row's (`id`), and the same in the index that
/// points to it.
struct HeapPageView: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let page: HeapPage
    /// The previous step's page: what changed since then stays highlighted.
    var before: HeapPage?
    /// How many line pointers and versions fit in the drawing, so the height doesn't change between steps.
    var slots = 7

    static let width: CGFloat = 340
    private static let rowHeight: CGFloat = 25
    private static let label: CGFloat = 32
    private static let gap: CGFloat = 54
    private static let gutter: CGFloat = 30

    static func tint(of row: Int) -> Color {
        [TokenPalette.identifier, TokenPalette.keyword, TokenPalette.string, TokenPalette.number, TokenPalette.op][(row - 1) % 5]
    }

    var body: some View {
        let s = scale.figureScale, shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4 * s) {
                ForEach(1...slots, id: \.self) { pointer($0).frame(maxWidth: .infinity) }
            }
            ZStack(alignment: .topLeading) {
                freeSpace
                ForEach(links, id: \.from) { link in
                    VersionArc(from: middle(link.old), to: middle(link.new), depth: (8 + 8 * CGFloat(link.lane)) * s)
                        .stroke(HeapPageView.tint(of: link.old.row), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                        .frame(width: Self.gutter * s, height: stage)
                        .offset(x: (Self.width - 16 - Self.gutter) * s)
                }
                ForEach(page.versions, id: \.version.id) { pointer, version in
                    tuple(pointer, version).offset(y: top(version))
                }
            }
            .frame(height: stage, alignment: .topLeading)
            .padding(.top, 6 * s)
        }
        .padding(8 * s)
        .frame(width: Self.width * s)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(Theme.hairline))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    // MARK: Line pointers and free space

    private func pointer(_ number: Int) -> some View {
        let s = scale.figureScale, shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let exists = number <= page.pointers.count
        let state = exists ? page.pointers[number - 1] : nil
        let row = exists ? page.row(at: number) : nil
        let tint = row.map(Self.tint) ?? Theme.tertiary
        let changed = before.map { number > $0.pointers.count ? exists : !sameTarget($0.pointers[number - 1], state) } ?? false
        return VStack(spacing: 1) {
            Text("\(number)").font(mono(12, .bold)).foregroundStyle(row == nil ? Theme.secondary : tint)
            Group {
                switch state {
                case .normal(let version): Text(verbatim: "\(version.offset)")
                case .redirect(let target): Text("\(Image(systemName: "arrow.turn.down.right")) \(target)").fontWeight(.bold)
                case .unused: Text(lang.t("free", "livre"))
                case nil: Text(" ")
                }
            }
            .font(mono(10))
            .foregroundStyle(row == nil ? Theme.secondary : Theme.text)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 3 * s)
        .background(tint.opacity(row == nil ? 0 : 0.16), in: shape)
        .overlay {
            if row == nil {
                shape.strokeBorder(Theme.tertiary.opacity(exists ? 0.8 : 0.3), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            } else {
                shape.strokeBorder(tint.opacity(changed ? 1 : 0.35), lineWidth: changed ? 1.6 : 1)
            }
        }
    }

    /// A line pointer changes when it starts leading somewhere else, not when the version gains an `xmax`.
    private func sameTarget(_ a: HeapPage.Pointer, _ b: HeapPage.Pointer?) -> Bool {
        if case .normal(let x) = a, case .normal(let y)? = b { return x.offset == y.offset && x.id == y.id }
        return a == b
    }

    /// The gap between the line pointers and the versions. It shrinks and grows with `upper`.
    private var freeSpace: some View {
        ZStack {
            Text(lang.t("\(lang.number(page.free)) bytes free", "\(lang.number(page.free)) bytes livres"))
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                .contentTransition(.numericText())
            VStack(spacing: 0) {
                edge("lower \(page.lower)", at: .top)
                Spacer(minLength: 0)
                edge("upper \(page.upper)", at: .bottom)
            }
        }
        .foregroundStyle(Theme.secondary)
        .frame(height: (page.versions.map { top($0.version) }.min() ?? stage) - 4 * scale.figureScale)
    }

    private var stage: CGFloat { (Self.gap + CGFloat(slots) * Self.rowHeight) * scale.figureScale }

    private func edge(_ text: String, at side: VerticalEdge) -> some View {
        Text(text)
            .font(mono(10.5, .medium))
            .contentTransition(.numericText())
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(side == .top ? .top : .bottom, 3)
            .overlay(alignment: side == .top ? .top : .bottom) { Rectangle().fill(Theme.tertiary.opacity(0.6)).frame(height: 1) }
    }

    // MARK: Versions

    private func tuple(_ pointer: Int, _ version: HeapPage.Version) -> some View {
        let s = scale.figureScale, tint = Self.tint(of: version.row), dead = version.xmax != 0
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let old = before?.versions.first { $0.version.id == version.id }?.version
        let born = before != nil && old == nil, ended = old.map { $0.xmax != version.xmax } ?? false
        let moved = old.map { $0.offset != version.offset } ?? false
        return HStack(spacing: 0) {
            Text(verbatim: "\(version.offset)")
                .font(mono(10, moved ? .bold : .regular))
                .foregroundStyle(moved ? Theme.text : Theme.secondary)
                .frame(width: Self.label * s, alignment: .leading)
            HStack(spacing: 0) {
                Text("\(pointer)").font(mono(11, .bold)).foregroundStyle(tint)
                    .frame(width: 20 * s, height: (Self.rowHeight - 3) * s)
                    .background(tint.opacity(0.22))
                Text("(\(version.row), \(version.value))")
                    .font(mono(12, .semibold))
                    .foregroundStyle(dead ? Theme.secondary : Theme.text)
                    .padding(.leading, 7 * s)
                    .frame(width: 72 * s, alignment: .leading)
                field("xmin", version.xmin, lit: born)
                field("xmax", version.xmax, lit: ended)
                Spacer(minLength: 0)
            }
            .frame(height: (Self.rowHeight - 3) * s)
            .background { if dead { Stripes(tint: Theme.tertiary.opacity(0.55)) } else { tint.opacity(0.2) } }
            .clipShape(shape)
            .overlay(shape.strokeBorder(dead ? Theme.tertiary.opacity(ended ? 1 : 0.6) : tint.opacity(born ? 1 : 0.45), lineWidth: born || ended ? 1.6 : 1))
        }
        .frame(width: (Self.width - 16 - Self.gutter) * s, height: Self.rowHeight * s)
    }

    private func field(_ name: String, _ xid: Int, lit: Bool) -> some View {
        let value = Text("\(xid)").foregroundStyle(lit ? Theme.warn : xid == 0 ? Theme.tertiary : Theme.text).fontWeight(lit ? .bold : .medium)
        return Text("\(Text(name).foregroundStyle(Theme.secondary)) \(value)")
            .font(mono(11))
            .frame(width: 62 * scale.figureScale, alignment: .leading)
    }

    private struct Link {
        let from: Int
        let old: HeapPage.Version
        let new: HeapPage.Version
        let lane: Int
    }

    /// One arrow per `t_ctid` that points to another version. Those that cross go in different lanes.
    private var links: [Link] {
        var links: [Link] = []
        for (pointer, version) in page.versions where version.next != pointer {
            guard case .normal(let new) = page.pointers[version.next - 1] else { continue }
            let span = min(top(version), top(new))...max(top(version), top(new))
            let busy = links.filter { max(min(top($0.old), top($0.new)), span.lowerBound) < min(max(top($0.old), top($0.new)), span.upperBound) }.map(\.lane)
            links.append(Link(from: version.id, old: version, new: new, lane: (0...links.count).first { !busy.contains($0) }!))
        }
        return links
    }

    private func top(_ version: HeapPage.Version) -> CGFloat {
        (Self.gap + CGFloat(slots - (HeapPage.size - version.offset) / 32) * Self.rowHeight) * scale.figureScale
    }

    private func middle(_ version: HeapPage.Version) -> CGFloat { top(version) + Self.rowHeight * scale.figureScale / 2 }

    private func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        Theme.scaled(size, scale: scale, maxFactor: 1.4, weight: weight, design: .monospaced)
    }

    private var spoken: String {
        let pointers = page.pointers.enumerated().map { i, pointer in
            switch pointer {
            case .normal(let v):
                "\(i + 1): " + lang.t("row \(v.row), \(v.value), xmin \(v.xmin), xmax \(v.xmax)", "linha \(v.row), \(v.value), xmin \(v.xmin), xmax \(v.xmax)")
                    + (v.next == i + 1 ? "" : lang.t(", next version in \(v.next)", ", versão seguinte em \(v.next)"))
            case .redirect(let target): "\(i + 1): " + lang.t("redirects to \(target)", "redireciona para \(target)")
            case .unused: "\(i + 1): " + lang.t("free", "livre")
            }
        }
        return "lower \(page.lower), upper \(page.upper). " + pointers.joined(separator: ". ")
    }
}

/// An index leaf: the key and the line pointer it points to.
struct HeapIndexView: View {
    @Environment(\.textScale) private var scale
    let title: String
    let entries: [HeapPage.Entry]
    var before: [HeapPage.Entry]?
    /// The entries in a column, or side by side when the figure is narrow. `slots` reserves the
    /// column's height.
    var column = true
    var slots = 7

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.secondary)
            if column {
                VStack(alignment: .leading, spacing: 4) { chips }
                    .frame(height: CGFloat(slots) * 26 * scale.figureScale, alignment: .top)
            } else {
                FlowLayout(spacing: 4) { chips }.frame(width: HeapPageView.width * scale.figureScale, alignment: .leading)
            }
        }
    }

    private var chips: some View {
        ForEach(entries) { entry in
            let tint = HeapPageView.tint(of: entry.row), born = before.map { !$0.contains(entry) } ?? false
            let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
            HStack(spacing: 4) {
                Text(entry.key).fontWeight(.bold).foregroundStyle(tint)
                Image(systemName: "arrow.right").font(Theme.scaled(9, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                Text(verbatim: "(0,\(entry.pointer))").foregroundStyle(Theme.text)
            }
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
            .padding(.horizontal, 6)
            .frame(height: 22 * scale.figureScale)
            .background(tint.opacity(0.14), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(born ? 1 : 0.35), lineWidth: born ? 1.6 : 1))
            .accessibilityElement(children: .combine)
        }
    }
}

/// The arrow from the old version to the new: it leaves on the right, goes down or up the lane and
/// comes back.
private struct VersionArc: Shape {
    var from: CGFloat
    var to: CGFloat
    let depth: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(from, to) }
        set { (from, to) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        Path { path in
            let down: CGFloat = to > from ? 1 : -1, radius = min(6, abs(to - from) / 2)
            // The departure and arrival are off center: the middle version of a chain has both.
            let start = from + 4 * down, end = to - 4 * down
            path.move(to: CGPoint(x: 1, y: start))
            path.addLine(to: CGPoint(x: depth - radius, y: start))
            path.addQuadCurve(to: CGPoint(x: depth, y: start + radius * down), control: CGPoint(x: depth, y: start))
            path.addLine(to: CGPoint(x: depth, y: end - radius * down))
            path.addQuadCurve(to: CGPoint(x: depth - radius, y: end), control: CGPoint(x: depth, y: end))
            path.addLine(to: CGPoint(x: 2, y: end))
            path.move(to: CGPoint(x: 6, y: end - 4))
            path.addLine(to: CGPoint(x: 2, y: end))
            path.addLine(to: CGPoint(x: 6, y: end + 4))
        }
    }
}
