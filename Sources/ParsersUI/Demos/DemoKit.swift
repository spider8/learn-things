import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

// Pieces shared by the guide's diagrams: token cards, trees, step controls and inputs.

/// The text scale inside a diagram: the one its width allows, not the ⌘+ one, which by itself would
/// overflow the tables and trees. It goes in `\.textScale`, so everything that already follows the
/// text scale follows it here too.
enum DemoFit {
    static let limit: CGFloat = 1.3
    /// The narrowest column in which every diagram fits at scale 1.
    static let narrowest: CGFloat = 388

    /// `design` is the width at which the content fits comfortably at scale 1. With larger text the
    /// diagram gives up the slack and grows sooner, up to the requested scale: it only stays
    /// smaller than that when not even stacked panels would fit.
    static func scale(width: CGFloat, design: CGFloat, textScale: CGFloat) -> CGFloat {
        let asked = max(textScale, 1)
        let fit = width * min(asked, limit) / design
        return min(max(fit, min(asked, width / narrowest), 1), limit * asked)
    }
}

extension EnvironmentValues {
    /// The diagram's width measured at the usual size, without the magnification: each one uses it
    /// to decide between side-by-side and stacked panels.
    @Entry var demoRoom: CGFloat = 720
}

private struct DemoFitReader: ViewModifier {
    @Environment(\.textScale) private var textScale
    let design: CGFloat
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        let scale = DemoFit.scale(width: width, design: design, textScale: textScale)
        content
            .environment(\.textScale, scale)
            .environment(\.demoRoom, width > 0 ? width / scale : 720)
            // Without the zero minimum, whatever didn't fit at the previous width holds the column
            // open and the measurement never gets down to the point where the panels stack.
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

extension View {
    /// Puts the diagram at the scale its width allows.
    func fitsDemo(design: CGFloat) -> some View { modifier(DemoFitReader(design: design)) }
}

extension ControlSize {
    /// A diagram's buttons and controls, which follow the text in two steps.
    static func demo(_ scale: CGFloat) -> ControlSize { scale >= 1.2 ? .regular : .small }
}

extension View {
    /// The `.demo` of a segmented `Picker`. The `id` rebuilds the control when the step changes:
    /// with `controlSize` alone, AppKit changes the height and keeps the previous font size.
    func segmentedSize(_ scale: CGFloat) -> some View {
        // The `id` goes inside the stack: on its own, it would repeat among the options of a
        // `ViewThatFits`, which crashes.
        ZStack { controlSize(.demo(scale)).id(ControlSize.demo(scale)) }
    }
}

/// The color of each node or token category, like the guide's k-* classes.
enum KindColor {
    static func of(_ kind: String) -> Color {
        switch kind {
        case "num": TokenPalette.number
        case "op": TokenPalette.op
        case "id": TokenPalette.identifier
        case "kw": TokenPalette.keyword
        case "nt": TokenPalette.nonterminal
        case "punct": TokenPalette.punctuation
        case "err", "bad": Theme.fail
        default: Theme.secondary
        }
    }

    static func of(_ token: GuideToken) -> Color {
        switch token.type {
        case .num: TokenPalette.number
        case .op: TokenPalette.op
        case .id: TokenPalette.identifier
        case .lparen, .rparen: TokenPalette.punctuation
        case .bad: Theme.fail
        case .eof: Theme.secondary
        }
    }
}

/// Panel label: all caps, with an optional dimmer comment.
struct PanelLabel: View {
    @Environment(\.textScale) private var scale
    let title: String
    var note: String?

    init(_ title: String, note: String? = nil) {
        self.title = title
        self.note = note
    }

    var body: some View {
        if let note {
            // In a narrow column the note moves down; the panel's name is never truncated.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    LabelText(title).fixedSize()
                    noteText(note).lineLimit(1)
                }
                VStack(alignment: .leading, spacing: 3) {
                    LabelText(title, lines: 2)
                    noteText(note).fixedSize(horizontal: false, vertical: true)
                }
            }
        } else {
            LabelText(title, lines: 2)
        }
    }

    private func noteText(_ note: String) -> some View {
        Text(note)
            .font(.system(size: 11 * min(scale, 1.4)))
            .foregroundStyle(Theme.secondary)
    }
}

struct TokenChip: View {
    enum State { case normal, done, current }

    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let text: String
    let token: GuideToken?
    let customCaption: String?
    let color: Color
    var state: State = .normal

    init(_ token: GuideToken, caption: String? = nil, state: State = .normal) {
        text = token.display
        self.token = token
        self.customCaption = caption
        color = KindColor.of(token)
        self.state = state
    }

    init(text: String, caption: String, color: Color, state: State = .normal) {
        self.text = text
        self.token = nil
        self.customCaption = caption
        self.color = color
        self.state = state
    }

    private var resolvedCaption: String {
        customCaption ?? token?.kindLabel(for: app.language) ?? ""
    }

    var body: some View {
        VStack(spacing: 1) {
            Text(text)
                .font(Theme.scaled(14, scale: scale, maxFactor: 1.3, weight: .semibold, design: .monospaced))
            Text(resolvedCaption)
                .font(Theme.scaled(10, scale: scale, maxFactor: 1.3, weight: .medium, design: .monospaced))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).strokeBorder(color.opacity(0.55)))
        .overlay {
            if state == .current {
                RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.link, lineWidth: 2).padding(-3)
            }
        }
        .opacity(state == .done ? 0.38 : 1)
    }
}

/// An input's tokens, with the consumed ones dimmed and the next one marked.
struct TokenStrip: View {
    @Environment(\.textScale) private var scale
    let tokens: [GuideToken]
    var position: Int?
    var finished = false
    var caption: (Int, GuideToken) -> String? = { _, _ in nil }

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(Array(tokens.enumerated()), id: \.offset) { i, token in
                TokenChip(token, caption: caption(i, token), state: state(i))
            }
        }
        .frame(minHeight: 40 * scale, alignment: .topLeading)
        .motionSafeAnimation(.easeOut(duration: 0.15), value: position)
    }

    private func state(_ i: Int) -> TokenChip.State {
        guard let position else { return .normal }
        if finished || i < position { return .done }
        return i == position ? .current : .normal
    }
}

/// Lays out the subviews in lines, wrapping when the width runs out.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    /// Pieces of different heights on the same line are centered, not top-aligned.
    var centered = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for (i, size) in row.items {
                subviews[i].place(at: CGPoint(x: x, y: centered ? y + (row.height - size.height) / 2 : y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    /// The baseline is the first subview's, to align with a label beside it.
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGFloat? {
        guard guide == .firstTextBaseline, let first = subviews.first else { return nil }
        return bounds.minY + first.dimensions(in: .unspecified)[.firstTextBaseline]
    }

    private struct Row { var items: [(Int, CGSize)] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = [Row()]
        for i in subviews.indices {
            var size = subviews[i].sizeThatFits(.unspecified)
            // A piece wider than the whole line, like a 60-letter name, went past the card's edge.
            if size.width > width + 0.5 { size = subviews[i].sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            let extra = rows[rows.count - 1].items.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + extra > width, !rows[rows.count - 1].items.isEmpty {
                rows.append(Row())
            }
            let gap: CGFloat = rows[rows.count - 1].items.isEmpty ? 0 : spacing
            rows[rows.count - 1].items.append((i, size))
            rows[rows.count - 1].width += size.width + gap
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows
    }
}

/// A forest drawn as in the guide: boxes colored by node type, linked by edges. The drawing grows
/// to fill the space it has, a bit beyond the surrounding text, and only scrolls sideways when it
/// doesn't fit even shrunk down to 10 pt.
struct TreeView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    let roots: [GuideTree]
    var fresh: Set<Int> = []
    /// The drawing's name for the screen reader, which reads the nodes next.
    var name: String?
    var empty: String?
    /// The size (from `size(of:)`) of the largest forest that can appear here. In a step-by-step,
    /// the scale and height come from it, and the tree doesn't change size at each step.
    var reserving = CGSize.zero
    /// The node the pointer is on or that was clicked, to highlight what corresponds to it elsewhere.
    var point: ((Int?) -> Void)?

    private static let pad: CGFloat = 11

    var body: some View {
        let layout = TreeLayout(roots: roots)
        let own = Self.padded(layout.size)
        let natural = CGSize(width: max(own.width, reserving.width), height: max(own.height, reserving.height))
        VStack(alignment: .leading, spacing: 0) {
            if natural.width > 0 {
                FitDiagram(
                    natural: natural, maxHeight: pane.height(0.5, atLeast: 260),
                    readable: hasTags ? 1 : Theme.minimumSize / 13, upTo: scale * 1.25
                ) { zoom in
                    drawing(layout, zoom: zoom)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
                .defaultScrollAnchor(.center)
                .overlay(alignment: .topLeading) { if roots.isEmpty { emptyText } }
            } else {
                emptyText
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .motionSafeAnimation(.easeOut(duration: 0.2), value: roots)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name ?? app.t("Tree", "Árvore"))
        .accessibilityValue(roots.isEmpty ? emptyMessage : roots.map(\.outline).joined(separator: "; "))
    }

    /// The size, margins included, of the largest of the forests.
    static func size(of forests: [[GuideTree]]) -> CGSize {
        forests.reduce(into: .zero) { largest, roots in
            let size = padded(TreeLayout(roots: roots).size)
            largest = CGSize(width: max(largest.width, size.width), height: max(largest.height, size.height))
        }
    }

    private static func padded(_ size: CGSize) -> CGSize {
        size == .zero ? .zero : CGSize(width: size.width + 2 * pad, height: size.height + 2 * pad)
    }

    /// The labels above the node name are already 10 pt: with them the tree doesn't shrink.
    private var hasTags: Bool {
        func tagged(_ tree: GuideTree) -> Bool { tree.tag != nil || tree.children.contains(where: tagged) }
        return roots.contains(where: tagged)
    }

    private var emptyMessage: String { empty ?? app.t("no nodes yet", "nenhum nó ainda") }

    private var emptyText: some View {
        Text(emptyMessage)
            .font(.system(size: 12 * scale, design: .monospaced))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func drawing(_ layout: TreeLayout, zoom: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            Canvas { ctx, _ in
                for edge in layout.edges {
                    var path = Path()
                    path.move(to: edge.from)
                    path.addLine(to: edge.to)
                    ctx.stroke(
                        path.applying(CGAffineTransform(scaleX: zoom, y: zoom)),
                        with: .color(Theme.edge),
                        style: StrokeStyle(lineWidth: 1.4 * zoom, dash: edge.dashed ? [4 * zoom, 3 * zoom] : [])
                    )
                }
            }
            ForEach(layout.nodes) { node in
                TreeNodeBox(node: node, fresh: fresh.contains(node.id), zoom: zoom)
                    .modifier(PointedNode(id: node.id, point: point))
                    .offset(x: node.frame.minX * zoom, y: node.frame.minY * zoom)
            }
        }
        .frame(width: layout.size.width * zoom, height: layout.size.height * zoom, alignment: .topLeading)
        .padding(Self.pad * zoom)
    }
}

private struct PointedNode: ViewModifier {
    let id: Int
    let point: ((Int?) -> Void)?

    func body(content: Content) -> some View {
        if let point {
            content.onHover { point($0 ? id : nil) }.onTapGesture { point(id) }
        } else {
            content
        }
    }
}

private struct TreeNodeBox: View {
    let node: TreeLayout.Node
    let fresh: Bool
    let zoom: CGFloat

    var body: some View {
        let t = node.tree
        let color = KindColor.of(t.kind)
        let ghost = t.cls == "is-ghost"
        let shape = RoundedRectangle(cornerRadius: 5 * zoom)
        VStack(spacing: 2 * zoom) {
            if let tag = t.tag {
                Text(tag)
                    .font(.system(size: 10 * zoom, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
            }
            Text(t.label)
                .font(.system(size: 13 * zoom, weight: .semibold, design: .monospaced))
                .foregroundStyle(color)
        }
        .lineLimit(1)
        .fixedSize()
        .frame(width: node.width * zoom, height: node.height * zoom)
        .background(Theme.node.mix(with: color, by: fresh ? 0.28 : ghost ? 0.05 : 0.09), in: shape)
        .overlay(shape.strokeBorder(color, style: StrokeStyle(lineWidth: (fresh ? 2.4 : 1.3) * zoom, dash: ghost ? [4 * zoom, 3 * zoom] : [])))
        .overlay(alignment: .topLeading) {
            if let badge = t.badge {
                Text("\(badge)")
                    .font(.system(size: 10 * zoom, weight: .bold, design: .monospaced))
                    .foregroundStyle(Theme.node)
                    .frame(width: 18 * zoom, height: 18 * zoom)
                    .background(Theme.text, in: Circle())
                    .offset(x: -9 * zoom, y: -9 * zoom)
            }
        }
        .opacity(t.cls == "is-dim" ? 0.6 : 1)
        .scaleEffect(fresh ? 1.04 : 1)
    }
}

/// The guide's step buttons: start, previous, play, next, scrubber and count, with the step's
/// message below.
struct StepperBar: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Binding var index: Int
    let count: Int
    let message: String
    var kind: StepKind = .other
    /// The other steps' messages: room for the longest is reserved, and the drawing below doesn't jump.
    var reserving: [String] = []

    @State private var playing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Button { togglePlay() } label: {
                    Label(
                        playing ? app.t("Pause", "Pausar") : app.t("Play", "Reproduzir"),
                        systemImage: playing ? "pause.fill" : "play.fill"
                    )
                        .frame(minWidth: 82 * scale)
                }
                .buttonStyle(.borderedProminent)
                ControlGroup {
                    Button { go(0) } label: { Image(systemName: "backward.end.fill") }
                        .help(app.t("Back to start", "Voltar ao início"))
                        .accessibilityLabel(app.t("Back to start", "Voltar ao início"))
                        .disabled(index == 0)
                    Button { go(index - 1) } label: { Image(systemName: "backward.frame.fill") }
                        .help(app.t("Previous step", "Passo anterior"))
                        .accessibilityLabel(app.t("Previous step", "Passo anterior"))
                        .disabled(index == 0)
                    Button { go(index + 1) } label: { Image(systemName: "forward.frame.fill") }
                        .help(app.t("Next step", "Próximo passo"))
                        .accessibilityLabel(app.t("Next step", "Próximo passo"))
                        .disabled(index >= count - 1)
                }
                .fixedSize()
                Slider(
                    value: Binding(get: { Double(index) }, set: { playing = false; index = Int($0.rounded()) }),
                    in: 0...Double(max(1, count - 1)),
                    step: 1
                )
                .accessibilityLabel(app.t("Step", "Passo"))
                .accessibilityValue(app.t("\(min(index + 1, count)) of \(count)", "\(min(index + 1, count)) de \(count)"))
                .disabled(count < 2)
                Text("\(min(index + 1, count)) / \(count)")
                    .font(.system(size: 11 * scale, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(minWidth: 52 * scale, alignment: .trailing)
            }
            .controlSize(.demo(scale))

            StepMessage(html: message, kind: kind, reserving: reserving)
        }
        .task(id: playing) {
            guard playing else { return }
            if index >= count - 1 { index = 0 }
            while playing, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(1150))
                guard playing, !Task.isCancelled else { break }
                if index >= count - 1 { playing = false } else { index += 1 }
            }
        }
        .onChange(of: count) { playing = false }
    }

    private func go(_ i: Int) {
        playing = false
        index = max(0, min(count - 1, i))
    }

    private func togglePlay() {
        playing.toggle()
    }
}

/// What just happened in a diagram, with room for the longest message reserved.
struct StepMessage: View {
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.appLanguage) private var language
    let html: String
    var kind: StepKind = .other
    var reserving: [String] = []

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(kind == .error ? "✗" : kind == .accept ? "✓" : "▸")
                .font(.system(size: 13 * scale, weight: .bold, design: .monospaced))
                .foregroundStyle(kind == .error ? Theme.fail : kind == .accept ? Theme.pass : Theme.link)
                .accessibilityLabel(kind == .error ? language.t("Error", "Erro") : language.t("Accepted", "Aceito"))
                .accessibilityHidden(kind != .error && kind != .accept)
            ZStack(alignment: .topLeading) {
                ForEach(longest, id: \.self) { GuideText(html: $0, size: 14).hidden() }
                GuideText(html: html, size: 14)
            }
        }
        // At narrow widths the message takes two lines in half of the steps: their space is always
        // reserved, so the rest doesn't jump.
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, minHeight: (room < 600 ? 62 : 44) * scale, alignment: .leading)
        .inset()
    }

    /// Only the three longest: one of them is the one that takes the most lines.
    private var longest: [String] { Array(Set(reserving).sorted { ($0.count, $0) > ($1.count, $1) }.prefix(3)) }
}

/// The diagrams' input field, monospaced, with ready-made examples beside it.
struct DemoInput: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Binding var text: String
    var presets: [String] = []
    var label: String?
    /// How far the figure reads, written in the field. Without it, it reads everything, or says the
    /// text is too long.
    var limit: TypingLimit?

    private var resolvedLabel: String { label ?? app.t("Input", "Entrada") }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !presets.isEmpty {
                // Many examples wrap instead of widening the diagram.
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    LabelText(app.t("input", "entrada"), tracking: 1).fixedSize()
                    FlowLayout(spacing: 6) {
                        ForEach(presets, id: \.self) { preset in
                            Button(preset) { text = preset }
                                .buttonStyle(ChipStyle(selected: preset == text))
                        }
                    }
                }
            }
            Group {
                if let limit { LimitedField($text, upTo: limit, countsBeside: true) { field($0) } } else { field($text) }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .inset()
            .overlay(RoundedRectangle(cornerRadius: Theme.insetRadius).strokeBorder(Theme.hairline))
        }
    }

    private func field(_ text: Binding<String>) -> some View {
        TextField(resolvedLabel, text: text)
            .textFieldStyle(.plain)
            .font(.system(size: 15 * scale, design: .monospaced))
            .foregroundStyle(Theme.text)
            .autocorrectionDisabled()
            .accessibilityLabel(resolvedLabel)
    }
}

struct ChipStyle: ButtonStyle {
    @Environment(\.textScale) private var scale
    var selected = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11.5 * scale, design: .monospaced))
            .foregroundStyle(selected ? Theme.text : Theme.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(selected ? AnyShapeStyle(Theme.link.opacity(0.28)) : AnyShapeStyle(Theme.fillHover), in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Capsule())
    }
}

/// The input with a mark where the parser stopped, and the message.
struct SyntaxFailure: View {
    let source: String
    let error: GuideParseError

    var body: some View {
        MarkedInput(input: source, stopped: error.at, message: RichText.plain(error.message), size: 13)
            .modifier(FailureBox())
    }
}

/// A diagram that didn't run: input too long or an engine that ran past the time limit. It takes
/// the result's place, in the same style as the syntax error.
struct DemoFailure: View {
    let message: String

    var body: some View {
        Text(message)
            .foregroundStyle(Theme.fail)
            .modifier(FailureBox())
    }
}

private struct FailureBox: ViewModifier {
    @Environment(\.textScale) private var scale

    func body(content: Content) -> some View {
        content
            .font(.system(size: 13 * scale, design: .monospaced))
            .textSelection(.enabled)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .tinted(Theme.fail)
    }
}

/// A panel inside a diagram.
struct DemoPanel<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .inset()
    }
}
