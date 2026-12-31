import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// The drawing of a chapter's ```` ```memoria ```` block: each step with the stack on the left, the
/// heap on the right, and the pointer arrows on top.
struct MemoryDiagramView: View {
    let diagram: MemoryDiagram
    let size: CGFloat
    /// The card's width in a chapter; it only grows beyond it with what the drawing asks for.
    /// Without it, the card takes whatever width there is.
    var minimumWidth: CGFloat?

    private var showsHeap: Bool { diagram.steps.contains { !$0.heap.isEmpty } }

    var body: some View {
        // The largest drawing that fits, with before and after side by side first. Shrinking comes
        // before scrolling, and scrolling only appears with a long text in the heap and a narrow
        // column.
        ViewThatFits(in: .horizontal) {
            if diagram.steps.count > 1 {
                sized(sideBySide(zoom: 1.2))
                sized(sideBySide(zoom: 1))
            }
            sized(stacked(zoom: 1.25))
            sized(stacked(zoom: 1.1))
            sized(stacked(zoom: 1))
            sized(stacked(zoom: 0.88))
            ForEach(smaller, id: \.self) { sized(stacked(zoom: $0)) }
            stacked(zoom: smaller.last ?? 0.88, scrolls: true)
        }
        .card(radius: Theme.innerRadius)
    }

    /// With the app's type size increased there is still something to shrink before scrolling: down
    /// to the size the drawing has with normal type. Scrolling, the narrow column showed the stack
    /// and hid the heap.
    private var smaller: [CGFloat] { [0.76, 0.66, 0.59, 0.5, 0.45].filter { size * $0 >= 15 } }

    /// The `wideBlock` goes on each option, not around the `ViewThatFits`, which answers with the
    /// width of the first.
    @ViewBuilder private func sized(_ content: some View) -> some View {
        if let minimumWidth {
            content.wideBlock(minimum: minimumWidth)
        } else {
            content.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func sideBySide(zoom: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(diagram.steps.enumerated()), id: \.offset) { i, step in
                if i > 0 { Theme.hairline.frame(width: 1) }
                MemoryStepView(step: step, size: size * zoom, showsHeap: showsHeap)
                    .padding(14)
                    .frame(maxWidth: .infinity)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func stacked(zoom: CGFloat, scrolls: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(diagram.steps.enumerated()), id: \.offset) { i, step in
                if i > 0 { Divider().overlay(Theme.hairline) }
                MemoryStepView(step: step, size: size * zoom, showsHeap: showsHeap, scrolls: scrolls)
                    .padding(14)
            }
        }
    }
}

/// The rectangles of what points (the dot in the value) and of what is pointed at (the variable's
/// row or the heap block), for the arrows.
private struct Anchors: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// The memory at one point of the program: the stack, the heap, and the arrows.
struct MemoryStepView: View {
    @Environment(\.appLanguage) private var lang
    let step: MemoryDiagram.Step
    let size: CGFloat
    let showsHeap: Bool
    var scrolls = false
    /// What just changed: `quadro.variável` or the id of a heap block.
    var lit: Set<String> = []

    private var mono: CGFloat { max(size * 0.76, Theme.minimumSize) }
    /// The drawing's spacing grows with its text.
    private var zoom: CGFloat { mono / 13 }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title = step.title {
                Text(MarkdownText.attributed(title, size: max(size * 0.82, Theme.minimumSize)))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if scrolls {
                OverflowHorizontalScroll { columns.padding(.bottom, 12) }
            } else {
                columns
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private var columns: some View {
        HStack(alignment: .top, spacing: 64 * zoom) {
            VStack(alignment: .leading, spacing: 8) {
                LabelText(lang.t("Stack", "Pilha"))
                ForEach(step.frames, id: \.name) { frame($0) }
            }
            .fixedSize()
            if showsHeap {
                VStack(alignment: .leading, spacing: 8) {
                    LabelText("Heap")
                    if step.heap.isEmpty {
                        Text(lang.t("empty", "vazio")).font(.system(size: mono)).foregroundStyle(Theme.secondary)
                    }
                    ForEach(step.heap, id: \.id) { block($0) }
                }
                .fixedSize()
            }
        }
        // The loop of the arrow that leaves from and arrives at the stack. A `Spacer` here would
        // add the 64 pt of spacing to every drawing, which shrank or scrolled with room to spare.
        .padding(.trailing, showsHeap ? 0 : 28 * zoom)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlayPreferenceValue(Anchors.self) { anchors in
            GeometryReader { proxy in arrows(anchors, proxy) }
        }
    }

    // MARK: Stack

    private func frame(_ frame: MemoryDiagram.Frame) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(frame.name)
                .font(.system(size: max(mono * 0.9, Theme.minimumSize), weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.secondary)
                .padding(.horizontal, 10 * zoom)
                .padding(.vertical, 5 * zoom)
            ForEach(frame.slots, id: \.name) { slot in
                Divider().overlay(Theme.hairline)
                row(slot, in: frame)
            }
        }
        .frame(minWidth: 150 * zoom, alignment: .leading)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline))
    }

    private func row(_ slot: MemoryDiagram.Slot, in frame: MemoryDiagram.Frame) -> some View {
        let moved = slot.value == .moved
        return HStack(spacing: 12) {
            Text(slot.name)
                .foregroundStyle(moved ? Theme.secondary : Theme.text)
                .strikethrough(moved, color: Theme.secondary)
                // A rounding of the frame's width split "String" into "Strin" and "g": nothing on
                // the row wraps.
                .fixedSize()
            Spacer(minLength: 0)
            switch slot.value {
            case .text(let value):
                Text(value).foregroundStyle(Theme.text).fixedSize()
            case .moved:
                Text(lang.t("moved", "movido")).italic().foregroundStyle(Theme.secondary).fixedSize()
            case .pointer:
                HStack(spacing: 6) {
                    if let note = slot.note {
                        Text(note).font(.system(size: max(mono * 0.8, Theme.minimumSize), design: .monospaced)).foregroundStyle(Theme.secondary)
                            .fixedSize()
                    }
                    Circle()
                        .fill(Theme.link)
                        .frame(width: mono * 0.55, height: mono * 0.55)
                        .anchorPreference(key: Anchors.self, value: .bounds) { ["src:\(frame.name).\(slot.name)": $0] }
                }
            }
        }
        .font(.system(size: mono, design: .monospaced))
        .padding(.horizontal, 10 * zoom)
        .padding(.vertical, 6 * zoom)
        .background(lit.contains("\(frame.name).\(slot.name)") ? Theme.link.opacity(0.2) : .clear)
        // transform, not anchorPreference: this one adds to the dot inside the row; the other would
        // replace the children's value, and the arrow would lose its start.
        .transformAnchorPreference(key: Anchors.self, value: .bounds) { $0["dst:\(frame.name).\(slot.name)"] = $1 }
    }

    // MARK: Heap

    private func block(_ block: MemoryDiagram.HeapBlock) -> some View {
        let cell = mono * 1.55
        return Group {
            if block.freed {
                Text(lang.t("⦻ freed", "⦻ liberado"))
                    .font(.system(size: max(mono * 0.9, Theme.minimumSize)))
                    .foregroundStyle(Theme.fail)
                    .padding(.horizontal, 10 * zoom)
                    .frame(height: cell)
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.fail.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
            } else {
                HStack(spacing: 0) {
                    ForEach(Array(block.cells.enumerated()), id: \.offset) { i, value in
                        if i > 0 { Rectangle().fill(Theme.hairline).frame(width: 1) }
                        Text(value)
                            .font(.system(size: mono, design: .monospaced))
                            .foregroundStyle(Theme.text)
                            .padding(.horizontal, 6 * zoom)
                            .frame(minWidth: cell, minHeight: cell)
                            .anchorPreference(key: Anchors.self, value: .bounds) { ["dst:\(block.id)[\(i)]": $0] }
                    }
                }
                .fixedSize()
                .background(lit.contains(block.id) ? Theme.link.opacity(0.2) : .clear, in: RoundedRectangle(cornerRadius: 4))
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: 4))
                .overlay {
                    if block.orphan {
                        RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.secondary, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    } else {
                        RoundedRectangle(cornerRadius: 4).strokeBorder(lit.contains(block.id) ? Theme.link : Theme.hairline)
                    }
                }
                .opacity(block.orphan ? 0.55 : 1)
            }
            if block.orphan {
                Text(lang.t("waiting for the collector", "à espera do coletor"))
                    .font(.system(size: max(mono * 0.8, Theme.minimumSize)))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize()
            }
        }
        .transformAnchorPreference(key: Anchors.self, value: .bounds) { $0["dst:\(block.id)"] = $1 }
    }

    // MARK: Arrows

    private func arrows(_ anchors: [String: Anchor<CGRect>], _ proxy: GeometryProxy) -> some View {
        let links: [(id: String, arrow: MemoryArrow, dangling: Bool)] = step.frames.flatMap { frame in
            frame.slots.compactMap { slot in
                guard case .pointer(let target) = slot.value,
                      let src = anchors["src:\(frame.name).\(slot.name)"], let dst = anchors["dst:\(target)"] else { return nil }
                let freed = step.heap.first { $0.id == target }?.freed ?? false
                let kind: MemoryArrow.Target = target.contains(".") ? .stack : target.contains("[") ? .cell : .block
                return ("\(frame.name).\(slot.name)", MemoryArrow(from: proxy[src], to: proxy[dst], kind: kind, zoom: zoom), freed)
            }
        }
        return ZStack {
            ForEach(links, id: \.id) { link in
                link.arrow
                    .stroke(link.dangling ? Theme.fail : Theme.link,
                            style: StrokeStyle(lineWidth: 1.5 * zoom, lineCap: .round, lineJoin: .round, dash: link.dangling ? [4, 3] : []))
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: VoiceOver

    private var spoken: String {
        var parts: [String] = []
        if let title = step.title { parts.append(MarkdownText.plain(title)) }
        for frame in step.frames {
            let slots = frame.slots.map { slot -> String in
                switch slot.value {
                case .text(let value): lang.t("\(slot.name) is \(value)", "\(slot.name) vale \(value)")
                case .moved: lang.t("\(slot.name) was moved", "\(slot.name) foi movido")
                case .pointer(let target): lang.t("\(slot.name) points to ", "\(slot.name) aponta para ") + Self.spoken(target, lang)
                }
            }
            parts.append(lang.t("Frame \(frame.name): ", "Quadro \(frame.name): ") + slots.joined(separator: ", "))
        }
        for block in step.heap {
            parts.append(block.freed
                ? lang.t("On the heap, \(block.id) was freed", "No heap, \(block.id) foi liberado")
                : lang.t("On the heap, ", "No heap, ") + "\(block.id): \(block.cells.joined(separator: " "))")
        }
        return parts.joined(separator: ". ")
    }

    /// `a[4]` is read as "a, from cell 5 on", counting from one as people speak.
    private static func spoken(_ target: String, _ lang: AppLanguage) -> String {
        guard let open = target.firstIndex(of: "["), let index = Int(target[target.index(after: open)...].dropLast()) else {
            return target
        }
        return "\(target[..<open]), " + lang.t("from cell \(index + 1)", "a partir da célula \(index + 1)")
    }
}

/// From the dot to the target. On a heap block, the arrow arrives from the left; on a cell, from
/// below, to show that the pointer starts in the middle of the block. On the stack, it leaves from
/// the right of the frame, loops around, and arrives from the right of the pointed-at row, in its
/// lower half: in the middle it would land on the dot that the row's own arrow leaves from.
private struct MemoryArrow: Shape {
    enum Target { case block, cell, stack }

    var from: CGRect
    var to: CGRect
    let kind: Target
    let zoom: CGFloat

    /// The same arrow moves to the new target when the pointer changes from one step to the other.
    var animatableData: AnimatablePair<CGRect.AnimatableData, CGRect.AnimatableData> {
        get { AnimatablePair(from.animatableData, to.animatableData) }
        set {
            from.animatableData = newValue.first
            to.animatableData = newValue.second
        }
    }

    func path(in _: CGRect) -> Path {
        let start = CGPoint(x: from.midX, y: from.midY)
        var path = Path()
        path.move(to: start)
        let end: CGPoint
        // The direction the arrow is moving in as it arrives, for drawing the head.
        let direction: CGVector
        switch kind {
        case .stack:
            end = CGPoint(x: to.maxX + 2, y: to.midY + to.height * 0.3)
            let bulge = max(start.x, end.x) + 34 * zoom
            path.addCurve(to: end, control1: CGPoint(x: bulge, y: start.y), control2: CGPoint(x: bulge, y: end.y))
            direction = CGVector(dx: -1, dy: 0)
        case .cell:
            end = CGPoint(x: to.midX, y: to.maxY + 2)
            let drop = max(28, start.y - end.y + 28) * zoom
            path.addCurve(to: end, control1: CGPoint(x: start.x + 40 * zoom, y: start.y), control2: CGPoint(x: end.x, y: end.y + drop))
            direction = CGVector(dx: 0, dy: -1)
        case .block:
            end = CGPoint(x: to.minX - 2, y: to.midY)
            let dx = max(24, (end.x - start.x) / 2)
            path.addCurve(to: end, control1: CGPoint(x: start.x + dx, y: start.y), control2: CGPoint(x: end.x - dx, y: end.y))
            direction = CGVector(dx: 1, dy: 0)
        }
        // The head: two short lines opening backwards from where the arrow arrives.
        let size = 6 * zoom
        let back = CGPoint(x: end.x - direction.dx * size, y: end.y - direction.dy * size)
        let side = CGVector(dx: -direction.dy * size * 0.7, dy: direction.dx * size * 0.7)
        path.move(to: CGPoint(x: back.x + side.dx, y: back.y + side.dy))
        path.addLine(to: end)
        path.addLine(to: CGPoint(x: back.x - side.dx, y: back.y - side.dy))
        return path
    }
}
