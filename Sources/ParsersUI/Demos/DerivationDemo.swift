import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Duas derivações de 1 + 2 * 3": a mais à esquerda e a mais à direita, lado a lado.
struct DerivationDemo: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        let derivations = try? app.engine.derivations(of: "1 + 2 * 3")
        DuoPanels(stackBelow: 360) {
            PanelLabel(app.t("Leftmost", "Mais à esquerda"), note: app.t("order of an LL parser", "ordem de um parser LL"))
            DerivationList(lines: derivations?.left ?? [])
        } trailing: {
            PanelLabel(app.t("Rightmost", "Mais à direita"), note: app.t("an LR parser builds it bottom-up", "um parser LR faz de baixo para cima"))
            DerivationList(lines: derivations?.right ?? [])
        }
    }
}

/// Uma forma sentencial por linha, com o símbolo que vai ser trocado em destaque.
private struct DerivationList: View {
    @Environment(\.textScale) private var scale
    let lines: [Derivations.Line]

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                HStack(spacing: 4) {
                    Text(i > 0 ? "⇒" : "")
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 18 * scale, alignment: .leading)
                    ForEach(Array(line.enumerated()), id: \.offset) { _, symbol in
                        SymbolText(symbol: symbol)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(.system(size: 13 * scale, weight: .semibold, design: .monospaced))
    }
}

private struct SymbolText: View {
    let symbol: DerivationSymbol

    var body: some View {
        let color = KindColor.of(symbol.kind)
        Text(symbol.label)
            .foregroundStyle(color)
            .padding(.horizontal, 3)
            .padding(.vertical, 4)
            .background(symbol.target ? color.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 3))
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(symbol.target ? color : .clear))
    }
}
