import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// O mapa das classes de gramática: regiões aninhadas, de LR(0) até todas as livres de
/// contexto, com a faixa de LL(1) atravessando. Escolher uma classe, nos botões ou clicando
/// na região, mostra o que a define e uma gramática que só cabe a partir dali.
struct GrammarClassesDemo: View {
    @Environment(CourseModel.self) private var app
    let demo: GuideDemo
    @State private var selected = "lr1"
    @State private var hovered: String?
    @Environment(\.appearanceName) private var appearance
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.pane) private var pane

    /// A região de uma classe no SVG do mapa (viewBox 680 × 420). O que a classe é e o
    /// exemplo vêm de `demos.json`, pelo mesmo `id`.
    private struct Region {
        let id: String
        let frame: CGRect
        let radius: CGFloat
    }

    private static let mapSize = CGSize(width: 680, height: 420)
    /// O menor zoom legível: o menor texto do mapa tem 11 pt.
    private static let readable = Theme.minimumSize / 11

    // Da região de fora para a de dentro, e a faixa de LL(1) por último, como no SVG.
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
        // Com largura, o mapa fica ao lado do texto da classe, e não a uma tela de distância.
        // Só vale a pena se ele couber inteiro na coluna, sem rolar.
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
        // As colunas 5 : 6 do original, fixas para o texto não pular de largura entre classes.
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

    @ViewBuilder private var map: some View {
        if let svg = demo.svg, let image = SVGCache.image(svg, appearance: appearance) {
            FitDiagram(natural: Self.mapSize, maxHeight: pane.height(0.6, atLeast: 380), readable: Self.readable) { zoom in
                Image(nsImage: image)
                    .resizable()
                    .overlay { regionPicker(scale: zoom) }
            }
            .accessibilityElement()
            .accessibilityLabel(app.demos.grammarClasses.label)
        }
    }

    private func regionPicker(scale: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if let hovered, hovered != selected, let region = Self.regions.first(where: { $0.id == hovered }) {
                outline(region, scale: scale, width: 2.2)
            }
            if let region = Self.regions.first(where: { $0.id == selected }) {
                outline(region, scale: scale, width: 3)
            }
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { location in
                    if let id = region(at: location, scale: scale) { selected = id }
                }
                .onContinuousHover { phase in
                    if case .active(let location) = phase {
                        hovered = region(at: location, scale: scale)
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

    /// A região mais de cima no ponto: a faixa de LL(1), depois da menor para a maior.
    private func region(at point: CGPoint, scale: CGFloat) -> String? {
        guard scale > 0 else { return nil }
        let p = CGPoint(x: point.x / scale, y: point.y / scale)
        return Self.regions.reversed().first { $0.frame.contains(p) }?.id
    }
}
