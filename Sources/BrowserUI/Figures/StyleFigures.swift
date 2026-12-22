import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum StyleFigures: String, FigureGroup {
    case cascadeWinner = "cascade-winner"
    case valueStages = "value-stages"
    case inheritedLineHeight = "inherited-line-height"

    var body: some View {
        switch self {
        case .cascadeWinner: CascadeWinnerFigure()
        case .valueStages: ValueStagesFigure()
        case .inheritedLineHeight: InheritedLineHeightFigure()
        }
    }
}

/// As regras da leitura e a ordenação delas. O teste confere cada lugar da fila com a `cascade` do motor.
struct CascadeSketch {
    enum Origin: Int, CaseIterable { case agent, author, inline }

    struct Declaration {
        let text: String
        /// A propriedade longa e o valor dela, depois de aberto o atalho.
        let property: String
        let value: String
        var important = false
    }

    struct Rule {
        let origin: Origin
        let selector: String
        let specificity: [Int]
        let declarations: [Declaration]
        var needsDiv = false
    }

    struct Candidate {
        let origin: Origin
        let specificity: [Int]
        let declaration: Declaration

        /// Entre as importantes, a ordem das origens se inverte, mas a do autor continua abaixo do atributo.
        var rank: Int {
            guard declaration.important else { return origin.rawValue }
            return origin == .agent ? 5 : origin.rawValue + 2
        }
    }

    enum Question: CaseIterable {
        case color, colorInDiv, marginTop
        var property: String { self == .marginTop ? "margin-top" : "color" }
        var inDiv: Bool { self == .colorInDiv }
    }

    static let rules = [
        Rule(origin: .agent, selector: "p", specificity: [0, 0, 1], declarations: [
            Declaration(text: "display: block", property: "display", value: "block"),
            Declaration(text: "margin: 1em 0", property: "margin-top", value: "1em"),
        ]),
        Rule(origin: .author, selector: "p", specificity: [0, 0, 1], declarations: [
            Declaration(text: "color: gray", property: "color", value: "gray"),
            Declaration(text: "margin-top: 4px", property: "margin-top", value: "4px"),
        ]),
        Rule(origin: .author, selector: ".note", specificity: [0, 1, 0], declarations: [
            Declaration(text: "color: navy", property: "color", value: "navy"),
        ]),
        Rule(origin: .author, selector: "div p", specificity: [0, 0, 2], declarations: [
            Declaration(text: "color: red !important", property: "color", value: "red", important: true),
        ], needsDiv: true),
        Rule(origin: .inline, selector: "", specificity: [0, 0, 0], declarations: [
            Declaration(text: "color: green", property: "color", value: "green"),
        ]),
    ]

    /// Os valores de `NAMED_COLORS` que o exemplo usa.
    static let colors: [String: UInt32] = ["gray": 0x808080, "navy": 0x000080, "red": 0xFF0000, "green": 0x008000]

    /// As declarações que concorrem, da mais fraca para a mais forte.
    static func candidates(_ question: Question) -> [Candidate] {
        rules.filter { question.inDiv || !$0.needsDiv }
            .flatMap { rule in
                rule.declarations.filter { $0.property == question.property }
                    .map { Candidate(origin: rule.origin, specificity: rule.specificity, declaration: $0) }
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

private struct CascadeWinnerFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var question = CascadeSketch.Question.color

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("Property", "Propriedade"), selection: $question, options: [
                (.color, "color"),
                (.colorInDiv, lang.t("color, inside a div", "color, num div")),
                (.marginTop, "margin-top"),
            ])
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 26) {
                    collect.frame(width: 344 * s, alignment: .leading)
                    decide.frame(width: 344 * s, alignment: .leading)
                }
                VStack(alignment: .leading, spacing: 18) {
                    collect
                    decide
                }
                .frame(maxWidth: 400 * s)
            }
        }
    }

    private var collect: some View {
        stage(1, lang.t("Collect what matches", "Juntar o que casa")) {
            VStack(spacing: 6) {
                ForEach(CascadeSketch.Origin.allCases, id: \.self) { origin in
                    sheet(origin)
                }
            }
        }
    }

    private var decide: some View {
        VStack(alignment: .leading, spacing: 18) {
            stage(2, lang.t("Sort, weakest first", "Ordenar, a mais fraca primeiro")) { ladder }
            stage(3, lang.t("Take the last one", "Ficar com a última")) { result }
        }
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

    private func sheet(_ origin: CascadeSketch.Origin) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(source(origin))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(origin.tint)
            ForEach(CascadeSketch.rules.indices.filter { CascadeSketch.rules[$0].origin == origin }, id: \.self) { i in
                let rule = CascadeSketch.rules[i]
                line(rule)
                if rule.needsDiv, !question.inDiv {
                    Text(lang.t("does not match: no div around the p", "não casa: não há div em volta do p"))
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(origin.tint.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func source(_ origin: CascadeSketch.Origin) -> String {
        switch origin {
        case .agent: lang.t("browser: AGENT_CSS", "navegador: AGENT_CSS")
        case .author: lang.t("author: <style>", "autor: <style>")
        case .inline: lang.t("style attribute, in the page", "atributo style, na página")
        }
    }

    /// A regra inteira em cinza, com a declaração que concorre acesa.
    private func line(_ rule: CascadeSketch.Rule) -> some View {
        let out = rule.needsDiv && !question.inDiv
        var text = AttributedString(rule.origin == .inline ? (question.inDiv ? "<div>\n  " : "") + "<p class=\"note\" style=\"" : rule.selector + " { ")
        for (i, declaration) in rule.declarations.enumerated() {
            if i > 0 { text += AttributedString("; ") }
            var piece = AttributedString(declaration.text)
            if declaration.property == question.property, !out {
                piece.foregroundColor = rule.origin.tint
                piece.inlinePresentationIntent = .stronglyEmphasized
            }
            text += piece
        }
        text += AttributedString(rule.origin == .inline ? "\">" : " }")
        if out { text.strikethroughStyle = .single }
        return Text(text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
            .foregroundStyle(Theme.secondary)
    }

    private var ladder: some View {
        let candidates = CascadeSketch.candidates(question)
        return VStack(spacing: 3) {
            ForEach(candidates.indices, id: \.self) { i in
                if i > 0 {
                    let byOrigin = candidates[i - 1].rank != candidates[i].rank
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.down").accessibilityHidden(true)
                        Text(byOrigin
                            ? candidates[i].declaration.important ? lang.t("loses to !important", "perde para o !important") : lang.t("loses to a stronger origin", "perde para uma origem mais forte")
                            : lang.t("same origin, loses on specificity", "mesma origem, perde na especificidade"))
                    }
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 12)
                }
                row(candidates[i], wins: i == candidates.count - 1)
            }
        }
    }

    private func row(_ candidate: CascadeSketch.Candidate, wins: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return HStack(spacing: 8) {
            value(candidate.declaration.value, bold: wins)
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
                .accessibilityLabel(lang.t("wins", "vence"))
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

    /// O parágrafo numa página branca, como o navegador o pinta: as cores aqui são as do CSS do exemplo.
    private var result: some View {
        let winner = CascadeSketch.candidates(question).last!.declaration.value
        let ink = CascadeSketch.candidates(question == .colorInDiv ? .colorInDiv : .color).last!.declaration.value
        let s = scale.figureScale
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return HStack(spacing: 12) {
            Text("\(question.property): \(winner)")
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                .foregroundStyle(Theme.pass)
                .fixedSize()
            VStack(alignment: .leading, spacing: 0) {
                Rectangle()
                    .fill(question == .marginTop ? Color(hex: CascadeSketch.colors["gray"]!).opacity(0.45) : .clear)
                    .frame(height: 4 * s)
                Text(lang.t("the paragraph", "o parágrafo"))
                    .font(Theme.scaled(16, scale: scale, maxFactor: 1.4, design: .serif))
                    .foregroundStyle(Color(hex: CascadeSketch.colors[ink]!))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.white, in: shape)
            .overlay(shape.strokeBorder(Theme.tertiary.opacity(0.5)))
        }
        .accessibilityElement(children: .combine)
    }
}

/// Um `<p style="width: 50%; margin-left: 2em">` num pai de 784px com fonte de 16px.
enum ValueStages {
    static let parentWidth = 784
    static let parentFont = 16
    static let properties = ["width", "margin-left", "font-size"]
    static let cascaded = ["50%", "2em", "—"]
    static let specified = ["50%", "2em", "16px"]
    static let computed = ["50%", "32px", "16px"]
    static let used = ["392px", "32px", "16px"]
    /// Numa tela com um pixel do aparelho por px, não sobra nada para arredondar.
    static let actual = used
}

private struct ValueStagesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent

    private struct Stage {
        let name: String
        let maker: String
        var code = false
        let note: String
        let values: [String]
    }

    private var stages: [Stage] {
        [
            Stage(name: lang.t("cascaded", "em cascata"), maker: "cascade", code: true,
                  note: lang.t("only what the sheets picked", "só o que as folhas escolheram"), values: ValueStages.cascaded),
            Stage(name: lang.t("specified", "especificado"), maker: "computeStyle", code: true,
                  note: lang.t("inheritance fills the gap", "a herança preenche o vazio"), values: ValueStages.specified),
            Stage(name: lang.t("computed", "computado"), maker: "computeStyle", code: true,
                  note: lang.t("2 × 16; the 50% has to wait", "2 × 16; o 50% tem de esperar"), values: ValueStages.computed),
            Stage(name: lang.t("used", "usado"), maker: "layout",
                  note: lang.t("half of the parent's 784px", "metade dos 784px do pai"), values: ValueStages.used),
            Stage(name: lang.t("actual", "real"), maker: lang.t("screen", "tela"),
                  note: lang.t("already whole pixels", "já são pixels inteiros"), values: ValueStages.actual),
        ]
    }

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                Text(verbatim: "<p style=\"width: 50%; margin-left: 2em\">")
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                FlowLayout(spacing: 6) {
                    ValueChip(name: lang.t("parent: width", "pai: width"), value: "\(ValueStages.parentWidth)px")
                    ValueChip(name: lang.t("parent: font-size", "pai: font-size"), value: "\(ValueStages.parentFont)px")
                }
            }
            ViewThatFits(in: .horizontal) {
                grid(notes: true)
                grid(notes: false)
            }
        }
    }

    private func grid(notes: Bool) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 5) {
            GridRow {
                Color.clear.frame(width: 1, height: 1)
                ForEach(ValueStages.properties, id: \.self) { name in
                    Text(name)
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize()
                        .gridColumnAlignment(.center)
                }
                if notes { Color.clear.frame(width: 1, height: 1) }
            }
            ForEach(stages.indices, id: \.self) { i in
                let stage = stages[i]
                GridRow {
                    VStack(alignment: .leading, spacing: 1) {
                        FigureTitle(stage.name)
                        Text(stage.maker)
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: stage.code ? .monospaced : .default))
                            .foregroundStyle(Theme.secondary)
                    }
                    .fixedSize()
                    ForEach(stage.values.indices, id: \.self) { column in
                        cell(stage.values[column], changed: i > 0 && stages[i - 1].values[column] != stage.values[column])
                    }
                    if notes {
                        FigureNote(stage.note).fixedSize().padding(.leading, 8)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func cell(_ value: String, changed: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return Text(value)
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: changed ? .bold : .regular, design: .monospaced))
            .foregroundStyle(changed ? accent : Theme.text)
            .fixedSize()
            .frame(minWidth: 62 * scale.figureScale, maxWidth: .infinity, minHeight: 34 * scale.figureScale)
            .background(changed ? accent.opacity(0.16) : Theme.fill, in: shape)
            .overlay(shape.strokeBorder(changed ? accent.opacity(0.6) : .clear))
    }
}

/// Um `div` com letra de 10px e um título de 32px dentro dele.
enum InheritedLineHeight {
    static let heading: CGFloat = 32
    /// Os pixels de cada linha do título com `line-height: 150%` e com `1.5` no `div`.
    static let fromPercent: CGFloat = 15
    static let fromNumber: CGFloat = 48
}

private struct InheritedLineHeightFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        TileGrid(minimum: 290) {
            tile("line-height: 150%", div: "150% × 10 = 15px", heading: "15px", line: InheritedLineHeight.fromPercent, tint: Theme.fail,
                 note: lang.t("The `h1` inherits the 15px: its lines overlap.", "O `h1` herda os 15px: as linhas dele se sobrepõem."))
            tile("line-height: 1.5", div: "1.5", heading: "1.5 × 32 = 48px", line: InheritedLineHeight.fromNumber, tint: Theme.pass,
                 note: lang.t("The `h1` inherits the 1.5 and multiplies its own font.", "O `h1` herda o 1.5 e multiplica a própria fonte."))
        }
    }

    private func tile(_ declaration: String, div: String, heading: String, line: CGFloat, tint: Color, note: String) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 12) {
                FigureTitle(declaration, mono: true)
                HStack(spacing: 6) {
                    ValueChip(name: "div", value: div)
                    FigureArrow()
                    ValueChip(name: "h1", value: heading, tint: tint)
                }
                .fixedSize()
                FigureNote(note)
                HeadingLines(height: line, tint: tint)
            }
        }
    }
}

/// O título em duas linhas, cada uma na faixa da altura que o `line-height` lhe deu.
private struct HeadingLines: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let height: CGFloat
    let tint: Color

    var body: some View {
        let s = scale.figureScale
        let lines = [lang.t("A heading", "Um título"), lang.t("in two lines", "em duas linhas")]
        // A letra que passa da faixa de cima e da de baixo continua dentro da caixa.
        let spill = max((InheritedLineHeight.heading * 1.25 - height) / 2, 0) * s
        VStack(alignment: .leading, spacing: 0) {
            ForEach(lines.indices, id: \.self) { i in
                HStack(spacing: 8) {
                    Text(lines[i])
                        .font(.system(size: InheritedLineHeight.heading * s, weight: .bold))
                        .foregroundStyle(Theme.text)
                        .fixedSize()
                    Spacer(minLength: 0)
                    Text("\(Int(height))px")
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                        .foregroundStyle(tint)
                        .fixedSize()
                }
                .padding(.horizontal, 8)
                .frame(height: height * s)
                .background(tint.opacity(i == 0 ? 0.24 : 0.12))
            }
        }
        .padding(.vertical, spill)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("A 32px heading in two lines, each \(Int(height))px tall", "Um título de 32px em duas linhas, cada uma com \(Int(height))px de altura"))
    }
}
