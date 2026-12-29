import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Quem estava esperando?": o Earley item por item. Cada coluna é um conjunto; a cor de um item é
/// a operação que o pôs ali, e as linhas ligam o item novo aos dois que o deram.
struct EarleyStepper: View {
    typealias Place = EarleyTrace.Place

    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State private var grammar = EarleyTrace.Grammar.ambiguous
    @State private var source = "n + n + n"
    @State private var advancesNullable = false
    @State private var step = 0
    @State private var picked: Place?
    @State private var traces = BoundedCache<String, EarleyTrace>(capacity: 12)

    static func color(_ reason: EarleyTrace.Reason) -> Color {
        switch reason {
        case .start: Theme.secondary
        case .predict: TokenPalette.nonterminal
        case .scan: TokenPalette.number
        case .complete: TokenPalette.op
        }
    }

    var body: some View {
        let trace = trace(grammar)
        VStack(alignment: .leading, spacing: 14) {
            grammars
            DemoInput(text: Binding(get: { source }, set: { source = limited($0) }), presets: grammar.samples.filter { !$0.isEmpty })
            TraceSteps(step: $step, messages: trace.steps.map(\.message), kind: { kind(trace.steps[$0]) }) { step in
                VStack(alignment: .leading, spacing: 12) {
                    sets(trace, step)
                    note(trace, step)
                    TraceLegend(entries: [
                        (app.t("start", "início"), Self.color(.start), false), (app.t("predicted", "previsto"), Self.color(.predict), false),
                        (app.t("scanned", "lido"), Self.color(.scan), false), (app.t("completed", "completado"), Self.color(.complete), false),
                    ])
                    sizes(trace, step)
                }
            }
        }
        .onChange(of: grammar) { source = grammar.samples[grammar == .nullable ? 1 : 0]; restart() }
        .onChange(of: source) { restart() }
        .onChange(of: advancesNullable) { restart() }
        .onChange(of: step) { picked = nil }
    }

    private func restart() {
        step = 0
        picked = nil
    }

    private func trace(_ grammar: EarleyTrace.Grammar) -> EarleyTrace {
        traces.value(for: "\(grammar.rawValue) \(source) \(advancesNullable) \(app.language)") {
            EarleyTrace(grammar: grammar, source: source, advancesNullable: advancesNullable, language: app.language)
        }
    }

    private func limited(_ text: String) -> String {
        var words = 0
        return String(text.prefix { character in
            if !character.isWhitespace { words += 1 }
            return words <= EarleyTrace.maxWords
        })
    }

    private func kind(_ step: EarleyTrace.Step) -> StepKind {
        step.kind == .accept ? .accept : step.kind == .reject ? .error : .other
    }

    private var grammars: some View {
        FlowLayout(spacing: 10, centered: true) {
            LabelText(app.t("grammar", "gramática"), tracking: 1)
            ForEach(EarleyTrace.Grammar.allCases) { option in
                Button(name(option)) { grammar = option }.buttonStyle(ChipStyle(selected: option == grammar))
            }
            if grammar == .nullable {
                Toggle(app.t("skip empty ones when predicting", "pular vazios ao prever"), isOn: $advancesNullable)
                    .toggleStyle(.namedSwitch)
                    .controlSize(.demo(scale))
                    .font(.system(size: 12 * scale))
                    .fixedSize()
            }
        }
    }

    private func name(_ grammar: EarleyTrace.Grammar) -> String {
        switch grammar {
        case .ambiguous: "S → S \"+\" S | n"
        case .unambiguous: "S → S \"+\" n | n"
        case .nullable: "S → A B A   A → \"a\" | ε   B → \"b\" | ε"
        }
    }

    // MARK: - Os conjuntos

    private var isStacked: Bool { room < 560 }

    private func sets(_ trace: EarleyTrace, _ step: Int) -> some View {
        Group {
            if isStacked {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(trace.sets.indices, id: \.self) { k in
                        VStack(alignment: .leading, spacing: 5) {
                            header(trace, k, step)
                            FlowLayout(spacing: 5) { items(trace, k, step) }.frame(minHeight: 24 * scale, alignment: .topLeading)
                        }
                        .modifier(SetFrame(isOrigin: trace.steps[step].kind == .lookBack && trace.steps[step].origin == k))
                    }
                }
            } else {
                HStack(alignment: .top, spacing: 6) {
                    ForEach(trace.sets.indices, id: \.self) { k in
                        VStack(alignment: .leading, spacing: 5) {
                            header(trace, k, step)
                            // Os que ainda não entraram seguram a altura: a coluna não cresce a cada passo.
                            ZStack(alignment: .topLeading) {
                                VStack(alignment: .leading, spacing: 5) { items(trace, k, trace.steps.count) }.hidden()
                                VStack(alignment: .leading, spacing: 5) { items(trace, k, step) }
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .modifier(SetFrame(isOrigin: trace.steps[step].kind == .lookBack && trace.steps[step].origin == k))
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .overlayPreferenceValue(PieceFrames.self) { links(trace.steps[step], $0) }
    }

    private func header(_ trace: EarleyTrace, _ k: Int, _ step: Int) -> some View {
        HStack(spacing: 5) {
            if k > 0 {
                let word = trace.words[k - 1]
                Text(word)
                    .font(.system(size: 13 * scale, weight: .bold, design: .monospaced))
                    .foregroundStyle(word == "+" ? TokenPalette.op : TokenPalette.number)
                    .padding(.horizontal, 6)
                    .background(Theme.fillHover, in: RoundedRectangle(cornerRadius: 4))
                    .accessibilityLabel(app.t("after reading \(word)", "depois de ler \(word)"))
            }
            Text(app.t("set \(k)", "conj. \(k)"))
                .font(.system(size: 11 * scale, weight: .semibold))
                .foregroundStyle(Theme.secondary)
        }
        .lineLimit(1)
        .fixedSize()
    }

    @ViewBuilder private func items(_ trace: EarleyTrace, _ k: Int, _ step: Int) -> some View {
        let isMeasure = step == trace.steps.count
        let now = trace.steps[min(step, trace.steps.count - 1)]
        ForEach(trace.entries(in: k, through: step)) { entry in
            let chip = EarleyChip(
                entry: entry, isCurrent: now.current == entry.place, isNew: now.added == entry.place,
                isPicked: picked == entry.place, ways: entry.ways.filter { $0.step <= step }.count
            ) { picked = picked == entry.place ? nil : entry.place }
            if isMeasure { chip.accessibilityHidden(true) } else { chip.pieceFrame(entry.place).transition(.scale(scale: 0.8).combined(with: .opacity)) }
        }
    }

    // MARK: - As linhas

    private func links(_ now: EarleyTrace.Step, _ frames: [AnyHashable: Anchor<CGRect>]) -> some View {
        GeometryReader { proxy in
            if now.kind != .lookBack, let added = now.added.flatMap({ frames[AnyHashable($0)] }) {
                let sources = Set([now.current].compactMap { $0 } + now.waiting).filter { $0 != now.added }
                ForEach(Array(sources), id: \.self) { place in
                    if let anchor = frames[AnyHashable(place)] {
                        link(from: proxy[anchor], to: proxy[added], color: now.waiting.contains(place) && now.kind == .complete ? Theme.link : Theme.secondary)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func link(from a: CGRect, to b: CGRect, color: Color) -> some View {
        let goesRight = b.minX >= a.maxX
        let sameColumn = abs(a.minX - b.minX) < 2 && !isStacked
        let start = goesRight ? CGPoint(x: a.maxX, y: a.midY) : sameColumn ? CGPoint(x: a.minX + 10, y: a.maxY) : CGPoint(x: a.midX, y: a.maxY)
        let end = goesRight ? CGPoint(x: b.minX - 1, y: b.midY) : sameColumn ? CGPoint(x: b.minX + 10, y: b.minY - 1) : CGPoint(x: b.midX, y: b.minY - 1)
        return TraceArrow(from: start, to: end, bend: goesRight ? -min(abs(end.y - start.y) * 0.15, 14) : 0)
            .stroke(color, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
            .transition(.opacity)
    }

    // MARK: - A pergunta e o que um item afirma

    /// No passo que volta à origem, clicar responde à pergunta; nos outros, lê o item por extenso.
    private func note(_ trace: EarleyTrace, _ step: Int) -> some View {
        let now = trace.steps[step]
        var text = now.kind == .lookBack && !now.waiting.isEmpty
            ? app.t("Click who was waiting in set \(now.origin!), or go on to see the answer.", "Clique em quem esperava no conjunto \(now.origin!), ou siga para ver a resposta.")
            : app.t("Click an item to read what it says.", "Clique num item para ler o que ele afirma.")
        var color = Theme.secondary
        if let picked {
            let entry = trace.entry(picked)
            if now.kind == .lookBack {
                let isRight = now.waiting.contains(picked)
                color = isRight ? Theme.pass : Theme.fail
                text = verdict(entry, isRight: isRight, now, trace)
            } else {
                color = Theme.text
                text = meaning(entry, ways: entry.ways.filter { $0.step <= step }.count)
            }
        }
        return Text(text)
            .font(.system(size: 12.5 * scale))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: (isStacked ? 50 : 34) * scale, alignment: .topLeading)
    }

    private func verdict(_ entry: EarleyTrace.Entry, isRight: Bool, _ now: EarleyTrace.Step, _ trace: EarleyTrace) -> String {
        let lhs = now.current.map { trace.entry($0).item.rule.lhs } ?? "S"
        if isRight { return app.t("Right: the dot is just before \(lhs), so this item can move on.", "Certo: o ponto está logo antes de \(lhs), então este item pode avançar.") }
        if entry.place.set != now.origin {
            return app.t("Not this one: the number says the search is in set \(now.origin!), not in \(entry.place.set).", "Este não: o número manda procurar no conjunto \(now.origin!), e não no \(entry.place.set).")
        }
        guard let next = entry.item.next else { return app.t("This one is finished: it isn't waiting for anything.", "Este já terminou: não espera nada.") }
        return app.t("This one is waiting for \(next), not for \(lhs).", "Este espera \(next), e não \(lhs).")
    }

    private func meaning(_ entry: EarleyTrace.Entry, ways: Int) -> String {
        let item = entry.item, k = entry.place.set
        let read = item.rule.rhs.prefix(item.dot).joined(separator: " ")
        var text = item.dot == 0
            ? app.t("Starting \(item.rule.lhs) at \(item.origin) makes sense, and nothing of it has matched yet.", "Começar \(item.rule.lhs) em \(item.origin) faz sentido, e nada dele casou ainda.")
            : app.t("\(read) matched from \(item.origin) to \(k)", "\(read) casou de \(item.origin) a \(k)")
        if item.dot > 0 {
            text += item.next.map { app.t(", and \($0) is expected next.", ", e agora espera-se \($0).") } ?? app.t(": this \(item.rule.lhs) is complete.", ": este \(item.rule.lhs) está completo.")
        }
        if ways > 1 { text += app.t(" There were \(ways) ways to get here.", " Houve \(ways) formas de chegar aqui.") }
        return text
    }

    // MARK: - O tamanho dos conjuntos

    /// Itens por conjunto nas duas gramáticas da soma, sobre a mesma entrada.
    private func sizes(_ trace: EarleyTrace, _ step: Int) -> some View {
        let other: EarleyTrace? = switch grammar {
        case .ambiguous: self.trace(.unambiguous)
        case .unambiguous: self.trace(.ambiguous)
        case .nullable: nil
        }
        let most = max(1, (trace.sets + (other?.sets ?? [])).map(\.count).max() ?? 1)
        let unit = min(6, 46 / CGFloat(most)) * scale
        return VStack(alignment: .leading, spacing: 6) {
            PanelLabel(app.t("items per set", "itens por conjunto"), note: other == nil ? nil : app.t("solid: this grammar · outlined: the other one", "cheia: esta gramática · vazada: a outra"))
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(trace.sets.indices, id: \.self) { k in
                    HStack(alignment: .bottom, spacing: 4) {
                        bar(trace.entries(in: k, through: step).count, unit: unit, isSolid: true)
                        if let other { bar(other.sets[k].count, unit: unit, isSolid: false) }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: (46 + 16) * scale, alignment: .bottom)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app.t("Items per set", "Itens por conjunto"))
        .accessibilityValue(trace.sets.indices.map { "\(trace.entries(in: $0, through: step).count)" }.joined(separator: ", "))
    }

    private func bar(_ count: Int, unit: CGFloat, isSolid: Bool) -> some View {
        VStack(spacing: 2) {
            Text("\(count)").font(.system(size: 10 * scale, weight: isSolid ? .bold : .regular, design: .monospaced)).foregroundStyle(isSolid ? Theme.text : Theme.secondary)
            RoundedRectangle(cornerRadius: 2)
                .fill(isSolid ? Theme.link : .clear)
                .strokeBorder(isSolid ? Theme.link : Theme.secondary, lineWidth: 1)
                .frame(width: 14 * scale, height: max(CGFloat(count) * unit, 1))
        }
    }
}

private struct SetFrame: ViewModifier {
    let isOrigin: Bool

    func body(content: Content) -> some View {
        content
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .inset()
            .overlay(RoundedRectangle(cornerRadius: Theme.insetRadius).strokeBorder(isOrigin ? Theme.link : .clear, lineWidth: 2))
    }
}

/// Um item: a produção com o ponto e, na ponta, o conjunto em que ela começou.
private struct EarleyChip: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let entry: EarleyTrace.Entry
    let isCurrent: Bool
    let isNew: Bool
    let isPicked: Bool
    let ways: Int
    let pick: () -> Void

    var body: some View {
        let color = EarleyStepper.color(entry.reason)
        let shape = RoundedRectangle(cornerRadius: 5 * scale, style: .continuous)
        Button(action: pick) {
            HStack(spacing: 4) {
                production
                Text("\(entry.item.origin)")
                    .font(.system(size: 10 * scale, weight: .bold, design: .monospaced))
                    .foregroundStyle(Theme.node)
                    .frame(minWidth: 14 * scale, minHeight: 14 * scale)
                    .background(color, in: Circle())
                if ways > 1 {
                    Text("×\(ways)").font(.system(size: 10 * scale, weight: .bold, design: .monospaced)).foregroundStyle(TokenPalette.op)
                }
            }
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 5)
            .padding(.vertical, 3)
            .background(color.opacity(isNew ? 0.34 : 0.1), in: shape)
            .background(Theme.node, in: shape)
            .overlay(shape.strokeBorder(isCurrent ? Theme.text : color.opacity(0.6), lineWidth: isCurrent ? 2 : 1))
            .overlay { if isPicked { shape.strokeBorder(Theme.link, lineWidth: 2).padding(-3) } }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(entry.item.description), \(app.t("begun at", "iniciada em")) \(entry.item.origin)")
        .accessibilityValue(ways > 1 ? app.t("\(ways) ways", "\(ways) formas") : "")
    }

    private var production: some View {
        let rule = entry.item.rule
        var text = Text("\(rule.lhs)→").foregroundStyle(Theme.secondary)
        for i in 0...rule.rhs.count {
            if i == entry.item.dot { text = Text("\(text)\(Text("•").foregroundStyle(Theme.link).bold())") }
            if i < rule.rhs.count { text = Text("\(text)\(Text(rule.rhs[i]).foregroundStyle(i < entry.item.dot ? Theme.secondary : Theme.text))") }
        }
        return text.font(.system(size: 11 * scale, weight: .medium, design: .monospaced))
    }
}
