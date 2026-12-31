import LearnCore
import LearnUI
import SwiftUI

/// Three positioned boxes, with C inside A and B a sibling of A, coming after it. The test compares
/// the 60 combinations with the order WebKit gave to `document.elementsFromPoint` where the three
/// overlap.
struct StackingSketch {
    enum Sheet: String { case a = "A", b = "B", c = "C" }

    /// `nil` is `auto`.
    var a: Int? = 1
    var b = 2
    var c: Int? = 9999

    /// A `z-index` other than `auto` on a positioned box establishes a stacking context.
    var isContext: Bool { a != nil }

    /// From back to front. In a context, C sits right above A and goes wherever A goes.
    var order: [Sheet] {
        guard let a else { return (c ?? 0) > b ? [.a, .b, .c] : [.a, .c, .b] }
        return b >= a ? [.a, .c, .b] : [.b, .a, .c]
    }

    static func name(_ z: Int?) -> String { z.map(String.init) ?? "auto" }
}

struct StackingFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var sketch = StackingSketch()

    var body: some View {
        VStack(spacing: 16) {
            FlowLayout(spacing: 14) {
                PageLabel("z-index", color: Theme.secondary, size: 12, strong: true, mono: true).frame(minHeight: 20 * scale.figureScale)
                control(.a) { FigurePicker(label: "z-index A", selection: $sketch.a, options: [nil, 0, 1, 2, 3].map { ($0, StackingSketch.name($0)) }) }
                control(.b) { FigurePicker(label: "z-index B", selection: $sketch.b, options: (0...3).map { ($0, "\($0)") }) }
                control(.c) { FigurePicker(label: "z-index C", selection: $sketch.c, options: [nil, 1, 9999].map { ($0, StackingSketch.name($0)) }) }
            }
            FigureWidth { width in
                let wide = width > 560
                let layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 40)) : AnyLayout(VStackLayout(spacing: 20))
                layout {
                    VStack(spacing: 8) {
                        FigureTitle(lang.t("on the page", "na página")).fixedSize()
                        StackedFlat(sketch: sketch, zoom: wide ? 1.25 : 1)
                    }
                    VStack(spacing: 8) {
                        FigureTitle(lang.t("from the side, one sheet per box", "de lado, uma folha por caixa")).fixedSize()
                        StackedSheets(sketch: sketch, zoom: wide ? min((width - 250) / 380, 1.15) : min(width / 330, 1.1))
                    }
                }
            }
            .animation(still ? nil : .smooth(duration: 0.55), value: sketch.order)
            .animation(still ? nil : .smooth(duration: 0.55), value: sketch.isContext)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(lang.t("From back to front: ", "De trás para a frente: ") + sketch.order.map(\.rawValue).joined(separator: ", "))
            FigureNote(note(sketch), reserving: samples.map(note), lines: .center).frame(maxWidth: 560)
        }
    }

    private func control(_ sheet: StackingSketch.Sheet, @ViewBuilder picker: () -> some View) -> some View {
        HStack(spacing: 7) {
            PageLabel(sheet.rawValue, color: .white, size: 12.5, strong: true)
                .frame(width: 20 * scale.figureScale, height: 20 * scale.figureScale)
                .background(sheet.ink, in: RoundedRectangle(cornerRadius: 5))
            picker()
        }
    }

    private var samples: [StackingSketch] {
        [StackingSketch(), StackingSketch(a: 2, b: 2), StackingSketch(a: 3, b: 1), StackingSketch(a: nil), StackingSketch(a: nil, c: 1), StackingSketch(a: nil, b: 1, c: 1)]
    }

    private func note(_ sketch: StackingSketch) -> String {
        let c = StackingSketch.name(sketch.c)
        guard let a = sketch.a else {
            let value = sketch.c ?? 0
            if value > sketch.b {
                return lang.t("With `auto`, A closes no context: C competes with B directly, and \(c) beats \(sketch.b).",
                              "Com `auto`, A não fecha contexto nenhum: C disputa direto com B, e \(c) ganha de \(sketch.b).")
            }
            return value == sketch.b
                ? lang.t("C competes with B directly and ties: B wins, because it comes later in the document.", "C disputa direto com B e empata: ganha B, que vem depois no documento.")
                : lang.t("C competes with B directly, and \(c) loses to \(sketch.b).", "C disputa direto com B, e \(c) perde para \(sketch.b).")
        }
        if a > sketch.b {
            return lang.t("A is above B, \(a) against \(sketch.b), and takes C along, whatever C's value is.", "A está acima de B, \(a) contra \(sketch.b), e leva C junto, qualquer que seja o valor de C.")
        }
        let end = a == sketch.b
            ? lang.t("tied at \(a), and B comes later in the document.", "empatados em \(a), e B vem depois no documento.")
            : lang.t("\(sketch.b) against \(a).", "\(sketch.b) contra \(a).")
        return lang.t("C's \(c) only counts inside A. Outside, B is compared with A: ", "O \(c) de C só vale dentro de A. Do lado de fora, B se compara com A: ") + end
    }
}

private extension StackingSketch.Sheet {
    var ink: Color {
        switch self {
        case .a: Color(hex: 0x2F7F86)
        case .b: Color(hex: 0xB4691F)
        case .c: Color(hex: 0xA8488C)
        }
    }

    /// The place on the page.
    var rect: CGRect {
        switch self {
        case .a: CGRect(x: 0, y: 0, width: 100, height: 90)
        case .c: CGRect(x: 22, y: 26, width: 62, height: 48)
        case .b: CGRect(x: 58, y: 48, width: 92, height: 76)
        }
    }

    /// Where the name shows so that no other box can cover it.
    var corner: UnitPoint { self == .b ? .bottomTrailing : .topLeading }
}

private struct StackedFlat: View {
    let sketch: StackingSketch
    let zoom: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(sketch.order.enumerated()), id: \.element) { index, sheet in
                RoundedRectangle(cornerRadius: 3).fill(sheet.ink)
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(.white.opacity(0.75), lineWidth: 1))
                    .overlay(alignment: Alignment(horizontal: sheet.corner == .topLeading ? .leading : .trailing, vertical: sheet.corner == .topLeading ? .top : .bottom)) {
                        PageLabel(sheet.rawValue, color: .white, size: 13, strong: true).padding(.horizontal, 6).padding(.vertical, 3)
                    }
                    .frame(width: sheet.rect.width * zoom, height: sheet.rect.height * zoom)
                    .offset(x: sheet.rect.minX * zoom, y: sheet.rect.minY * zoom)
                    .zIndex(Double(index))
            }
        }
        .frame(width: 150 * zoom, height: 124 * zoom, alignment: .topLeading)
        .padding(10)
        .pagePaper()
    }
}

/// The same boxes seen from the side, each at the height where it is painted, and A's context
/// around what belongs to it.
private struct StackedSheets: View {
    @Environment(\.appLanguage) private var lang
    let sketch: StackingSketch
    let zoom: CGFloat

    private nonisolated static let gap: CGFloat = 52
    private static let size = CGSize(width: 330, height: 178)

    var body: some View {
        let order = sketch.order
        let level = { (sheet: StackingSketch.Sheet) in CGFloat(order.firstIndex(of: sheet) ?? 0) }
        PageBoard(Self.size.width * zoom, Self.size.height * zoom) {
            ContextHull(low: level(.a), high: level(.a) + 1, zoom: zoom)
                .fill(StackingSketch.Sheet.a.ink.opacity(0.16))
                .overlay(ContextHull(low: level(.a), high: level(.a) + 1, zoom: zoom).stroke(StackingSketch.Sheet.a.ink, style: StrokeStyle(lineWidth: 1.3, dash: [5, 4])))
                .opacity(sketch.isContext ? 1 : 0)
                .pinned(CGRect(origin: .zero, size: CGSize(width: Self.size.width * zoom, height: Self.size.height * zoom)))
            ForEach(order, id: \.self) { sheet in
                SlantedSheet(rect: sheet.rect, level: level(sheet), zoom: zoom)
                    .fill(sheet.ink.opacity(0.88))
                    .overlay(SlantedSheet(rect: sheet.rect, level: level(sheet), zoom: zoom).stroke(.white.opacity(0.7), lineWidth: 1))
                    .pinned(CGRect(origin: .zero, size: CGSize(width: Self.size.width * zoom, height: Self.size.height * zoom)))
                    .zIndex(Double(level(sheet)))
                label(sheet, z: sheet == .a ? StackingSketch.name(sketch.a) : sheet == .b ? "\(sketch.b)" : StackingSketch.name(sketch.c))
                    .pinned(216 * zoom, Slant.y(62, level(sheet), zoom), .leading)
            }
            PageLabel(lang.t("A's context", "contexto de A"), color: Theme.secondary, size: 11, strong: true)
                .opacity(sketch.isContext ? 1 : 0)
                .pinned(4 * zoom, Slant.y(104, level(.a), zoom) + 3, .topLeading)
        }
    }

    private func label(_ sheet: StackingSketch.Sheet, z: String) -> some View {
        HStack(spacing: 5) {
            PageLabel(sheet.rawValue, color: .white, size: 11.5, strong: true).padding(.horizontal, 5).padding(.vertical, 1).background(sheet.ink, in: RoundedRectangle(cornerRadius: 4))
            PageLabel(z, color: Theme.text, size: 12, strong: true, mono: true)
        }
    }

    /// From the page to the drawing: depth slants to the right, and each level goes up.
    enum Slant {
        static func x(_ x: CGFloat, _ y: CGFloat, _ zoom: CGFloat) -> CGFloat { (12 + x + (124 - y) * 0.42) * zoom }
        static func y(_ y: CGFloat, _ level: CGFloat, _ zoom: CGFloat) -> CGFloat { (112 + y * 0.42 - level * gap) * zoom }
        static func point(_ x: CGFloat, _ y: CGFloat, _ level: CGFloat, _ zoom: CGFloat) -> CGPoint { CGPoint(x: Self.x(x, y, zoom), y: Self.y(y, level, zoom)) }
    }

    private struct SlantedSheet: Shape {
        let rect: CGRect
        var level: CGFloat
        let zoom: CGFloat
        var animatableData: CGFloat { get { level } set { level = newValue } }

        func path(in _: CGRect) -> Path {
            Path { path in
                path.addLines([Slant.point(rect.minX, rect.minY, level, zoom), Slant.point(rect.maxX, rect.minY, level, zoom),
                               Slant.point(rect.maxX, rect.maxY, level, zoom), Slant.point(rect.minX, rect.maxY, level, zoom)])
                path.closeSubpath()
            }
        }
    }

    /// The silhouette of a prism from A's base up to one level above it.
    private struct ContextHull: Shape {
        var low: CGFloat
        var high: CGFloat
        let zoom: CGFloat
        var animatableData: AnimatablePair<CGFloat, CGFloat> { get { .init(low, high) } set { (low, high) = (newValue.first, newValue.second) } }

        func path(in _: CGRect) -> Path {
            let r = StackingSketch.Sheet.a.rect.insetBy(dx: -7, dy: -7), up = high + 0.12, down = low - 0.12
            return Path { path in
                path.addLines([Slant.point(r.minX, r.maxY, down, zoom), Slant.point(r.maxX, r.maxY, down, zoom), Slant.point(r.maxX, r.minY, down, zoom),
                               Slant.point(r.maxX, r.minY, up, zoom), Slant.point(r.minX, r.minY, up, zoom), Slant.point(r.minX, r.maxY, up, zoom)])
                path.closeSubpath()
            }
        }
    }
}
