import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// The map of grammar classes: nested regions, from LR(0) up to all context-free ones, with the
/// LL(1) band cutting across. Choosing a class, with the buttons or by clicking the region, shows
/// what defines it and a grammar that only fits from there on.
struct GrammarClassesDemo: View {
    @Environment(CourseModel.self) private var app
    let demo: GuideDemo
    @State private var selected = "lr1"
    @State private var hovered: String?
    @Environment(\.appearanceName) private var appearance
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.pane) private var pane

    /// A class's region in the map SVG (viewBox 680 × 420). What the class is and the example come
    /// from `demos.json`, by the same `id`.
    private struct Region {
        let id: String
        let frame: CGRect
        let radius: CGFloat
    }

    private static let mapSize = CGSize(width: 680, height: 420)
    /// The smallest readable zoom: the map's smallest text is 11 pt.
    private static let readable = Theme.minimumSize / 11

    // From the outer region to the inner one, and the LL(1) band last, as in the SVG.
    private static let regions = [
        Region(id: "cfg", frame: CGRect(x: 8, y: 8, width: 664, height: 404), radius: 10),
        Region(id: "unamb", frame: CGRect(x: 28, y: 46, width: 600, height: 340), radius: 10),
        Region(id: "lr1", frame: CGRect(x: 48, y: 84, width: 500, height: 278), radius: 10),
        Region(id: "lalr", frame: CGRect(x: 68, y: 122, width: 350, height: 224), radius: 10),
        Region(id: "slr", frame: CGRect(x: 88, y: 160, width: 240, height: 170), radius: 10),
        Region(id: "lr0", frame: CGRect(x: 108, y: 198, width: 130, height: 116), radius: 10),
        Region(id: "ll1", frame: CGRect(x: 150, y: 240, width: 372, height: 46), radius: 23),
    ]

    var body: some View {
        let classes = app.demos.grammarClasses.classes
        // With enough width, the map sits next to the class text, not a screen away. Only worth it
        // if it fits whole in the column, without scrolling.
        let share: CGFloat = 0.57
        let wide = room >= 860 && (room * scale - 24) * share >= Self.mapSize.width * Self.readable
        Columns(split: .fraction(share), spacing: wide ? 24 : 14, stacked: !wide) {
            map
            VStack(alignment: .leading, spacing: 14) {
                FlowLayout(spacing: 6) {
                    ForEach(classes) { cls in
                        Button(cls.title) { selected = cls.id }
                            .buttonStyle(ChipStyle(selected: cls.id == selected))
                            .accessibilityAddTraits(cls.id == selected ? .isSelected : [])
                    }
                }
                if let current = classes.first(where: { $0.id == selected }) ?? classes.first {
                    detail(current, stacked: wide || room < 560)
                }
            }
        }
    }

    private func detail(_ current: GrammarClasses.Class, stacked: Bool) -> some View {
        // The original's 5 : 6 columns, fixed so the text doesn't jump in width between classes.
        Columns(split: .fraction(5 / 11), spacing: stacked ? 14 : 24, stacked: stacked) {
            VStack(alignment: .leading, spacing: 6) {
                Text(current.title)
                    .font(.system(size: 15 * scale, weight: .bold, design: .monospaced))
                    .foregroundStyle(Theme.text)
                Text(current.text)
                    .font(.system(size: 13.5 * scale))
                    .lineSpacing(3)
                    .foregroundStyle(Theme.prose)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            CodeBlock(snippet: CodeSnippet(guideGrammar: current.grammar), size: 11.5)
                .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .frame(minHeight: 136 * scale, alignment: .top)
        .padding(.top, 14)
        .overlay(alignment: .top) {
            DashedRule().frame(height: 1)
        }
    }

    /// The usual map, or, in a column where it would only fit cropped or unreadable, the same map upright.
    @ViewBuilder private var map: some View {
        if room * scale < Self.mapSize.width * Self.readable {
            tallMap
        } else if let svg = demo.svg, let image = SVGCache.image(svg, appearance: appearance) {
            FitDiagram(natural: Self.mapSize, maxHeight: pane.height(0.6, atLeast: 380), readable: Self.readable) { zoom in
                Image(nsImage: image)
                    .resizable()
                    .overlay { regionPicker(Self.regions, scale: zoom) }
            }
            .accessibilityElement()
            .accessibilityLabel(app.demos.grammarClasses.label)
        }
    }

    private static let tallSize = CGSize(width: 356, height: 372)

    private static let tallRegions = [
        Region(id: "cfg", frame: CGRect(x: 2, y: 2, width: 352, height: 368), radius: 10),
        Region(id: "unamb", frame: CGRect(x: 12, y: 32, width: 332, height: 308), radius: 10),
        Region(id: "lr1", frame: CGRect(x: 22, y: 62, width: 312, height: 234), radius: 10),
        Region(id: "lalr", frame: CGRect(x: 32, y: 92, width: 226, height: 194), radius: 10),
        Region(id: "slr", frame: CGRect(x: 42, y: 122, width: 176, height: 154), radius: 10),
        Region(id: "lr0", frame: CGRect(x: 52, y: 152, width: 116, height: 114), radius: 10),
        Region(id: "ll1", frame: CGRect(x: 88, y: 200, width: 234, height: 40), radius: 20),
    ]

    private var tallMap: some View {
        FitDiagram(natural: Self.tallSize, maxHeight: pane.height(0.6, atLeast: 380), readable: Self.readable, upTo: scale * 1.25) { zoom in
            ZStack(alignment: .topLeading) {
                ForEach(Self.tallRegions, id: \.id) { region in
                    let lane = region.id == "ll1"
                    let shape = RoundedRectangle(cornerRadius: region.radius * zoom, style: .circular)
                    shape.fill(lane ? TokenPalette.identifier.opacity(0.16) : TokenPalette.nonterminal.opacity(0.07))
                        .overlay(shape.stroke(lane ? TokenPalette.identifier : TokenPalette.nonterminal.opacity(0.5), style: StrokeStyle(lineWidth: 1.4 * zoom, dash: lane ? [6 * zoom, 4 * zoom] : [])))
                        .frame(width: region.frame.width * zoom, height: region.frame.height * zoom)
                        .offset(x: region.frame.minX * zoom, y: region.frame.minY * zoom)
                }
                name(app.t("All context-free grammars", "Todas as gramáticas livres de contexto"), x: 12, y: 9, zoom: zoom)
                name(app.t("Unambiguous", "Não ambíguas"), x: 22, y: 39, zoom: zoom)
                name("LR(1)", x: 32, y: 69, zoom: zoom)
                name("LALR(1)", x: 42, y: 99, zoom: zoom)
                note("yacc, Bison", x: 106, y: 100, zoom: zoom)
                name("SLR(1)", x: 52, y: 129, zoom: zoom)
                name("LR(0)", x: 62, y: 159, zoom: zoom)
                name("LL(1)", x: 270, y: 212, zoom: zoom, color: TokenPalette.identifier)
                note(app.t("unambiguous, outside LR(1):\nmore lookahead or generalized parser", "sem ambiguidade, mas fora de LR(1):\nmais lookahead ou parser generalizado"), x: 22, y: 301, zoom: zoom)
                note(app.t("ambiguous: only Earley, GLR, GLL, and CYK", "ambíguas: só Earley, GLR, GLL e CYK"), x: 12, y: 346, zoom: zoom)
            }
            .frame(width: Self.tallSize.width * zoom, height: Self.tallSize.height * zoom, alignment: .topLeading)
            .overlay { regionPicker(Self.tallRegions, scale: zoom) }
        }
        .accessibilityElement()
        .accessibilityLabel(app.demos.grammarClasses.label)
    }

    private func name(_ text: String, x: CGFloat, y: CGFloat, zoom: CGFloat, color: Color = Theme.text) -> some View {
        Text(text).font(.system(size: 13 * zoom, weight: .bold, design: .monospaced)).foregroundStyle(color).fixedSize().offset(x: x * zoom, y: y * zoom)
    }

    private func note(_ text: String, x: CGFloat, y: CGFloat, zoom: CGFloat) -> some View {
        Text(text).font(.system(size: 11 * zoom, design: .monospaced)).foregroundStyle(Theme.secondary).fixedSize().offset(x: x * zoom, y: y * zoom)
    }

    private func regionPicker(_ regions: [Region], scale: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if let hovered, hovered != selected, let region = regions.first(where: { $0.id == hovered }) {
                outline(region, scale: scale, width: 2.2)
            }
            if let region = regions.first(where: { $0.id == selected }) {
                outline(region, scale: scale, width: 3)
            }
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { location in
                    if let id = region(at: location, in: regions, scale: scale) { selected = id }
                }
                .onContinuousHover { phase in
                    if case .active(let location) = phase {
                        hovered = region(at: location, in: regions, scale: scale)
                    } else {
                        hovered = nil
                    }
                }
        }
    }

    private func outline(_ region: Region, scale: CGFloat, width: CGFloat) -> some View {
        let lane = region.id == "ll1"
        return RoundedRectangle(cornerRadius: region.radius * scale, style: .circular)
            .stroke(lane ? TokenPalette.identifier : TokenPalette.nonterminal, lineWidth: width)
            .frame(width: region.frame.width * scale, height: region.frame.height * scale)
            .offset(x: region.frame.minX * scale, y: region.frame.minY * scale)
            .allowsHitTesting(false)
    }

    /// The topmost region at the point: the LL(1) band, then from the smallest to the largest.
    private func region(at point: CGPoint, in regions: [Region], scale: CGFloat) -> String? {
        guard scale > 0 else { return nil }
        let p = CGPoint(x: point.x / scale, y: point.y / scale)
        return regions.reversed().first { $0.frame.contains(p) }?.id
    }
}
