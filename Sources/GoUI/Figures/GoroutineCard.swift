import LearnCore
import LearnUI
import SwiftUI

/// O estado de uma goroutine, com uma cor por estado, a mesma no curso todo.
enum GoroutineState: Equatable {
    case running
    /// Pode rodar, e espera uma vaga.
    case ready
    /// Espera um canal, uma trava ou um `Wait`: o texto diz qual.
    case parked(String)
    /// Espera algo que não vai acontecer.
    case stuck(String)
    case done

    var tint: Color {
        switch self {
        case .running: Theme.pass
        case .ready: TokenPalette.identifier
        case .parked: Theme.warn
        case .stuck: Theme.fail
        case .done: Theme.tertiary
        }
    }

    var symbol: String {
        switch self {
        case .running: "play.fill"
        case .ready: "hourglass"
        case .parked: "pause.fill"
        case .stuck: "exclamationmark.triangle.fill"
        case .done: "checkmark"
        }
    }

    func text(_ lang: AppLanguage) -> String {
        switch self {
        case .running: lang.t("running", "rodando")
        case .ready: lang.t("ready", "pronta")
        case .parked(let what), .stuck(let what): what
        case .done: lang.t("finished", "terminada")
        }
    }
}

/// Uma goroutine: o nome, a linha em que ela está e o estado.
struct GoroutineCard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let name: String
    /// O código da vez, como `c <- 1`.
    var line: String?
    let state: GoroutineState
    /// Os outros textos de estado que a figura mostra neste cartão: o lugar do maior fica reservado.
    var reserving: [String] = []

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        VStack(spacing: 5) {
            Text(verbatim: name)
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.text)
            if let line {
                Text(verbatim: line)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(state.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            ZStack {
                ForEach(reserving, id: \.self) { status($0).hidden() }
                status(state.text(lang))
            }
        }
        .lineLimit(2)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(state.tint.opacity(state == .done ? 0.03 : 0.1), in: shape)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(state.tint.opacity(0.65), style: StrokeStyle(lineWidth: 1.2, dash: state == .done ? [4, 3] : [])))
        .accessibilityElement(children: .combine)
    }

    private func status(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Image(systemName: state.symbol)
                .font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .bold))
                .contentTransition(.symbolEffect(.replace))
            Text(MarkdownText.attributed(text, size: 11.5 * scale.figureScale))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(state.tint)
    }
}

/// Uma goroutine pequena, para filas: só o nome, na cor do estado.
struct GoroutineChip: View {
    @Environment(\.textScale) private var scale
    let name: String
    let state: GoroutineState
    var wide = false

    var body: some View {
        let shape = Capsule()
        HStack(spacing: 4) {
            Image(systemName: state.symbol).font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .bold))
            Text(verbatim: name).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
        }
        .foregroundStyle(state.tint)
        .fixedSize()
        .padding(.horizontal, wide ? 14 : 8)
        .padding(.vertical, wide ? 7 : 4)
        .background(state.tint.opacity(state == .done ? 0.05 : 0.16), in: shape)
        .overlay(shape.strokeBorder(state.tint.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: state == .done ? [3, 2] : [])))
    }
}

/// Um valor que anda entre goroutines, casas de um canal e memória.
struct ValueBall: View {
    @Environment(\.textScale) private var scale
    let text: String
    var tint = TokenPalette.number
    var side: CGFloat = 30

    var body: some View {
        Text(verbatim: text)
            .font(Theme.scaled(side * 0.46, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
            .foregroundStyle(tint)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: side * scale.figureScale, height: side * scale.figureScale)
            .background(tint.opacity(0.2), in: .circle)
            .overlay(Circle().strokeBorder(tint.opacity(0.8), lineWidth: 1.3))
    }
}

/// O que se conclui de um momento da figura, com o símbolo dizendo o mesmo que a cor.
struct OutcomeNote: View {
    @Environment(\.textScale) private var scale
    enum Kind { case good, bad, wait, plain }

    let kind: Kind
    let text: String
    var reserving: [String] = []

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            FigureNote(text, color: Theme.text, reserving: reserving)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(tint.opacity(0.12), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.4)))
        .accessibilityElement(children: .combine)
    }

    private var symbol: String {
        switch kind {
        case .good: "checkmark.circle.fill"
        case .bad: "xmark.octagon.fill"
        case .wait: "pause.circle.fill"
        case .plain: "info.circle.fill"
        }
    }

    private var tint: Color {
        switch kind {
        case .good: Theme.pass
        case .bad: Theme.fail
        case .wait: Theme.warn
        case .plain: TokenPalette.identifier
        }
    }
}

/// Um número que anda, e o nome dele.
struct CountLabel: View {
    @Environment(\.textScale) private var scale
    let value: String
    let name: String
    var tint = Theme.text

    var body: some View {
        VStack(spacing: 1) {
            Text(verbatim: value)
                .font(Theme.scaled(20, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit())
                .foregroundStyle(tint)
                .contentTransition(.numericText())
            Text(name)
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Um controle deslizante de inteiros, com o nome na frente e o valor atrás.
struct StepSlider: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step = 1
    let text: String
    /// O maior texto que o valor pode ter, para a régua não mudar de largura.
    let widest: String
    /// Quantas unidades do valor fazem uma da tela: 10 quando ele conta décimos. O leitor de tela diz o número do
    /// deslizante, e o texto só entra como descrição.
    var unit = 1.0

    var body: some View {
        HStack(spacing: 10) {
            Text(label).foregroundStyle(Theme.secondary).fixedSize()
            Slider(value: Binding(get: { Double(value) / unit }, set: { value = min(max(Int(($0 * unit / Double(step)).rounded()) * step, range.lowerBound), range.upperBound) }),
                   in: Double(range.lowerBound) / unit...Double(range.upperBound) / unit)
                .frame(minWidth: 80, idealWidth: 130, maxWidth: 220)
                .accessibilityLabel(label)
                .accessibilityValue(text)
            ZStack(alignment: .leading) {
                Text(widest).hidden()
                Text(text).foregroundStyle(Theme.text)
            }
            .fontWeight(.semibold)
            .monospacedDigit()
            .fixedSize()
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .figureControls()
    }
}

/// Uma linha do tempo por goroutine: trechos cheios são trabalho, os vazados são espera.
struct SpanChart: View {
    struct Span: Identifiable {
        let id: String
        let start: Int
        let end: Int
        let title: String
        let tint: Color
        var hollow = false
    }

    @Environment(\.textScale) private var scale
    let rows: [(name: String, spans: [Span])]
    /// Até onde vai a régua, fixa entre um cenário e outro para os tamanhos se compararem.
    let end: Int
    /// Onde termina o último trabalho.
    let finish: Int
    let tick: (Int) -> String
    var every = 1

    var body: some View {
        let height = 26 * scale.figureScale
        VStack(alignment: .leading, spacing: 5) {
            ForEach(rows.indices, id: \.self) { index in
                HStack(spacing: 8) {
                    name(rows[index].name)
                    track(rows[index].spans, height: height)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(rows[index].name + ": " + rows[index].spans.map { "\($0.title), \(tick($0.start)) – \(tick($0.end))" }.joined(separator: "; "))
            }
            HStack(spacing: 8) {
                name("")
                axis
            }
        }
    }

    /// O nome da linha, na largura do maior deles.
    private func name(_ text: String) -> some View {
        ZStack(alignment: .trailing) {
            ForEach(rows.indices, id: \.self) { Text(rows[$0].name).hidden() }
            Text(text).foregroundStyle(Theme.secondary)
        }
        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium))
        .fixedSize()
    }

    private func track(_ spans: [Span], height: CGFloat) -> some View {
        GeometryReader { box in
            let unit = box.size.width / CGFloat(end)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 4).fill(Theme.fill)
                ForEach(spans) { span in
                    let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
                    // Numa faixa curta o nome não cabe, e a cor e o contorno dizem o mesmo.
                    Text(unit * CGFloat(span.end - span.start) < CGFloat(span.title.count * 6 + 8) * scale.figureScale ? "" : span.title)
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold))
                        .foregroundStyle(span.tint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, 3)
                        .frame(width: max(unit * CGFloat(span.end - span.start) - 2, 0), height: height)
                        .background(span.tint.opacity(span.hollow ? 0.05 : 0.22), in: shape)
                        .overlay(shape.strokeBorder(span.tint.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: span.hollow ? [3, 3] : [])))
                        .offset(x: unit * CGFloat(span.start) + 1)
                }
                Rectangle().fill(Theme.text.opacity(0.7)).frame(width: 1.5).offset(x: unit * CGFloat(finish) - 0.75)
            }
        }
        .frame(height: height)
    }

    private var axis: some View {
        GeometryReader { box in
            let unit = box.size.width / CGFloat(end)
            ForEach(Array(stride(from: 0, through: end, by: every)), id: \.self) { mark in
                Text(tick(mark))
                    .font(Theme.scaled(10, scale: scale, maxFactor: 1.4).monospacedDigit())
                    .foregroundStyle(mark == finish ? Theme.text : Theme.tertiary)
                    .fixedSize()
                    .position(x: min(max(unit * CGFloat(mark), 8), box.size.width - 8), y: 7)
            }
        }
        .frame(height: 15 * scale.figureScale)
        .accessibilityHidden(true)
    }
}

/// Onde a reta que sai do centro de uma caixa cruza a borda dela, com uma folga.
func boxEdge(_ center: CGPoint, _ size: CGSize, toward target: CGPoint, gap: CGFloat = 5) -> CGPoint {
    let dx = target.x - center.x, dy = target.y - center.y
    guard dx != 0 || dy != 0 else { return center }
    let reach = min(dx == 0 ? .infinity : (size.width / 2 + gap) / abs(dx), dy == 0 ? .infinity : (size.height / 2 + gap) / abs(dy))
    return CGPoint(x: center.x + dx * reach, y: center.y + dy * reach)
}

/// Uma seta reta de um ponto a outro, com a ponta no fim.
struct StraightArrow: Shape {
    var from: CGPoint
    var to: CGPoint
    var head: CGFloat = 7

    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData> {
        get { AnimatablePair(from.animatableData, to.animatableData) }
        set {
            from.animatableData = newValue.first
            to.animatableData = newValue.second
        }
    }

    func path(in _: CGRect) -> Path {
        let angle = atan2(to.y - from.y, to.x - from.x)
        return Path { path in
            path.move(to: from)
            path.addLine(to: to)
            for side in [-0.5, 0.5] {
                path.move(to: to)
                path.addLine(to: CGPoint(x: to.x - head * cos(angle + side), y: to.y - head * sin(angle + side)))
            }
        }
    }
}

extension View {
    /// A caixa de um painel pequeno, tingida pelo papel do que está dentro.
    func tintedBox(_ tint: Color, lit: Bool = true, dashed: Bool = false, radius: CGFloat = Theme.rowRadius) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(tint.opacity(lit ? 0.14 : 0.04), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(lit ? 0.7 : 0.28), style: StrokeStyle(lineWidth: 1, dash: dashed ? [4, 3] : [])))
    }
}
