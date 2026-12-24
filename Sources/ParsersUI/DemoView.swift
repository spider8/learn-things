import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// Os diagramas interativos do guia, escolhidos pelo id que o original dava a cada figura. O
/// título e a legenda crescem com o texto (⌘+); o diagrama cresce com a largura que tem
/// (`DemoFit`), e os painéis dele se empilham quando ela falta.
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

    /// Desenhos parados, sem nada para o aluno mudar: não entram na lista "Para mexer".
    static func isInteractive(_ demo: GuideDemo) -> Bool { !["demo-conf", "demo-inc", "demo-comb"].contains(demo.id) }

    private static let compact: CGFloat = 620

    /// A largura em que o diagrama cabe folgado no tamanho de sempre. Os pequenos (duas árvores, uma
    /// lista) param de crescer antes dos outros, em vez de boiar num cartão largo; a tabela do
    /// comparativo é texto e segue só o ⌘+.
    private var design: CGFloat? {
        switch demo.id {
        case "demo-deriv", "demo-amb", "demo-conf", "demo-order", "demo-oc", "demo-earley", "demo-inc": Self.compact
        case "pick-chips": nil
        default: 920
        }
    }

    @ViewBuilder private var content: some View {
        switch demo.id {
        case "demo-rd": RecursiveDescentDemo()
        case "demo-pratt": PrattLab()
        case "pratt-loop": PrattLoopDemo()
        case "journey": JourneyDemo(demo: demo)
        case "demo-cst": CSTDemo()
        case "demo-deriv": DerivationDemo()
        case "demo-amb": AmbiguityDemo()
        case "cls-map": GrammarClassesDemo(demo: demo)
        case "demo-order": BuildOrderDemo()
        case "demo-ll": LL1Demo()
        case "demo-lr": LRDemo()
        case "demo-conf": ConflictDemo()
        case "demo-oc": OrderedChoiceDemo()
        case "demo-peg": PackratDemo()
        case "demo-comb": CombinatorDemo()
        case "demo-earley": EarleyDemo()
        case "demo-err": ErrorRecoveryDemo()
        case "demo-inc": IncrementalEditDemo()
        case "pick-chips": TechniquePickDemo(demo: demo)
        default:
            // Um diagrama novo no guia sem view própria ainda mostra o desenho estático.
            if let svg = demo.svg { SVGFigure(svg: svg) }
        }
    }

    static func name(of demo: GuideDemo, language: AppLanguage) -> String {
        switch demo.id {
        case "journey": language.t("From stream to tree", "Da fila à árvore")
        case "demo-cst": language.t("CST and AST", "CST e AST")
        case "demo-deriv": language.t("Derivations", "Derivações")
        case "demo-amb": language.t("Ambiguity", "Ambiguidade")
        case "cls-map": language.t("Grammar classes", "Classes de gramática")
        case "demo-order": language.t("Construction order", "Ordem de construção")
        case "demo-rd": language.t("Recursive descent, step by step", "Descida recursiva, passo a passo")
        case "demo-ll": language.t("Table-driven LL(1)", "LL(1) por tabela")
        case "demo-pratt": language.t("Binding powers", "Forças de ligação")
        case "demo-lr": language.t("Shift and reduce", "Empilhar e reduzir")
        case "demo-conf": language.t("Conflicts", "Conflitos")
        case "demo-oc": language.t("Ordered choice", "Escolha ordenada")
        case "demo-peg": "Packrat"
        case "demo-comb": language.t("Combinators", "Combinadores")
        case "demo-earley": "Earley"
        case "demo-err": language.t("Error recovery", "Recuperação de erros")
        case "demo-inc": language.t("Incremental editing", "Edição incremental")
        case "pick-chips": language.t("Which technique fits", "Qual técnica serve")
        case "pratt-loop": language.t("Follow the loop", "Siga o laço")
        default: demo.id
        }
    }
}
