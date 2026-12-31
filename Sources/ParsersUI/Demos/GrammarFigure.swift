import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// The figures of the lexer, grammar and table chapters, by the id the guide gives each one. The
/// data comes from `ParsersCore/Grammars`, checked in `GrammarTableTests`, `GrammarFigureTests` and
/// `TokenizerFigureTests`.
enum GrammarFigure: String, CaseIterable {
    case pipeline = "pipeline-data"
    case subsets = "subset-construction"
    case subsetGrowth = "subset-growth"
    case munch = "maximal-munch-runner"
    case tokenLoop = "token-loop"
    case lineTable = "line-table"
    case stringEscapes = "string-escapes"
    case lexerRecovery = "lexer-recovery"
    case modeStack = "mode-stack"
    case ladder = "chomsky-ladder"
    case derivation = "derivation-player"
    case readings = "ambiguity-counter"
    case danglingElse = "dangling-else"
    case directions = "two-directions"
    case leftRecursion = "left-recursion-stack"
    case fixpoint = "first-follow-fixpoint"
    case ll1Conflicts = "ll1-conflict-lab"
    case rewrite = "left-recursion-rewrite"
    case lrConflicts = "lr-conflict-lab"
    case automaton = "lr0-automaton-builder"
    case merge = "lr-lookahead-merge"

    /// The width at which the drawing fits comfortably at scale 1 (`DemoFit`).
    var design: CGFloat { self == .danglingElse || self == .subsetGrowth ? 720 : 860 }

    func name(for language: AppLanguage) -> String {
        switch self {
        case .pipeline: language.t("One program, five forms", "Um programa, cinco formas")
        case .subsets: language.t("Subset construction", "Construção por subconjuntos")
        case .subsetGrowth: language.t("How many states", "Quantos estados")
        case .munch: language.t("Maximal munch", "Maior casamento")
        case .tokenLoop: language.t("The tokenizer’s loop", "O laço do tokenizador")
        case .lineTable: language.t("Line and column", "Linha e coluna")
        case .stringEscapes: language.t("Escapes", "Escapes")
        case .lexerRecovery: language.t("Carrying on after an error", "Continuar depois do erro")
        case .modeStack: language.t("The stack of modes", "A pilha de modos")
        case .ladder: language.t("Chomsky’s ladder", "A escada de Chomsky")
        case .derivation: language.t("Derive it yourself", "Derive você mesmo")
        case .readings: language.t("Counting readings", "Contar leituras")
        case .danglingElse: language.t("The dangling else", "O else pendente")
        case .directions: language.t("Deciding before and after", "Decidir antes e depois")
        case .leftRecursion: language.t("Left recursion", "Recursão à esquerda")
        case .fixpoint: language.t("FIRST and FOLLOW", "FIRST e FOLLOW")
        case .ll1Conflicts: language.t("LL(1) conflicts", "Conflitos LL(1)")
        case .rewrite: language.t("Removing left recursion", "Tirar a recursão à esquerda")
        case .lrConflicts: language.t("Shift or reduce?", "Empilhar ou reduzir?")
        case .automaton: language.t("Building the automaton", "Construir o autômato")
        case .merge: language.t("SLR, LR(1) and LALR", "SLR, LR(1) e LALR")
        }
    }

    @MainActor @ViewBuilder var view: some View {
        switch self {
        case .automaton: AutomatonBuilderFigure()
        case .lrConflicts: ConflictLabFigure()
        case .merge: LookaheadMergeFigure()
        case .fixpoint: FirstFollowFigure()
        case .ll1Conflicts: LL1ConflictFigure()
        case .rewrite: LeftRecursionRewriteFigure()
        case .leftRecursion: LeftRecursionFigure()
        case .subsets: SubsetFigure()
        case .subsetGrowth: SubsetGrowthFigure()
        case .munch: MunchFigure()
        case .pipeline: PipelineFigure()
        case .tokenLoop: TokenLoopFigure()
        case .lineTable: LineTableFigure()
        case .stringEscapes: StringEscapesFigure()
        case .lexerRecovery: LexerRecoveryFigure()
        case .modeStack: ModeStackFigure()
        case .ladder: LadderFigure()
        case .derivation: DerivationFigure()
        case .readings: ReadingsFigure()
        case .danglingElse: DanglingElseFigure()
        case .directions: DirectionsFigure()
        }
    }
}

/// What a step says.
struct StepText {
    let html: String
    var kind = StepKind.other

    init(_ html: String, _ kind: StepKind = .other) {
        self.html = html
        self.kind = kind
    }
}

/// A course step-by-step: the buttons and message on top, the drawing below, centered. Switching
/// the example calls for an `.id(exemplo)`, which restarts from the first step.
struct DemoSteps<Drawing: View>: View {
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.figureStep) private var photographed
    @State private var index: Int
    let messages: [StepText]
    let drawing: (Int) -> Drawing

    init(_ messages: [StepText], start: Int = 0, @ViewBuilder drawing: @escaping (Int) -> Drawing) {
        self.messages = messages
        self.drawing = drawing
        _index = State(initialValue: start)
    }

    var body: some View {
        let current = min(photographed ?? index, messages.count - 1)
        VStack(alignment: .leading, spacing: 16) {
            StepperBar(
                index: photographed == nil ? $index : .constant(current), count: messages.count,
                message: messages[current].html, kind: messages[current].kind, reserving: messages.map(\.html)
            )
            drawing(current)
                .frame(maxWidth: .infinity)
                .animation(still ? nil : .smooth(duration: 0.45), value: current)
        }
    }
}

/// A standalone grammar symbol in a figure: the color says whether it's a terminal or not.
struct SymbolChip: View {
    @Environment(\.textScale) private var scale
    let text: String
    let kind: String
    var strong = false
    var size: CGFloat = 13

    var body: some View {
        let color = KindColor.of(kind)
        Text(text)
            .font(Theme.scaled(size, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(color)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, size * 0.5)
            .padding(.vertical, size * 0.24)
            .background(color.opacity(strong ? 0.26 : 0.09), in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).strokeBorder(color.opacity(strong ? 0.9 : 0.4), lineWidth: strong ? 1.6 : 1))
    }
}

extension ContextFreeGrammar {
    /// The color category of a symbol in this grammar.
    func kind(_ symbol: String) -> String { isNonterminal(symbol) ? "nt" : SymbolKind.of(symbol) }
}

/// The choice between a figure's examples or modes, segmented when it fits.
struct FigureChoice<Value: Hashable>: View {
    @Environment(\.textScale) private var scale
    let label: String
    @Binding var selection: Value
    let options: [(Value, String)]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Picker(label, selection: $selection) { ForEach(options, id: \.0) { Text($0.1).tag($0.0) } }
                .pickerStyle(.segmented).labelsHidden().segmentedSize(scale).fixedSize()
            FlowLayout(spacing: 6) {
                ForEach(options, id: \.0) { value, title in
                    Button(title) { selection = value }
                        .buttonStyle(ChipStyle(selected: value == selection))
                        .accessibilityAddTraits(value == selection ? .isSelected : [])
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel(label)
    }
}
