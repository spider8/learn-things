import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Conjuntos de Earley para S → S "+" S | n": os tokens intercalados com as posições, e os
/// itens do conjunto da posição escolhida.
struct EarleyDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @State private var source = "n + n + n"
    /// nil até o primeiro clique: vale a posição que o original abre, o fim ou o conjunto vazio.
    @State private var picked: Int?

    private static let presets = ["n + n + n", "n + n", "n + + n"]

    var body: some View {
        let run = app.engine.earley(source)
        let position = min(picked ?? run.initialPosition, run.words.count)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                LabelText(app.t("input", "entrada"), tracking: 1)
                ForEach(Self.presets, id: \.self) { preset in
                    Button(preset) {
                        source = preset
                        picked = nil
                    }
                    .buttonStyle(ChipStyle(selected: preset == source))
                }
            }

            FlowLayout(spacing: 4, centered: true) {
                ForEach(0...run.words.count, id: \.self) { k in
                    Button("\(k)") { picked = k }
                        .buttonStyle(PositionStyle(selected: k == position))
                        .accessibilityLabel(app.t("Set at position \(k)", "Conjunto da posição \(k)"))
                    if k < run.words.count {
                        let word = run.words[k]
                        TokenChip(
                            text: word,
                            caption: word == "n" ? "NUM" : "OP",
                            color: word == "n" ? TokenPalette.number : TokenPalette.op,
                            state: k < position ? .done : .normal
                        )
                    }
                }
            }

            let items = run.sets.indices.contains(position) ? run.sets[position] : []
            VStack(alignment: .leading, spacing: 4) {
                if items.isEmpty {
                    Text(emptySet(run, position: position))
                        .font(.system(size: 12.5 * scale, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                }
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    EarleyItemRow(item: item, final: run.isFinal(item, at: position))
                }
            }
            .frame(minHeight: CGFloat(run.sets.map(\.count).max() ?? 0) * 30 * scale, alignment: .top)

            Text(verdict(run, position: position))
                .font(.system(size: 11 * scale, design: .monospaced))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .motionSafeAnimation(.easeOut(duration: 0.15), value: position)
    }

    /// O erro está no token antes do primeiro conjunto vazio; os seguintes são vazios por causa dele.
    private func emptySet(_ run: EarleyRun, position: Int) -> String {
        guard let first = run.firstEmptySet, first < position else {
            return app.t(
                "Empty set. No hypothesis survived this far: the previous token is a syntax error.",
                "Conjunto vazio. Nenhuma hipótese sobreviveu até aqui: o token anterior é um erro de sintaxe."
            )
        }
        return app.t(
            "Empty set. The reading had already stopped at set \(first), and no hypothesis was left to continue.",
            "Conjunto vazio. A leitura já tinha parado no conjunto \(first), e não sobrou hipótese para continuar."
        )
    }

    private func verdict(_ run: EarleyRun, position: Int) -> AttributedString {
        let head = app.t(
            "Position \(position) of \(run.words.count). The input is ",
            "Posição \(position) de \(run.words.count). A entrada é "
        )
        let markdown = if run.accepted {
            head + app.t(
                "**accepted**: the final set contains `S → … •` with origin 0.",
                "**aceita**: o último conjunto contém `S → … •` com origem 0."
            )
        } else if let empty = run.firstEmptySet {
            head + app.t(
                "**rejected**: set \(empty) is empty.",
                "**rejeitada**: o conjunto \(empty) ficou vazio."
            )
        } else {
            head + app.t(
                "**rejected**: no complete item with origin 0 in the final set.",
                "**rejeitada**: nenhum item completo com origem 0 no último conjunto."
            )
        }
        return (try? AttributedString(markdown: markdown)) ?? AttributedString(markdown)
    }
}

private struct EarleyItemRow: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    let item: EarleyItem
    let final: Bool

    var body: some View {
        let row = room < 480
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        row {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(production)
                    .foregroundStyle(Theme.text)
                if final {
                    Text(app.t("ACCEPTED", "ACEITA"))
                        .font(Theme.label(10, scale: scale))
                        .tracking(Theme.columnTracking)
                        .foregroundStyle(Theme.pass)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .overlay(Capsule().strokeBorder(Theme.pass))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Só no item completo a contagem quer dizer árvores; numa previsão repetida ela confunde.
            let ways = item.ways > 1 && item.dot == item.rhs.count
                ? app.t("\(item.ways) paths · ", "\(item.ways) caminhos · ")
                : ""
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(ways + app.t("origin \(item.origin)", "origem \(item.origin)"))
                    .font(.system(size: 11 * scale, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                Text(item.why.label(for: app.language).uppercased())
                    .font(Theme.label(10, scale: scale))
                    .tracking(Theme.columnTracking)
                    .foregroundStyle(reasonColor)
                    .frame(minWidth: room < 480 ? nil : 68 * scale, alignment: .trailing)
            }
        }
        .font(.system(size: 12.5 * scale, design: .monospaced))
        .lineLimit(1)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(final ? Theme.pass.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(final ? Theme.pass : Theme.hairline))
        .accessibilityElement(children: .combine)
    }

    /// `S → S + • S`, com o ponto destacado.
    private var production: AttributedString {
        var out = AttributedString(item.lhs + " →")
        for (i, symbol) in (item.rhs.map(Optional.some) + [nil]).enumerated() {
            if i == item.dot {
                var dot = AttributedString(" •")
                dot.foregroundColor = Theme.link
                dot.font = .system(size: 12.5 * scale, weight: .heavy, design: .monospaced)
                out += dot
            }
            if let symbol { out += AttributedString(" " + symbol) }
        }
        return out
    }

    private var reasonColor: Color {
        switch item.why {
        case .predict: TokenPalette.keyword
        case .scan: TokenPalette.identifier
        case .complete: TokenPalette.op
        case .start: Theme.secondary
        }
    }
}

/// Os botões redondos das posições, preenchidos quando escolhidos.
private struct PositionStyle: ButtonStyle {
    @Environment(\.textScale) private var scale
    let selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 10.5 * scale, weight: .semibold, design: .monospaced))
            .foregroundStyle(selected ? Theme.onLink : Theme.prose)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(minWidth: 30 * scale)
            .background(selected ? Theme.link : configuration.isPressed ? Theme.fillHover : Theme.fill, in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? Theme.link : Theme.edge))
            .contentShape(Capsule())
    }
}
