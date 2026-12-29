import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// A mesma entrada lida de cima para baixo e de baixo para cima, token a token: o que cada lado já decidiu.
struct DirectionsFigure: View {
    enum Example { case run, expression }

    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.figureStep) private var photographed
    @State var example = Example.run
    @State var count = 3
    @State var window = 1
    @State var last = "c"
    @State private var step = 0

    var body: some View {
        let race = example == .run
            ? ParserDirections(run: count, last: last, lookahead: window)
            : ParserDirections(expression: "1 + 2 * 3", concrete: (try? app.engine.syntaxTrees("1 + 2 * 3").cst) ?? GuideTree(id: 0, label: "", kind: "nt"))
        let current = min(photographed ?? step, race.moments - 1)
        VStack(alignment: .leading, spacing: 16) {
            FigureChoice(label: app.t("Input", "Entrada"), selection: $example, options: [(.run, app.t("a run of a’s", "uma fila de a")), (.expression, "1 + 2 * 3")])
            if example == .run { controls }
            StepperBar(
                index: photographed == nil ? $step : .constant(current), count: race.moments, message: message(race, current),
                kind: race.blockedAt == nil && current == race.moments - 1 ? .accept : .other, reserving: (0..<race.moments).map { message(race, $0) }
            )
            Columns(stacked: room < 560) {
                side(race, race.top(current), current, top: true)
                side(race, race.bottom(current), current, top: false)
            }
            .motionSafeAnimation(.smooth(duration: 0.35), value: current)
        }
        .onChange(of: example) { step = 0 }
    }

    private var controls: some View {
        FlowLayout(spacing: 16, centered: true) {
            Stepper(value: $count, in: 1...6) { Text(app.language.many(count, "letter a", "letters a", "letra a", "letras a")) }.fixedSize()
                .accessibilityLabel(app.t("Letters a", "Letras a"))
                .accessibilityValue("\(count)")
            Stepper(value: $window, in: 1...4) { Text("k = \(window)") }.fixedSize()
                .accessibilityLabel("k")
                .accessibilityValue("\(window)")
            Picker(app.t("Last letter", "Última letra"), selection: $last) { Text("c").tag("c"); Text("d").tag("d") }
                .pickerStyle(.segmented).labelsHidden().segmentedSize(scale).fixedSize()
        }
        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .medium))
        .controlSize(.demo(scale))
        .frame(maxWidth: .infinity)
    }

    private func side(_ race: ParserDirections, _ side: ParserDirections.Side, _ current: Int, top: Bool) -> some View {
        let stuck = top && race.blockedAt != nil
        let position = stuck ? 0 : current
        // O LL olha os k tokens à frente; o LR, um só.
        let seen = position..<min(position + (top && example == .run ? window : 1), race.tokens.count)
        return DemoPanel {
            PanelLabel(
                top ? app.t("From the top down", "De cima para baixo") : app.t("From the bottom up", "De baixo para cima"),
                note: example == .expression ? nil : top ? "LL(\(window))" : "LR(1)"
            )
            FlowLayout(spacing: 5) {
                ForEach(race.tokens.indices, id: \.self) { i in
                    SymbolChip(text: race.tokens[i].text, kind: example == .run ? "id" : SymbolKind.of(race.tokens[i].symbol), strong: false, size: 14)
                        .opacity(i < position ? 0.36 : 1)
                        .overlay { if seen.contains(i) { RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.link, lineWidth: 2).padding(-3) } }
                }
            }
            .padding(.vertical, 3)
            PanelLabel(top ? app.t("Promised", "Prometido") : app.t("On the stack", "Na pilha"), note: top ? app.t("open rules", "regras abertas") : app.t("pieces already whole", "pedaços já inteiros"))
            FlowLayout(spacing: 4) {
                ForEach(Array(side.stack.enumerated()), id: \.offset) { i, entry in
                    StackSymbolChip(symbol: entry.symbol, kind: entry.kind, isTop: i == side.stack.count - 1)
                }
                if stuck { StackSymbolChip(symbol: race.candidates.map(\.text).joined(separator: app.t("  or  ", "  ou  ")) + " ?", kind: "err") }
            }
            .frame(minHeight: 34 * scale, alignment: .topLeading)
            TreeView(
                roots: stuck ? [GuideTree(id: -1, label: "S", kind: "nt", cls: "is-ghost")] : side.trees, fresh: stuck ? [] : side.fresh,
                name: top ? app.t("Tree from the top down", "Árvore de cima para baixo") : app.t("Trees from the bottom up", "Árvores de baixo para cima"),
                empty: app.t("nothing decided yet", "nada decidido ainda"),
                reserving: stuck && room < 560 ? .zero : TreeView.size(of: race.finished)
            )
        }
    }

    private func message(_ race: ParserDirections, _ current: Int) -> String {
        guard example == .run else {
            switch current {
            case 0: return app.t("Nothing consumed. From the top, three rules are already promised; from the bottom, none.", "Nada consumido. De cima, três regras já estão prometidas; de baixo, nenhuma.")
            case race.moments - 1: return app.t("The same calculation, decided in opposite orders: the root first, or the root last. The trees differ in shape because LL can’t take left recursion and reads the version of the grammar with repetition.", "A mesma conta, decidida em ordens opostas: a raiz primeiro, ou a raiz por último. As árvores têm formas diferentes porque o LL não aceita recursão à esquerda e lê a versão da gramática com repetição.")
            default:
                let token = "<code>\(race.tokens[current - 1].text)</code>"
                return app.t("Read \(token). From the top it fills a place that was waiting; from the bottom it joins the pile until something is whole.", "Leu \(token). De cima, ele ocupa um lugar que já o esperava; de baixo, entra na pilha até algo ficar inteiro.")
            }
        }
        if race.blockedAt != nil {
            let left = app.t(
                "LL(\(window)) sees <code>\(race.tokens.prefix(window).map(\.text).joined(separator: " "))</code>, which begins both rules, and has to choose before consuming.",
                "O LL(\(window)) vê <code>\(race.tokens.prefix(window).map(\.text).joined(separator: " "))</code>, que começa as duas regras, e precisa escolher antes de consumir.")
            let right = current == 0
                ? app.t("LR(1) has no need to choose yet.", "O LR(1) ainda não precisa escolher.")
                : current < count ? app.t("LR(1) just stacks up the <code>a</code>s.", "O LR(1) só empilha os <code>a</code>.")
                : current == count ? app.t("LR(1) saw <code>\(last)</code> and now knows what the run was.", "O LR(1) viu o <code>\(last)</code> e agora sabe o que era a fila.")
                : app.t("LR(1) is done: S comes last.", "O LR(1) terminou: o S vem por último.")
            return left + " " + right
        }
        return current == 0
            ? app.t("With k = \(window), the last letter fits in the window: LL chooses right away. One more <code>a</code> would hide it.", "Com k = \(window), a última letra cabe na janela: o LL escolhe na hora. Mais um <code>a</code> a esconderia.")
            : current == race.moments - 1 ? app.t("Both got there. LL needed k = \(window); LR(1) needed only one token.", "Os dois chegaram. O LL precisou de k = \(window); o LR(1), de um token só.")
            : app.t("LL already promised S; LR keeps the <code>a</code>s until it sees the last letter.", "O LL já prometeu o S; o LR guarda os <code>a</code> até ver a última letra.")
    }
}
