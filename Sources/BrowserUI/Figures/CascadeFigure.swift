import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// The reading's rules, what the learner changed in them and the queue they form. The test checks
/// the winner of each combination against the engine's `cascade`.
nonisolated struct CascadeSketch: Hashable, Sendable {
    enum Origin: Int, CaseIterable, Sendable { case agent, author, inline }
    enum RuleID: Int, CaseIterable, Sendable { case agent, gray, teal, note, inDiv, inline }

    struct Declaration: Sendable {
        let text: String
        /// The longhand property and its value, after expanding the shorthand.
        let property: String
        let value: String
    }

    struct Rule: Identifiable, Sendable {
        let id: RuleID
        let origin: Origin
        let selector: String
        let specificity: [Int]
        let declarations: [Declaration]
    }

    enum Question: CaseIterable, Sendable {
        case color, colorInDiv, marginTop
        var property: String { self == .marginTop ? "margin-top" : "color" }
        var inDiv: Bool { self == .colorInDiv }
    }

    /// The key that decided between two neighbors in the queue.
    enum Key: Sendable { case importance, origin, specificity, order }

    struct Candidate: Identifiable, Equatable, Sendable {
        let id: RuleID
        let origin: Origin
        let specificity: [Int]
        let value: String
        let important: Bool

        /// Among the important ones, the order of the origins is reversed, but the author's stays
        /// below the attribute.
        var rank: Int {
            guard important else { return origin.rawValue }
            return origin == .agent ? 5 : origin.rawValue + 2
        }

        func key(over other: Candidate) -> Key {
            if rank != other.rank { return important == other.important ? .origin : .importance }
            return specificity == other.specificity ? .order : .specificity
        }
    }

    var on: Set<RuleID> = [.agent, .gray, .note, .inDiv, .inline]
    var important: Set<RuleID> = [.inDiv]
    var swapped = false

    static let all: [Rule] = [
        Rule(id: .agent, origin: .agent, selector: "p", specificity: [0, 0, 1], declarations: [
            Declaration(text: "display: block", property: "display", value: "block"),
            Declaration(text: "margin: 1em 0", property: "margin-top", value: "1em"),
        ]),
        Rule(id: .gray, origin: .author, selector: "p", specificity: [0, 0, 1], declarations: [
            Declaration(text: "color: gray", property: "color", value: "gray"),
            Declaration(text: "margin-top: 4px", property: "margin-top", value: "4px"),
        ]),
        Rule(id: .teal, origin: .author, selector: "p", specificity: [0, 0, 1], declarations: [
            Declaration(text: "color: teal", property: "color", value: "teal"),
        ]),
        Rule(id: .note, origin: .author, selector: ".note", specificity: [0, 1, 0], declarations: [
            Declaration(text: "color: navy", property: "color", value: "navy"),
        ]),
        Rule(id: .inDiv, origin: .author, selector: "div p", specificity: [0, 0, 2], declarations: [
            Declaration(text: "color: red", property: "color", value: "red"),
        ]),
        Rule(id: .inline, origin: .inline, selector: "", specificity: [0, 0, 0], declarations: [
            Declaration(text: "color: green", property: "color", value: "green"),
        ]),
    ]

    /// The `NAMED_COLORS` values the example uses.
    static let colors: [String: UInt32] = ["gray": 0x808080, "teal": 0x008080, "navy": 0x000080, "red": 0xFF0000, "green": 0x008000]

    /// The rules in the order in which they are written: the button swaps the author's first two.
    var rules: [Rule] {
        var rules = Self.all
        if swapped { rules.swapAt(1, 2) }
        return rules
    }

    func text(_ declaration: Declaration, of rule: Rule) -> String {
        declaration.text + (declaration.property == "color" && important.contains(rule.id) ? " !important" : "")
    }

    /// The competing declarations, from the weakest to the strongest.
    func candidates(_ question: Question) -> [Candidate] {
        rules.filter { on.contains($0.id) && (question.inDiv || $0.id != .inDiv) }
            .flatMap { rule in
                rule.declarations.filter { $0.property == question.property }.map {
                    Candidate(id: rule.id, origin: rule.origin, specificity: rule.specificity, value: $0.value,
                              important: $0.property == "color" && important.contains(rule.id))
                }
            }
            .enumerated()
            .sorted { a, b in
                let left = [a.element.rank] + a.element.specificity + [a.offset]
                return left.lexicographicallyPrecedes([b.element.rank] + b.element.specificity + [b.offset])
            }
            .map(\.element)
    }
}

private extension CascadeSketch.Origin {
    var tint: Color {
        switch self {
        case .agent: TokenPalette.type
        case .author: TokenPalette.identifier
        case .inline: TokenPalette.keyword
        }
    }

    func name(_ lang: AppLanguage) -> String {
        switch self {
        case .agent: lang.t("browser", "navegador")
        case .author: lang.t("author", "autor")
        case .inline: lang.t("style attribute", "atributo style")
        }
    }
}

struct CascadeWinnerFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var question = CascadeSketch.Question.color
    @State private var sketch = CascadeSketch()

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("Property", "Propriedade"), selection: $question, options: [
                (.color, "color"),
                (.colorInDiv, lang.t("color, inside a div", "color, num div")),
                (.marginTop, "margin-top"),
            ])
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 24) {
                    collect.frame(width: 352 * s, alignment: .leading)
                    decide.frame(width: 336 * s, alignment: .leading)
                }
                VStack(alignment: .leading, spacing: 18) {
                    collect
                    decide
                }
                .frame(maxWidth: 420 * s)
            }
            Button(lang.t("Start over", "Recomeçar"), systemImage: "arrow.uturn.backward") { sketch = CascadeSketch() }
                .figureControls()
                .disabled(sketch == CascadeSketch())
        }
        .motionSafeAnimation(.snappy(duration: 0.38), value: sketch)
        .motionSafeAnimation(.snappy(duration: 0.38), value: question)
    }

    private func stage(_ number: Int, _ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                StageNumber(number: number)
                FigureTitle(title)
            }
            content()
        }
    }

    // MARK: collect

    private var collect: some View {
        stage(1, lang.t("Collect what matches", "Juntar o que casa")) {
            VStack(spacing: 6) {
                ForEach(CascadeSketch.Origin.allCases, id: \.self) { sheet($0) }
            }
        }
    }

    private func sheet(_ origin: CascadeSketch.Origin) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                PartLabel(source(origin), tint: origin.tint)
                Spacer(minLength: 0)
                if origin == .author {
                    Button(lang.t("Swap the first two", "Trocar as duas primeiras"), systemImage: "arrow.up.arrow.down") { sketch.swapped.toggle() }
                        .figureControls()
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                        .fixedSize()
                }
            }
            if origin == .inline {
                Text(verbatim: (question.inDiv ? "<div> " : "") + "<p class=\"note\" style=\"…\">")
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
            }
            ForEach(sketch.rules.filter { $0.origin == origin }) { line($0) }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(origin.tint.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    private func source(_ origin: CascadeSketch.Origin) -> String {
        switch origin {
        case .agent: lang.t("browser: AGENT_CSS", "navegador: AGENT_CSS")
        case .author: lang.t("author: <style>", "autor: <style>")
        case .inline: lang.t("style attribute", "atributo style")
        }
    }

    /// The rule: its switch, the competing declaration highlighted, and the `!important` button.
    private func line(_ rule: CascadeSketch.Rule) -> some View {
        let on = sketch.on.contains(rule.id)
        let far = rule.id == .inDiv && !question.inDiv
        let counts = on && !far
        let loud = sketch.important.contains(rule.id)
        return HStack(alignment: .firstTextBaseline, spacing: 7) {
            Button {
                if on { sketch.on.remove(rule.id) } else { sketch.on.insert(rule.id) }
            } label: {
                Image(systemName: on ? "checkmark.square.fill" : "square")
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(on ? rule.origin.tint : Theme.tertiary)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(on ? lang.t("Turn the rule off", "Desligar a regra") : lang.t("Turn the rule on", "Ligar a regra"))
            VStack(alignment: .leading, spacing: 1) {
                source(rule, counts: counts)
                if far { PartLabel(lang.t("does not match: no div around the p", "não casa: não há div em volta do p")) }
            }
            Spacer(minLength: 0)
            if rule.origin != .agent {
                Button {
                    if loud { sketch.important.remove(rule.id) } else { sketch.important.insert(rule.id) }
                } label: {
                    Text(verbatim: "!")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .heavy, design: .monospaced))
                        .foregroundStyle(loud ? Theme.text : Theme.secondary)
                        .frame(width: 22 * scale.figureScale, height: 20 * scale.figureScale)
                        .background(TokenPalette.op.opacity(loud ? 0.34 : 0), in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).strokeBorder(loud ? TokenPalette.op : Theme.tertiary.opacity(0.6)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("!important")
                .accessibilityLabel(loud ? lang.t("Remove !important from color", "Tirar o !important da color") : lang.t("Mark color !important", "Marcar a color como !important"))
            }
        }
        .opacity(on ? 1 : 0.6)
    }

    private func source(_ rule: CascadeSketch.Rule, counts: Bool) -> some View {
        var text = AttributedString(rule.origin == .inline ? "" : rule.selector + " { ")
        for (i, declaration) in rule.declarations.enumerated() {
            if i > 0 { text += AttributedString("; ") }
            var piece = AttributedString(sketch.text(declaration, of: rule))
            if declaration.property == question.property, counts {
                piece.foregroundColor = rule.origin.tint
                piece.inlinePresentationIntent = .stronglyEmphasized
            }
            text += piece
        }
        if rule.origin != .inline { text += AttributedString(" }") }
        if !counts { text.strikethroughStyle = .single }
        return Text(text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: sort

    private var decide: some View {
        VStack(alignment: .leading, spacing: 18) {
            stage(2, lang.t("Sort, weakest first", "Ordenar, a mais fraca primeiro")) {
                ZStack(alignment: .topLeading) {
                    // The longest queue the switches can reach reserves the height.
                    ladder(CascadeSketch(on: Set(CascadeSketch.RuleID.allCases)).candidates(.colorInDiv)).hidden().accessibilityHidden(true)
                    ladder(sketch.candidates(question))
                }
            }
            stage(3, lang.t("Take the last one", "Ficar com a última")) { result }
        }
    }

    private func ladder(_ candidates: [CascadeSketch.Candidate]) -> some View {
        VStack(spacing: 3) {
            ForEach(Array(candidates.enumerated()), id: \.element.id) { i, candidate in
                VStack(spacing: 3) {
                    if i > 0 { reason(candidate.key(over: candidates[i - 1])) }
                    row(candidate, wins: i == candidates.count - 1)
                }
                .transition(.opacity)
            }
            if candidates.isEmpty {
                FigureNote(lang.t("Nobody declares `\(question.property)`: the queue is empty.", "Ninguém declara `\(question.property)`: a fila está vazia."))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
            }
        }
    }

    private func reason(_ key: CascadeSketch.Key) -> some View {
        let text = switch key {
        case .importance: lang.t("loses to an `!important`", "perde para um `!important`")
        case .origin: lang.t("loses to a stronger **origin**", "perde para uma **origem** mais forte")
        case .specificity: lang.t("same origin, loses on **specificity**", "mesma origem, perde na **especificidade**")
        case .order: lang.t("the rest is equal, loses on **order**", "o resto empata, perde na **ordem**")
        }
        return HStack(spacing: 5) {
            Image(systemName: "arrow.down")
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(accent)
                .accessibilityHidden(true)
            FigureNote(text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 12)
    }

    private func row(_ candidate: CascadeSketch.Candidate, wins: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return HStack(spacing: 8) {
            value(candidate.value, bold: wins)
            if candidate.important { PartLabel("!", tint: TokenPalette.op).fixedSize() }
            Spacer(minLength: 4)
            Text(candidate.origin.name(lang))
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium))
                .foregroundStyle(candidate.origin.tint)
            if candidate.origin != .inline {
                Text("(" + candidate.specificity.map(String.init).joined(separator: ",") + ")")
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
            }
            Image(systemName: "checkmark.circle.fill")
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.pass)
                .opacity(wins ? 1 : 0)
                .accessibilityHidden(!wins)
                .accessibilityLabel(lang.t("wins", "vence")).accessibilityRemoveTraits(.isSelected)
        }
        .lineLimit(1)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(wins ? Theme.pass.opacity(0.14) : Theme.fill, in: shape)
        .overlay(shape.strokeBorder(wins ? Theme.pass.opacity(0.6) : Theme.hairline))
        .accessibilityElement(children: .combine)
    }

    private func value(_ value: String, bold: Bool) -> some View {
        HStack(spacing: 6) {
            if let hex = CascadeSketch.colors[value] {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(Color(hex: hex))
                    .strokeBorder(Theme.tertiary)
                    .frame(width: 13 * scale.figureScale, height: 13 * scale.figureScale)
                    .accessibilityHidden(true)
            }
            Text(value)
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: bold ? .bold : .regular, design: .monospaced))
                .foregroundStyle(Theme.text)
        }
    }

    // MARK: take the last one

    /// The paragraph on a white page, as the browser paints it: the colors here are those of the
    /// example's CSS.
    private var result: some View {
        let winner = sketch.candidates(question).last?.value
        let ink = sketch.candidates(question == .colorInDiv ? .colorInDiv : .color).last.flatMap { CascadeSketch.colors[$0.value] } ?? 0
        let s = scale.figureScale
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return HStack(spacing: 12) {
            Text(winner.map { "\(question.property): \($0)" } ?? (question == .marginTop ? lang.t("initial: 0", "inicial: 0") : lang.t("inherited", "herdada")))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                .foregroundStyle(winner == nil ? Theme.secondary : Theme.pass)
                .fixedSize()
            VStack(alignment: .leading, spacing: 0) {
                Rectangle()
                    .fill(question == .marginTop ? Color(hex: CascadeSketch.colors["gray"]!).opacity(0.45) : .clear)
                    .frame(height: (question == .marginTop ? winner == "1em" ? 16 : winner == nil ? 0 : 4 : 4) * s)
                Text(lang.t("the paragraph", "o parágrafo"))
                    .font(Theme.scaled(16, scale: scale, maxFactor: 1.4, design: .serif))
                    .foregroundStyle(Color(hex: ink))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.white, in: shape)
            .overlay(shape.strokeBorder(Theme.tertiary.opacity(0.5)))
        }
        .frame(minHeight: 50 * s, alignment: .top)
        .accessibilityElement(children: .combine)
    }
}
