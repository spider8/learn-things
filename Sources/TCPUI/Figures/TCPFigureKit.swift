import LearnCore
import LearnUI
import SwiftUI
import TCPCore

// O que mais de uma figura do curso usa: o controle deslizante, a pergunta de antes, a legenda
// de cores e a fita do fluxo de bytes.

/// Um controle com o nome e o valor dele. O `step:` do `Slider` desenharia uma marca por passo.
struct FigureDial: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let text: String
    var labelWidth: CGFloat = 60
    var valueWidth: CGFloat = 78

    var body: some View {
        HStack(spacing: 10) {
            Text(label)
                .foregroundStyle(Theme.secondary)
                .frame(width: labelWidth * scale.figureScale, alignment: .trailing)
            Slider(value: Binding(get: { value }, set: { value = ($0 / step).rounded() * step }), in: range)
                .frame(minWidth: 90, maxWidth: 260)
                .accessibilityLabel(label)
                .accessibilityValue(text)
            Text(text)
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(Theme.text)
                .frame(width: valueWidth * scale.figureScale, alignment: .leading)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .controlSize(.small)
    }
}

/// Uma pergunta para responder antes de mexer na figura. Não vale nota: a resposta sai com o porquê.
struct FigureGuess: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    let question: String
    let options: [String]
    let answer: Int
    let why: String
    @State private var chosen: Int?

    var body: some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 8) {
                FigureNote("**\(lang.t("Guess first.", "Pense antes."))** \(question)", color: Theme.text)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { buttons }
                    VStack(alignment: .leading, spacing: 6) { buttons }
                }
                FigureNote(chosen == nil ? lang.t("Pick one.", "Escolha uma.") : why, reserving: [why])
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .animation(still ? nil : .smooth(duration: 0.25), value: chosen)
    }

    @ViewBuilder private var buttons: some View {
        ForEach(options.indices, id: \.self) { i in
            let revealed = chosen != nil && (i == answer || i == chosen)
            Button { chosen = i } label: {
                Label {
                    Text(options[i])
                } icon: {
                    Image(systemName: revealed ? (i == answer ? "checkmark.circle.fill" : "xmark.circle.fill") : "circle")
                        .foregroundStyle(revealed ? (i == answer ? Theme.pass : Theme.fail) : Theme.tertiary)
                }
            }
            .fixedSize()
            .accessibilityAddTraits(chosen == i ? .isSelected : [])
        }
        .controlSize(.small)
    }
}

/// O que cada cor quer dizer.
struct FigureLegend: View {
    struct Entry: Identifiable {
        let id: String
        let tint: Color
        var hollow = false
        init(_ text: String, _ tint: Color, hollow: Bool = false) {
            id = text
            self.tint = tint
            self.hollow = hollow
        }
    }

    @Environment(\.textScale) private var scale
    let entries: [Entry]

    var body: some View {
        FlowLayout(spacing: 12) {
            ForEach(entries) { entry in
                HStack(spacing: 5) {
                    Swatch(tint: entry.tint, hollow: entry.hollow).frame(width: 11 * scale.figureScale, height: 11 * scale.figureScale)
                    Text(entry.id).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// O fundo de um bloco: cheio, ou só o contorno tracejado do que ainda não foi mandado.
struct Swatch: View {
    let tint: Color
    var hollow = false
    var radius: CGFloat = 3

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill(tint.opacity(hollow ? 0 : 0.3))
            .overlay(shape.strokeBorder(tint.opacity(0.85), style: StrokeStyle(lineWidth: 1, dash: hollow ? [3, 2.5] : [])))
    }
}

/// O fluxo de bytes em blocos de um segmento, com a janela por cima.
struct StreamTape: View {
    enum Role: CaseIterable {
        case confirmed, flying, ready, outside

        var tint: Color {
            switch self {
            case .confirmed: SegmentPalette.color(.ack)
            case .flying: SegmentPalette.color(.data)
            case .ready: SegmentPalette.color(.syn)
            case .outside: Theme.tertiary
            }
        }

        var hollow: Bool { self == .ready || self == .outside }

        func name(_ lang: AppLanguage) -> String {
            switch self {
            case .confirmed: lang.t("acknowledged", "confirmado")
            case .flying: lang.t("in flight", "em voo")
            case .ready: lang.t("may leave", "pode sair")
            case .outside: lang.t("not yet", "ainda não")
            }
        }
    }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let bytes: Int
    let moment: Exchange.Moment
    /// Mostra a moldura da janela e os marcadores UNA e NXT.
    var framed = true
    /// Os blocos que se pode perder, e os que já vão se perder.
    var losable: Set<Int> = []
    var lost: Set<Int> = []
    var tap: (Int) -> Void = { _ in }

    static func role(_ start: Int, _ moment: Exchange.Moment) -> Role {
        let last = start + Exchange.segment - 1
        if last < moment.acked { return .confirmed }
        if start < moment.next { return .flying }
        return last < moment.acked + moment.window ? .ready : .outside
    }

    private var starts: [Int] { Array(stride(from: 1, through: bytes, by: Exchange.segment)) }

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 0) {
            if framed { marker("UNA", moment.acked, up: false) }
            HStack(spacing: 2) {
                ForEach(starts, id: \.self) { start in block(start) }
            }
            .overlay { if framed { frame } }
            .padding(.vertical, framed ? 5 : 0)
            if framed { marker("NXT", moment.next, up: true) }
        }
        .frame(maxWidth: 560 * s)
    }

    private func block(_ start: Int) -> some View {
        let role = Self.role(start, moment), gone = lost.contains(start) && role == .flying
        return Button { tap(start) } label: {
            Text(verbatim: "\(start)")
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.35, weight: .semibold, design: .monospaced))
                .foregroundStyle(role == .outside ? Theme.secondary : gone ? SegmentPalette.lost : role.tint)
                .lineLimit(1)
                .fixedSize()
                .frame(maxWidth: .infinity)
                .frame(height: 30 * scale.figureScale)
                .background { Swatch(tint: gone ? SegmentPalette.lost : role.tint, hollow: role.hollow, radius: Theme.chipRadius) }
                .contentShape(.rect)
        }
        .buttonStyle(BareButton())
        .disabled(!losable.contains(start))
        .help(losable.contains(start) ? lang.t("Lose this one", "Perder este") : "")
        .accessibilityLabel(lang.t("block \(start), \(gone ? "will be lost" : role.name(lang))", "bloco \(start), \(gone ? "vai se perder" : role.name(lang))"))
    }

    private func x(_ seq: Int, _ width: CGFloat) -> CGFloat { width * CGFloat(min(seq - 1, bytes)) / CGFloat(bytes) }

    private var frame: some View {
        GeometryReader { proxy in
            let left = x(moment.acked, proxy.size.width), right = x(moment.acked + moment.window, proxy.size.width)
            RoundedRectangle(cornerRadius: Theme.chipRadius + 2, style: .continuous)
                .strokeBorder(Theme.text, lineWidth: 2)
                .frame(width: max(right - left, 0) + 6, height: proxy.size.height + 8)
                .offset(x: left - 3, y: -4)
        }
        .allowsHitTesting(false)
    }

    private func marker(_ name: String, _ seq: Int, up: Bool) -> some View {
        GeometryReader { proxy in
            let at = x(seq, proxy.size.width), text = "\(name) \(seq)", half = CGFloat(text.count) * 3.4 * scale.figureScale
            Image(systemName: up ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                .font(.system(size: 7))
                .foregroundStyle(Theme.text)
                .position(x: at, y: up ? 5 : proxy.size.height - 5)
            Text(verbatim: text)
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.text)
                .contentTransition(.numericText())
                .fixedSize()
                .position(x: min(max(at, half), proxy.size.width - half), y: up ? proxy.size.height - 7 * scale.figureScale : 7 * scale.figureScale)
        }
        .frame(height: 25 * scale.figureScale)
        .accessibilityElement(children: .combine)
    }
}

/// Um botão desligado não desbota: o bloco que não se pode perder continua com a cor do estado dele.
private struct BareButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.6 : 1) }
}

/// Leituras lado a lado, em colunas iguais: um valor que cresce não empurra o desenho.
struct FigureReadout: View {
    struct Entry: Identifiable {
        let id: String
        let value: String
        var tint = Theme.text
        init(_ name: String, _ value: String, _ tint: Color = Theme.text) {
            id = name
            self.value = value
            self.tint = tint
        }
    }

    @Environment(\.textScale) private var scale
    let entries: [Entry]

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(entries) { entry in
                VStack(spacing: 2) {
                    Text(entry.id)
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(entry.value)
                        .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                        .foregroundStyle(entry.tint)
                        .contentTransition(.numericText())
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: 480 * scale.figureScale)
    }
}
