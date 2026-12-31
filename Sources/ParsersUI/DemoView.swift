import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// The guide's interactive diagrams, chosen by the id the original gave each figure. The title and
/// caption grow with the text (⌘+); the diagram grows with the width it has (`DemoFit`), and its
/// panels stack when there isn't enough.
struct DemoView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let demo: GuideDemo

    var body: some View {
        FigureCard(title: demo.title ?? Self.name(of: demo, language: app.language), caption: demo.caption?.isEmpty == false ? demo.caption : nil) {
            if let design {
                content.fitsDemo(design: design)
            } else {
                content
            }
        }
        .frame(maxWidth: design == Self.compact ? Self.compact * DemoFit.limit * max(scale, 1) + 32 : .infinity)
        .frame(maxWidth: .infinity)
    }

    private static let compact: CGFloat = 620

    /// The width at which the diagram fits comfortably at the usual size. The small ones (two
    /// trees, a list) stop growing before the others, instead of floating in a wide card; the
    /// comparison table is text and only follows ⌘+.
    private var design: CGFloat? {
        switch demo.id {
        case "demo-amb", "demo-oc": Self.compact
        case "pick-chips": nil
        default: GrammarFigure(rawValue: demo.id)?.design ?? 920
        }
    }

    @ViewBuilder private var content: some View {
        switch demo.id {
        case "demo-rd": RecursiveDescentDemo()
        case "demo-pratt": PrattLab()
        case "pratt-loop": PrattLoopDemo()
        case "journey": JourneyDemo(demo: demo)
        case "demo-cst": CSTDemo()
        case "demo-amb": AmbiguityDemo()
        case "cls-map": GrammarClassesDemo(demo: demo)
        case "demo-ll": LL1Demo()
        case "demo-lr": LRDemo()
        case "demo-oc": OrderedChoiceDemo()
        case "demo-peg": PackratDemo()
        case "demo-err": ErrorRecoveryDemo()
        case "pick-chips": TechniquePickDemo(demo: demo)
        case "packrat-memo-table": PackratMemoTable()
        case "peg-greedy-star": GreedyStarDemo()
        case "combinator-run": CombinatorRunDemo()
        case "earley-stepper": EarleyStepper()
        case "sppf-forest": ForestDemo()
        case "glr-graph-stack": GLRDemo()
        case "cyk-triangle": CYKDemo()
        case "incremental-reparse": IncrementalDemo()
        case "panic-mode-stepper": PanicModeDemo()
        case "red-green-tree": RedGreenDemo()
        case "indent-stack": IndentDemo()
        case "pratt-disputes": PrattDisputes()
        case "parser-timeline": TimelineDemo()
        case _ where GrammarFigure(rawValue: demo.id) != nil: GrammarFigure(rawValue: demo.id)?.view
        default:
            // A new diagram in the guide with no view of its own still shows the static drawing.
            if let svg = demo.svg { SVGFigure(svg: svg) }
        }
    }

    static func name(of demo: GuideDemo, language: AppLanguage) -> String {
        switch demo.id {
        case "journey": language.t("From stream to tree", "Da fila à árvore")
        case "demo-cst": language.t("CST and AST", "CST e AST")
        case "demo-amb": language.t("Ambiguity", "Ambiguidade")
        case "cls-map": language.t("Grammar classes", "Classes de gramática")
        case "demo-rd": language.t("Recursive descent, step by step", "Descida recursiva, passo a passo")
        case "demo-ll": language.t("Table-driven LL(1)", "LL(1) por tabela")
        case "demo-pratt": language.t("Binding powers", "Forças de ligação")
        case "demo-lr": language.t("Shift and reduce", "Empilhar e reduzir")
        case "demo-oc": language.t("Ordered choice", "Escolha ordenada")
        case "demo-peg": "Packrat"
        case "demo-err": language.t("Error recovery", "Recuperação de erros")
        case "pick-chips": language.t("Which technique fits", "Qual técnica serve")
        case "pratt-loop": language.t("Follow the loop", "Siga o laço")
        case "combinator-run": language.t("Combinators, call by call", "Combinadores, chamada a chamada")
        case "earley-stepper": language.t("Earley, item by item", "Earley, item por item")
        case "sppf-forest": language.t("The parse forest", "A floresta de árvores")
        case "glr-graph-stack": language.t("GLR, a stack that splits", "GLR, a pilha que se divide")
        case "incremental-reparse": language.t("Parsing again after an edit", "Analisar de novo depois de uma edição")
        case "panic-mode-stepper": language.t("Panic mode, token by token", "O modo pânico, token por token")
        case "red-green-tree": language.t("The green tree and the red one", "A árvore verde e a vermelha")
        case "indent-stack": language.t("INDENT and DEDENT", "INDENT e DEDENT")
        case "pratt-disputes": language.t("Three disputes", "Três disputas")
        case "parser-timeline": language.t("Six decades in one line", "Seis décadas em uma linha")
        case "cyk-triangle": language.t("The CYK table", "A tabela do CYK")
        case "peg-greedy-star": language.t("The greedy star", "A repetição gulosa")
        case "packrat-memo-table": language.t("One cell per question", "Uma célula por pergunta")
        default: GrammarFigure(rawValue: demo.id)?.name(for: language) ?? demo.id
        }
    }
}
