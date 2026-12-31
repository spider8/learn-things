import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// The derivation of `1 + 2 * 3` in a fixed order or in whatever order the learner wants: the list
/// of forms changes, the tree doesn't.
struct DerivationFigure: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.figureStep) private var photographed
    @State var order = Derivation.Order.leftmost
    @State private var step = 0
    @State var own = Derivation(.expression, target: arithmeticTokens("1 + 2 * 3"))
    @State var picked: Int?

    private static let start = Derivation(.expression, target: arithmeticTokens("1 + 2 * 3"))
    private static let finished: [Derivation.Order: Derivation] = [.leftmost: start.completed(.leftmost), .rightmost: start.completed(.rightmost)]

    var body: some View {
        let full = Self.finished[order] ?? own
        let current = order == .free ? own.moves.count : min(photographed ?? step, full.moves.count)
        let shown = order == .free ? own : full.rewound(to: current)
        VStack(alignment: .leading, spacing: 16) {
            FigureChoice(label: app.t("Order", "Ordem"), selection: $order, options: [
                (.leftmost, app.t("leftmost", "mais à esquerda")), (.rightmost, app.t("rightmost", "mais à direita")), (.free, app.t("I choose", "eu escolho")),
            ])
            if order == .free {
                StepMessage(html: freeMessage(shown).html, kind: freeMessage(shown).kind, reserving: [lostMessage, app.t("Click a nonterminal of the current form.", "Clique num não-terminal da forma atual.")])
                choices(shown)
            } else {
                StepperBar(
                    index: photographed == nil ? $step : .constant(current), count: full.moves.count + 1,
                    message: message(full, current), kind: current == full.moves.count ? .accept : .other,
                    reserving: (0...full.moves.count).map { message(full, $0) }
                )
            }
            DuoPanels(split: 0.44, stackBelow: 560) {
                PanelLabel(app.t("Forms so far", "Formas até aqui"), note: app.language.many(shown.moves.count, "replacement", "replacements", "troca", "trocas"))
                history(shown, slots: 9)
            } trailing: {
                PanelLabel(app.t("Tree", "Árvore"))
                TreeView(roots: [shown.tree], fresh: Set(shown.moves.last.map { [$0.node] } ?? []), name: app.t("Derivation tree", "Árvore de derivação"), reserving: TreeView.size(of: [[Self.finished[.leftmost]!.tree]]))
            }
        }
        .onChange(of: order) { step = 0; picked = nil }
    }

    /// One line per sentential form, with the symbol about to be replaced marked.
    private func history(_ derivation: Derivation, slots: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(0..<max(slots, derivation.moves.count + 1), id: \.self) { i in
                HStack(spacing: 5) {
                    Text(i == 0 ? " " : "⇒").foregroundStyle(Theme.secondary)
                    if i <= derivation.moves.count {
                        let next = i < derivation.moves.count ? derivation.moves[i].node : nil
                        ForEach(derivation.rewound(to: i).form) { symbol in
                            Text(symbol.text)
                                .foregroundStyle(KindColor.of(derivation.grammar.kind(symbol.name)))
                                .padding(.horizontal, 3)
                                .background(symbol.id == next ? TokenPalette.nonterminal.opacity(0.24) : .clear, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                                .overlay { if symbol.id == next { RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(TokenPalette.nonterminal, lineWidth: 1.2) } }
                        }
                    }
                }
                .opacity(i <= derivation.moves.count ? 1 : 0)
                .accessibilityElement(children: .combine)
                .accessibilityHidden(i > derivation.moves.count)
            }
        }
        .font(.system(size: 14 * min(scale, 1.4), weight: .semibold, design: .monospaced))
        .lineLimit(1)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func message(_ full: Derivation, _ step: Int) -> String {
        guard step < full.moves.count else {
            return app.t("Only terminals left: it’s a sentence of the language. \(full.moves.count) replacements, and this tree.", "Só sobraram terminais: é uma sentença da linguagem. Foram \(full.moves.count) trocas, e esta árvore.")
        }
        let move = full.moves[step], rule = full.grammar.rules[move.rule]
        return order == .leftmost
            ? app.t("The leftmost nonterminal is <code>\(rule.lhs)</code>. Replace it using <code>\(rule.text)</code>.", "O não-terminal mais à esquerda é <code>\(rule.lhs)</code>. Troca por <code>\(rule.text)</code>.")
            : app.t("The rightmost nonterminal is <code>\(rule.lhs)</code>. Replace it using <code>\(rule.text)</code>.", "O não-terminal mais à direita é <code>\(rule.lhs)</code>. Troca por <code>\(rule.text)</code>.")
    }

    // MARK: I choose

    private var lostMessage: String {
        app.t("No choice from here reaches <code>1 + 2 * 3</code>. Undo and try the other production.", "Daqui nenhuma escolha chega a <code>1 + 2 * 3</code>. Desfaça e tente a outra produção.")
    }

    private func freeMessage(_ derivation: Derivation) -> StepText {
        if derivation.matchesTarget {
            return StepText(app.t("You got there in \(derivation.moves.count) replacements. Any other order gives this same tree.", "Você chegou, com \(derivation.moves.count) trocas. Qualquer outra ordem dá esta mesma árvore."), .accept)
        }
        if !derivation.reachesTarget { return StepText(lostMessage, .error) }
        if let picked, let symbol = derivation.form.first(where: { $0.id == picked }) {
            return StepText(app.t("What does this <code>\(symbol.name)</code> become?", "Este <code>\(symbol.name)</code> vira o quê?"))
        }
        return StepText(app.t("Click a nonterminal of the current form.", "Clique num não-terminal da forma atual."))
    }

    private func choices(_ derivation: Derivation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            FlowLayout(spacing: 7) {
                ForEach(derivation.form) { symbol in
                    Button { picked = picked == symbol.id ? nil : symbol.id } label: {
                        SymbolChip(text: symbol.text, kind: derivation.grammar.kind(symbol.name), strong: symbol.id == picked, size: 17)
                    }
                    .buttonStyle(.plain)
                    .allowsHitTesting(symbol.isNonterminal && derivation.reachesTarget)
                }
            }
            .frame(maxWidth: .infinity)
            HStack(spacing: 8) {
                if let picked, derivation.frontier.contains(picked) {
                    ForEach(derivation.productions(for: picked), id: \.self) { rule in
                        Button(derivation.grammar.rules[rule].text) {
                            withAnimation(.smooth(duration: 0.35)) { own.apply(rule, to: picked) }
                            self.picked = nil
                        }
                        .buttonStyle(ChipStyle())
                    }
                }
                Spacer(minLength: 0)
                Button(app.t("Undo", "Desfazer")) { withAnimation(.smooth(duration: 0.35)) { own = own.rewound(to: own.moves.count - 1) }; picked = nil }
                    .disabled(derivation.moves.isEmpty)
                Button(app.t("Start over", "Recomeçar")) { withAnimation(.smooth(duration: 0.35)) { own = Self.start }; picked = nil }
                    .disabled(derivation.moves.isEmpty)
            }
            .controlSize(.demo(scale))
            .frame(minHeight: 26 * scale)
        }
    }
}
