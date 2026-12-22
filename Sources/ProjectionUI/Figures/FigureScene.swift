import LearnCore
import LearnUI
import SwiftUI

// O que as figuras do curso dividem: a área de desenho, o traço e os controles.

/// Um desenho de tamanho natural fixo que cabe na largura que houver. `onDrag` recebe o lugar do
/// ponteiro em unidades do desenho.
struct FigureScene: View {
    @Environment(\.textScale) private var scale
    let natural: CGSize
    let label: String
    var onDrag: ((CGPoint) -> Void)?
    let draw: (FigurePen) -> Void

    init(_ width: CGFloat, _ height: CGFloat, label: String, onDrag: ((CGPoint) -> Void)? = nil, draw: @escaping (FigurePen) -> Void) {
        natural = CGSize(width: width, height: height)
        self.label = label
        self.onDrag = onDrag
        self.draw = draw
    }

    var body: some View {
        let full = natural.width * scale.figureScale
        // O texto do desenho tem 12 pt: nesta escala ele ainda chega a 10.
        FitDiagram(natural: natural, readable: 10 / 12, upTo: scale.figureScale) { zoom in
            Canvas { context, _ in draw(FigurePen(context: context, zoom: zoom)) }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged {
                    onDrag?(CGPoint(x: $0.location.x / zoom, y: $0.location.y / zoom))
                }, isEnabled: onDrag != nil)
        }
        .frame(idealWidth: full, maxWidth: full)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}

/// O traço de uma figura, em unidades do desenho: a escala entra aqui e em mais lugar nenhum.
struct FigurePen {
    let context: GraphicsContext
    let zoom: CGFloat

    private func at(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * zoom, y: p.y * zoom) }

    func line(_ points: [CGPoint], _ color: Color, width: CGFloat = 1.5, dash: [CGFloat] = [], closed: Bool = false) {
        let path = Path { $0.addLines(points.map(at)); if closed { $0.closeSubpath() } }
        context.stroke(path, with: .color(color), style: StrokeStyle(
            lineWidth: width * zoom, lineCap: .round, lineJoin: .round, dash: dash.map { $0 * zoom }))
    }

    func fill(_ points: [CGPoint], _ color: Color) {
        context.fill(Path { $0.addLines(points.map(at)); $0.closeSubpath() }, with: .color(color))
    }

    func arrow(_ from: CGPoint, _ to: CGPoint, _ color: Color, width: CGFloat = 2.5) {
        let length = hypot(to.x - from.x, to.y - from.y)
        guard length > 0.5 else { return }
        let head = min(10, length), angle = atan2(to.y - from.y, to.x - from.x)
        line([from, CGPoint(x: to.x - head * 0.8 * cos(angle), y: to.y - head * 0.8 * sin(angle))], color, width: width)
        fill([to] + [-0.45, 0.45].map { CGPoint(x: to.x - head * cos(angle + $0), y: to.y - head * sin(angle + $0)) }, color)
    }

    func dot(_ p: CGPoint, _ color: Color, radius: CGFloat = 4.5, hollow: Bool = false) {
        let circle = Path(ellipseIn: CGRect(x: (p.x - radius) * zoom, y: (p.y - radius) * zoom, width: 2 * radius * zoom, height: 2 * radius * zoom))
        if hollow { context.stroke(circle, with: .color(color), lineWidth: 2 * zoom) } else { context.fill(circle, with: .color(color)) }
    }

    func circle(_ center: CGPoint, radius: CGFloat, _ color: Color, width: CGFloat = 1.5, fill: Color? = nil, dash: [CGFloat] = []) {
        let path = Path(ellipseIn: CGRect(x: (center.x - radius) * zoom, y: (center.y - radius) * zoom, width: 2 * radius * zoom, height: 2 * radius * zoom))
        if let fill { context.fill(path, with: .color(fill)) }
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width * zoom, dash: dash.map { $0 * zoom }))
    }

    /// O arco de um ângulo medido como na tela: zero para a direita, crescendo para baixo.
    func arc(_ center: CGPoint, radius: CGFloat, from start: Double, to end: Double, _ color: Color) {
        let steps = max(Int(abs(end - start) / 4), 1)
        line((0...steps).map { i in
            let angle = (start + (end - start) * Double(i) / Double(steps)) * .pi / 180
            return CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
        }, color)
    }

    func text(_ text: String, _ p: CGPoint, _ color: Color = Theme.secondary, anchor: UnitPoint = .center, strong: Bool = false, mono: Bool = false) {
        context.draw(Text(text).font(.system(size: 12 * zoom, weight: strong ? .semibold : .regular, design: mono ? .monospaced : .default))
            .foregroundStyle(color), at: at(p), anchor: anchor)
    }
}

/// Um controle com o nome e o valor dele. O `step:` do `Slider` desenharia uma marca por passo.
struct FigureSlider: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Text(label)
                .foregroundStyle(Theme.secondary)
                .frame(minWidth: 84 * scale.figureScale, alignment: .trailing)
            Slider(value: Binding(get: { value }, set: { value = ($0 / step).rounded() * step }), in: range)
                .frame(minWidth: 90, maxWidth: 240)
                .accessibilityLabel(label)
                .accessibilityValue(text)
            Text(text)
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(Theme.text)
                .frame(width: 52 * scale.figureScale, alignment: .leading)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .controlSize(.small)
    }
}

extension AppLanguage {
    /// Um número no desenho e nas notas, como o texto da leitura o escreve.
    func number(_ value: Double, _ digits: Int = 6) -> String {
        let text = codeNumber(value, digits).replacingOccurrences(of: "-", with: "−")
        return self == .pt ? text.replacingOccurrences(of: ".", with: ",") : text
    }
}

/// Um número como se escreve em TypeScript, com até `digits` casas.
func codeNumber(_ value: Double, _ digits: Int = 6) -> String {
    let text = value.formatted(.number.locale(Locale(identifier: "en_US_POSIX")).grouping(.never).precision(.fractionLength(0...digits)))
    return text == "-0" ? "0" : text
}

func codeList(_ values: [Double], _ digits: Int = 6) -> String {
    "[" + values.map { codeNumber($0, digits) }.joined(separator: ", ") + "]"
}
