import LearnUI
import SwiftUI

/// Uma cena de páginas em medidas próprias, que a vista encolhe ou aumenta até caber. Página, linha e
/// chave têm um `id` que atravessa os passos de uma figura: o que muda de lugar é a mesma forma andando.
struct StageScene {
    struct Box: Identifiable {
        /// - crowded: passou do que cabe. - empty: não guarda nada. - lit: a busca está nela.
        enum Look { case plain, crowded, empty, lit, dim }
        let id: String
        var rect: CGRect
        var tint: Color
        var look = Look.plain
        /// O número da página, em cima dela ou embaixo.
        var title = ""
        var titleBelow = false
        /// As vagas que sobram, tracejadas.
        var vacancies: [CGRect] = []
    }

    struct Chip: Identifiable {
        /// - fresh: acabou de chegar. - lit: é dela que o passo fala. - dim: fora do caminho.
        enum Look { case plain, fresh, lit, dim }
        let id: String
        var text: String
        var rect: CGRect
        var tint: Color
        var look = Look.plain
    }

    struct Link: Identifiable {
        /// - trail: por onde uma chave andou. - cut: onde a página se parte.
        enum Look { case child, lit, trail, cut }
        let id: String
        var from: CGPoint
        var to: CGPoint
        var look = Look.child
    }

    struct Label: Identifiable {
        let id: String
        var text: String
        var at: CGPoint
        var tint: Color
    }

    var boxes: [Box] = []
    var chips: [Chip] = []
    var links: [Link] = []
    var labels: [Label] = []
}

struct StageView: View {
    @Environment(\.textScale) private var scale
    let scene: StageScene
    /// O tamanho da cena, o mesmo em todos os passos: a figura não pula de altura.
    let size: CGSize
    /// Até quanto a cena cresce num cartão largo.
    var growth: CGFloat = 1.3
    let spoken: String

    var body: some View {
        Color.clear
            .aspectRatio(size.width / size.height, contentMode: .fit)
            .frame(maxWidth: size.width * growth * scale.figureScale)
            .overlay {
                GeometryReader { proxy in drawing(proxy.size.width / size.width) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
    }

    private func drawing(_ zoom: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(scene.links.filter { $0.look == .child || $0.look == .lit }) { link($0, zoom) }
            ForEach(scene.boxes) { box($0, zoom) }
            ForEach(scene.links.filter { $0.look == .trail || $0.look == .cut }) { link($0, zoom) }
            ForEach(scene.chips) { chip($0, zoom) }
            ForEach(scene.labels) { label in
                Text(label.text)
                    .font(.system(size: max(11 * zoom, Theme.minimumSize), weight: .semibold))
                    .foregroundStyle(label.tint)
                    .fixedSize()
                    .position(x: label.at.x * zoom, y: label.at.y * zoom)
                    .transition(.opacity)
            }
        }
    }

    private func box(_ box: StageScene.Box, _ zoom: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let tint = box.look == .crowded || box.look == .lit ? Theme.warn : box.tint
        let quiet = box.look == .dim
        return ZStack(alignment: .topLeading) {
            shape.fill(tint.opacity(box.look == .empty ? 0 : box.look == .lit ? 0.2 : quiet ? 0.04 : 0.1))
            shape.strokeBorder(tint.opacity(quiet ? 0.35 : 0.75),
                               style: StrokeStyle(lineWidth: box.look == .crowded || box.look == .lit ? 1.75 : 1, dash: box.look == .empty || box.look == .crowded ? [4, 3] : []))
            ForEach(box.vacancies.indices, id: \.self) { i in
                let place = box.vacancies[i]
                shape.strokeBorder(box.tint.opacity(0.28), style: StrokeStyle(lineWidth: 1, dash: [2, 2.5]))
                    .frame(width: place.width * zoom, height: place.height * zoom)
                    .offset(x: (place.minX - box.rect.minX) * zoom, y: (place.minY - box.rect.minY) * zoom)
            }
        }
        .frame(width: box.rect.width * zoom, height: box.rect.height * zoom)
        .overlay(alignment: .topLeading) {
            Text(box.title)
                .font(.system(size: max(10.5 * zoom, Theme.minimumSize), weight: .bold).monospacedDigit())
                .foregroundStyle(quiet ? Theme.tertiary : tint)
                .fixedSize()
                .offset(x: box.titleBelow ? 4 : 1, y: box.titleBelow ? box.rect.height * zoom + 1 : -max(14 * zoom, 13))
        }
        .position(x: box.rect.midX * zoom, y: box.rect.midY * zoom)
        .transition(.opacity)
    }

    private func chip(_ chip: StageScene.Chip, _ zoom: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 3.5, style: .continuous)
        let tint = chip.look == .lit ? Theme.warn : chip.tint
        let strong = chip.look == .lit || chip.look == .fresh
        return Text(chip.text)
            .font(.system(size: max(12 * zoom, Theme.minimumSize), weight: strong ? .bold : .medium, design: .monospaced))
            .foregroundStyle(chip.look == .dim ? Theme.tertiary : Theme.text)
            .fixedSize()
            .frame(width: chip.rect.width * zoom, height: chip.rect.height * zoom)
            .background(tint.opacity(chip.look == .dim ? 0.05 : strong ? 0.42 : 0.2), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(strong ? 1 : chip.look == .dim ? 0.2 : 0.5), lineWidth: strong ? 1.5 : 1))
            .position(x: chip.rect.midX * zoom, y: chip.rect.midY * zoom)
            .transition(.scale(scale: 0.5).combined(with: .opacity))
    }

    private func link(_ link: StageScene.Link, _ zoom: CGFloat) -> some View {
        let style = switch link.look {
        case .child: (Theme.tertiary, StrokeStyle(lineWidth: 1.25))
        case .lit: (Theme.warn, StrokeStyle(lineWidth: 2.25, lineCap: .round))
        case .trail: (Theme.warn, StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1, 4]))
        case .cut: (Theme.fail, StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 3]))
        }
        return StageLine(from: link.from, to: link.to, zoom: zoom, bent: link.look == .child || link.look == .lit)
            .stroke(style.0, style: style.1)
            .transition(.opacity)
    }
}

/// Uma linha entre dois pontos da cena; as pontas andam junto com o que elas ligam.
private struct StageLine: Shape {
    var from: CGPoint
    var to: CGPoint
    let zoom: CGFloat
    /// Sai e chega na vertical, como a ligação de um pai a um filho.
    let bent: Bool

    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData> {
        get { .init(from.animatableData, to.animatableData) }
        set { from.animatableData = newValue.first; to.animatableData = newValue.second }
    }

    func path(in _: CGRect) -> Path {
        let a = CGPoint(x: from.x * zoom, y: from.y * zoom), b = CGPoint(x: to.x * zoom, y: to.y * zoom)
        return Path { path in
            path.move(to: a)
            guard bent else { return path.addLine(to: b) }
            let middle = (a.y + b.y) / 2
            path.addCurve(to: b, control1: CGPoint(x: a.x, y: middle), control2: CGPoint(x: b.x, y: middle))
        }
    }
}
