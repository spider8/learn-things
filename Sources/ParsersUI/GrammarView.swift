import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// O calc.gram que a bancada usa: editável, analisado a cada tecla e desenhado como diagramas.
struct GrammarView: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale
    @AppStorage(SettingsKey.vimMode) private var vimMode = false
    @Environment(\.pane) private var pane

    var body: some View {
        let analysis = app.grammarAnalysis
        // Com largura para as duas colunas, a gramática e a análise ficam ao lado dos diagramas.
        let columns = pane.size.width >= 1040 * min(scale, 1.5)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow(app.t("Build your parser", "Construa seu parser"), color: Catalog.item(for: .grammar, language: app.language)?.section.color ?? Theme.link)
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(CalcGrammar.fileName)
                            .font(Theme.screenTitle(scale))
                            .foregroundStyle(Theme.text)
                        Text(app.grammarSummary)
                            .font(Theme.scaled(13, scale: scale))
                            .foregroundStyle(Theme.secondary)
                    }
                }
                // `AnyLayout`, para o editor não ser refeito quando a janela cruza o limite.
                let layout = columns
                    ? AnyLayout(HStackLayout(alignment: .top, spacing: 32))
                    : AnyLayout(VStackLayout(alignment: .leading, spacing: 18))
                layout {
                    VStack(alignment: .leading, spacing: 18) {
                        editor(analysis)
                        switch analysis {
                        case .success(let result):
                            AnalysisPanel(analysis: result)
                        case .failure(let error):
                            Label(message(error), systemImage: "exclamationmark.triangle.fill")
                                .font(Theme.scaled(13, scale: scale))
                                .foregroundStyle(Theme.fail)
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .tinted(Theme.fail)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    VStack(alignment: .leading, spacing: 10) {
                        if case .success = analysis {
                            LabelText(app.t("Syntax diagrams", "Diagramas de sintaxe"))
                            GrammarPanel(grammar: app.progress.grammar, limit: 1.25)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
            }
            .frame(maxWidth: columns ? Theme.labMaxWidth : 860 * min(scale, 1.3), alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 60)
            .frame(maxWidth: .infinity)
        }
    }

    private func editor(_ analysis: Result<GrammarAnalysis, any Error>) -> some View {
        @Bindable var progress = app.progress
        let defaultGrammar = CalcGrammar.source(for: app.language)
        // Uma gramática maior que o espaço de sempre empurra a borda, até metade da janela.
        let lines = CGFloat(progress.grammar.split(separator: "\n", omittingEmptySubsequences: false).count)
        let vimBar = vimMode ? CodeEditor.vimBarHeight(fontSize: 13 * scale) : 0
        let height = max(210, min((lines + 2) * 16, pane.size.height / 2 / scale)) * scale + vimBar
        return VStack(alignment: .leading, spacing: 8) {
            CodeEditor(text: $progress.grammar, language: .ebnf, palette: CodePalette.editor, marks: marks(analysis))
                // A mesma quantidade de linhas à vista em qualquer tamanho de texto.
                .frame(height: height)
                .background(Theme.panel)
                .clipShape(.rect(cornerRadius: Theme.insetRadius))
                .overlay(RoundedRectangle(cornerRadius: Theme.insetRadius).strokeBorder(Theme.hairline))
            HStack(spacing: 10) {
                Button(app.t("Restore original", "Restaurar o original")) { progress.grammar = defaultGrammar }
                    .disabled(progress.grammar == defaultGrammar)
                Button(app.t("Open in bench", "Abrir na bancada")) { nav.go(.bench) }
                Spacer()
                Text(app.t("Saved automatically.", "Salvo automaticamente.")).font(.system(size: 11)).foregroundStyle(Theme.secondary)
            }
            .controlSize(.small)
        }
    }

    private func marks(_ analysis: Result<GrammarAnalysis, any Error>) -> [LineMark] {
        guard case .failure(let error) = analysis, let e = error as? EBNFError else { return [] }
        let line = app.progress.grammar.prefix(e.offset).reduce(1) { $1 == "\n" ? $0 + 1 : $0 }
        return [LineMark(line: line, message: e.message)]
    }

    private func message(_ error: any Error) -> String {
        guard let e = error as? EBNFError else { return error.localizedDescription }
        let line = app.progress.grammar.prefix(e.offset).reduce(1) { $1 == "\n" ? $0 + 1 : $0 }
        return app.t("Line \(line): \(e.message)", "Linha \(line): \(e.message)")
    }
}

/// Analysis findings, each with what it means for the parsing techniques.
private struct AnalysisPanel: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let analysis: GrammarAnalysis

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LabelText(app.t("Analysis", "Análise"))
            finding(
                ok: analysis.leftRecursive.isEmpty,
                title: analysis.leftRecursive.isEmpty
                    ? app.t("No left recursion", "Sem recursão à esquerda")
                    : app.t("Left recursion in ", "Recursão à esquerda em ") + names(analysis.leftRecursive),
                detail: analysis.leftRecursive.isEmpty
                    ? app.t("With this grammar, recursive descent on the bench finishes instead of looping.", "Com esta gramática, a descida recursiva da bancada termina, em vez de entrar em laço.")
                    : app.t(
                        "A function that calls itself before consuming any token never terminates: recursive descent loops forever. Pratt and LR(1) don't mind. For descent, replace <code>expr = expr \"+\" term | term</code> with <code>expr = term { \"+\" term }</code>.",
                        "Uma função que chama a si mesma antes de consumir qualquer token nunca termina: a descida recursiva entra em laço. Pratt e LR(1) não se importam. Para a descida, troque <code>expr = expr \"+\" termo | termo</code> por <code>expr = termo { \"+\" termo }</code>."
                    )
            )
            finding(
                ok: analysis.undefined.isEmpty,
                title: analysis.undefined.isEmpty
                    ? app.t("All names defined", "Todos os nomes definidos")
                    : app.t("Used without definition: ", "Usados sem definição: ") + names(analysis.undefined),
                detail: analysis.undefined.isEmpty
                    ? app.t("Every referenced nonterminal has its own rule.", "Cada não terminal usado tem a sua regra.")
                    : app.t("The parser would have no function to call at those points.", "O parser não teria função para chamar nesses pontos.")
            )
            finding(
                ok: analysis.unreachable.isEmpty,
                title: analysis.unreachable.isEmpty
                    ? app.t("All rules reachable", "Todas as regras alcançáveis")
                    : app.t("Never reached: ", "Nunca alcançadas: ") + names(analysis.unreachable),
                detail: analysis.unreachable.isEmpty
                    ? app.t("Starting from <code>\(analysis.rules.first?.name ?? "")</code>, every rule is used.", "Partindo de <code>\(analysis.rules.first?.name ?? "")</code>, toda regra é usada.")
                    : app.t("No path from the first rule reaches them; they are dead code.", "Nenhum caminho a partir da primeira regra chega até elas; é código morto.")
            )
            if !analysis.nullable.isEmpty {
                finding(
                    ok: true,
                    title: app.t("Can match empty: ", "Podem não ler nada: ") + names(analysis.nullable.sorted()),
                    detail: app.t(
                        "Nullable rules let the next symbol pass through, so they count when checking for left recursion.",
                        "Regras anuláveis deixam passar o símbolo seguinte, e por isso contam na busca por recursão à esquerda."
                    )
                )
            }
        }
    }

    private func names(_ list: [String]) -> String { list.joined(separator: ", ") }

    private func finding(ok: Bool, title: String, detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(ok ? Theme.pass : Theme.warn)
                .font(Theme.scaled(14, scale: scale, maxFactor: 1.4))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(Theme.scaled(13, scale: scale, weight: .semibold)).foregroundStyle(Theme.text)
                GuideText(html: detail, size: 13, color: Theme.secondary, design: .default)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

struct GrammarInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    LabelText(app.t("Grammar", "Gramática"))
                    Text(CalcGrammar.fileName)
                        .font(Theme.panelTitle(scale))
                        .foregroundStyle(Theme.text)
                }
                GuideText(html: app.t(
                    """
                    <p>This is the bench's calculator grammar, in EBNF. Each rule defines a name in terms of other names and quoted terminals.</p>
                    <p>The bench doesn't build a parser from what you write here. It always parses the calculator, with numbers, <code>+ - * / ^</code>, unary minus and parentheses, and takes one thing from this file: whether it is left-recursive. The analysis and the diagrams do follow your rules.</p>
                    <p>The original version is intentionally left-recursive: it's the most direct way to say that <code>8 - 3 - 2</code> groups to the left, and it's precisely what breaks recursive descent. Rewrite it with repetition and return to the bench to see descent work.</p>
                    """,
                    """
                    <p>Esta é a gramática da calculadora da bancada, em EBNF. Cada regra diz como um nome se escreve em termos de outros nomes e de terminais entre aspas.</p>
                    <p>A bancada não monta um parser com o que você escreve aqui. Ela analisa sempre a calculadora, com números, <code>+ - * / ^</code>, menos unário e parênteses, e só tira uma coisa deste arquivo: se há recursão à esquerda. A análise e os diagramas, sim, seguem as suas regras.</p>
                    <p>A versão original é recursiva à esquerda de propósito: é o jeito mais direto de dizer que <code>8 - 3 - 2</code> agrupa pela esquerda, e é exatamente o que derruba a descida recursiva. Reescreva com repetição e volte à bancada para ver a descida funcionar.</p>
                    """
                ), size: 13.5, color: Theme.prose, design: .default)
                LabelText(app.t("Notation", "Notação")).padding(.top, 4)
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 7) {
                    row("a = … ;", app.t("defines rule a", "define a regra a"))
                    row("a b", app.t("a followed by b", "a seguido de b"))
                    row("a | b", app.t("a or b", "a ou b"))
                    row("[ a ]", app.t("optional a", "a opcional"))
                    row("{ a }", app.t("a zero or more times", "a zero ou mais vezes"))
                    row("( a | b )", app.t("groups", "agrupa"))
                    row("\"x\"", app.t("terminal x", "o terminal x"))
                    row("\"0\"..\"9\"", app.t("a character in the range", "um caractere da faixa"))
                    row("(* … *)", app.t("comment", "comentário"))
                }
                LabelText(app.t("Further reading", "Para ler mais")).padding(.top, 4)
                Button(app.t("Grammars", "Gramáticas")) { nav.go(.chapter("gramaticas")) }.buttonStyle(.link)
                Button(app.t("Recursive descent", "Descida recursiva")) { nav.go(.chapter("descida-recursiva")) }.buttonStyle(.link)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }

    private func row(_ notation: String, _ meaning: String) -> some View {
        GridRow {
            Text(notation)
                .font(Theme.scaled(12, scale: scale, design: .monospaced))
                .foregroundStyle(TokenPalette.keyword)
            Text(meaning)
                .font(Theme.scaled(13, scale: scale))
                .foregroundStyle(Theme.prose)
        }
    }
}
