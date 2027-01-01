import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// The calc.gram the bench uses: editable, analyzed at each keystroke and drawn as diagrams.
struct GrammarView: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale
    @AppStorage(SettingsKey.vimMode) private var vimMode = false
    @Environment(\.pane) private var pane
    @State private var confirmingRestore = false

    var body: some View {
        let analysis = app.grammarAnalysis
        // With width for both columns, the grammar and the analysis sit beside the diagrams.
        let columns = pane.size.width >= 1040 * min(scale, 1.5)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow(app.t("Build your parser", "Construa seu parser"), color: Catalog.item(for: .grammar, language: app.language)?.section.color ?? Theme.link)
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(CalcGrammar.fileName)
                            .font(Theme.screenTitle(scale))
                            .accessibilityAddTraits(.isHeader)
                            .foregroundStyle(Theme.text)
                        Text(app.grammarSummary)
                            .font(Theme.scaled(13, scale: scale))
                            .foregroundStyle(Theme.secondary)
                    }
                }
                // `AnyLayout`, so the editor isn't rebuilt when the window crosses the limit.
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
        // A grammar larger than the usual space pushes the border, up to half the window.
        let lines = CGFloat(progress.grammar.split(separator: "\n", omittingEmptySubsequences: false).count)
        let vimBar = vimMode ? CodeEditor.vimBarHeight(fontSize: 13 * scale) : 0
        let height = max(210, min((lines + 2) * 16, pane.size.height / 2 / scale)) * scale + vimBar
        return VStack(alignment: .leading, spacing: 8) {
            CodeEditor(text: $progress.grammar, language: .ebnf, palette: CodePalette.editor, marks: marks(analysis), name: CalcGrammar.fileName)
                // The same number of lines visible at any text size.
                .frame(height: height)
                .background(Theme.panel)
                .clipShape(.rect(cornerRadius: Theme.insetRadius))
                .overlay(RoundedRectangle(cornerRadius: Theme.insetRadius).strokeBorder(Theme.hairline))
            HStack(spacing: 10) {
                Button(app.t("Restore original…", "Restaurar o original…")) { confirmingRestore = true }
                    .disabled(progress.grammar == defaultGrammar)
                    .confirmationDialog(app.t("Restore the original grammar?", "Restaurar a gramática original?"), isPresented: $confirmingRestore) {
                        Button(app.t("Restore", "Restaurar"), role: .destructive) { progress.grammar = defaultGrammar }
                        Button(app.t("Cancel", "Cancelar"), role: .cancel) {}
                    } message: {
                        Text(app.t("What you wrote is replaced by the original \(CalcGrammar.fileName).", "O que você escreveu dá lugar ao \(CalcGrammar.fileName) original."))
                    }
                Button(app.t("Open in bench", "Abrir na bancada")) { nav.go(.bench) }
                Spacer()
                Text(app.t("Saved automatically.", "Salvo automaticamente.")).font(.system(size: 11)).foregroundStyle(Theme.secondary)
            }
            .controlSize(.small)
        }
    }

    private func marks(_ analysis: Result<GrammarAnalysis, any Error>) -> [LineMark] {
        guard case .failure(let error) = analysis, let e = error as? EBNFError else { return [] }
        let line = line(of: e)
        return [LineMark(line: line, message: e.message)]
    }

    private func line(of error: EBNFError) -> Int {
        app.progress.grammar.prefix(error.offset).count(where: \.isNewline) + 1
    }

    private func message(_ error: any Error) -> String {
        guard let e = error as? EBNFError else { return error.localizedDescription }
        let line = line(of: e)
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
            if analysis.rules.isEmpty {
                finding(
                    ok: false,
                    title: app.t("No rules", "Nenhuma regra"),
                    detail: app.t(
                        "The file defines nothing yet. A rule looks like <code>number = \"0\"..\"9\" ;</code>.",
                        "O arquivo ainda não define nada. Uma regra tem a forma <code>number = \"0\"..\"9\" ;</code>."
                    )
                )
            } else {
                findings
            }
        }
    }

    @ViewBuilder private var findings: some View {
        if !analysis.duplicated.isEmpty {
            finding(
                ok: false,
                title: app.t("Defined more than once: ", "Definidas mais de uma vez: ") + names(analysis.duplicated),
                detail: app.t(
                    "Each rule becomes one function, and two with the same name don't fit in a parser. Join the alternatives in a single rule, separated by <code>|</code>.",
                    "Cada regra vira uma função, e duas com o mesmo nome não cabem num parser. Junte as alternativas numa regra só, separadas por <code>|</code>."
                )
            )
        }
        finding(
            ok: analysis.leftRecursive.isEmpty,
            title: analysis.leftRecursive.isEmpty
                ? app.t("No left recursion", "Sem recursão à esquerda")
                : app.t("Left recursion in ", "Recursão à esquerda em ") + names(analysis.leftRecursive),
            detail: analysis.leftRecursive.isEmpty
                ? app.t("No function calls itself before reading a token, so recursive descent on the bench finishes.", "Nenhuma função chama a si mesma antes de ler um token, e por isso a descida recursiva da bancada termina.")
                : app.t(
                    "A function that calls itself before consuming any token never terminates: recursive descent loops forever. Left recursion by itself does not get in the way of Pratt or LR(1). "
                        + (rewritten.isEmpty
                            ? "For descent, use repetition. For example, <code>expr = expr \"+\" term | term</code> becomes <code>expr = term { \"+\" term }</code>."
                            : "For descent, use repetition: \(rewritten)."),
                    "Uma função que chama a si mesma antes de consumir qualquer token nunca termina: a descida recursiva entra em laço. Pratt e LR(1) não tropeçam na recursão à esquerda em si. "
                        + (rewritten.isEmpty
                            ? "Para a descida, use repetição. Por exemplo, <code>expr = expr \"+\" term | term</code> vira <code>expr = term { \"+\" term }</code>."
                            : "Para a descida, use repetição: \(rewritten).")
                )
        )
        if !analysis.ambiguous.isEmpty {
            finding(
                ok: false,
                title: app.t("Ambiguous: ", "Ambíguas: ") + names(analysis.ambiguous),
                detail: app.t(
                    "The rule can both start and end with itself, so an input like <code>8 - 3 - 2</code> has two trees, one grouped to each side. LR(1) reports a shift/reduce conflict, and it takes a precedence declaration to choose. In the grammar, the way out is one rule per level, as in <code>expr</code>, <code>term</code> and <code>factor</code>.",
                    "A regra pode começar e terminar nela mesma, e uma entrada como <code>8 - 3 - 2</code> tem duas árvores, uma agrupada para cada lado. O LR(1) acusa um conflito shift/reduce, e só uma declaração de precedência escolhe. Na gramática, a saída é uma regra por nível, como em <code>expr</code>, <code>term</code> e <code>factor</code>."
                )
            )
        }
        if !analysis.emptyLoops.isEmpty {
            finding(
                ok: false,
                title: app.t("Repeats something that can be empty: ", "Repetem algo que pode ser vazio: ") + names(analysis.emptyLoops),
                detail: app.t(
                    "In <code>{ x }</code>, if <code>x</code> can match nothing, the loop in recursive descent spins without moving forward. Take the empty case out of <code>x</code>: <code>{ [ \"a\" ] }</code> says the same as <code>{ \"a\" }</code>.",
                    "Em <code>{ x }</code>, se <code>x</code> pode não ler nada, o laço da descida recursiva gira sem avançar. Tire o caso vazio de <code>x</code>: <code>{ [ \"a\" ] }</code> diz o mesmo que <code>{ \"a\" }</code>."
                )
            )
        }
        if !analysis.endless.isEmpty {
            finding(
                ok: false,
                title: app.t("Never finish: ", "Nunca terminam: ") + names(analysis.endless),
                detail: app.t(
                    "Every alternative goes through a rule that never finishes, so no text satisfies them. In <code>a = \"(\" a \")\"</code>, each parenthesis calls for one more. Add an alternative that does not go back to the rule: <code>a = \"(\" a \")\" | \"x\"</code>.",
                    "Toda alternativa passa por uma regra que não termina, e nenhum texto as satisfaz. Em <code>a = \"(\" a \")\"</code>, cada parêntese pede mais um. Acrescente uma alternativa que não volte à regra: <code>a = \"(\" a \")\" | \"x\"</code>."
                )
            )
        }
        if !analysis.badRanges.isEmpty {
            finding(
                ok: false,
                title: app.t("Impossible range in ", "Faixa impossível em ") + names(analysis.badRanges),
                detail: app.t(
                    "A range goes from one character to another that comes after it, or to the same one: <code>\"0\"..\"9\"</code>. Backwards, as in <code>\"9\"..\"0\"</code>, it matches nothing, and a limit cannot have two characters.",
                    "A faixa vai de um caractere a outro que vem depois dele, ou ao mesmo: <code>\"0\"..\"9\"</code>. Ao contrário, como em <code>\"9\"..\"0\"</code>, ela não lê nada, e um limite não pode ter dois caracteres."
                )
            )
        }
        if !analysis.coveredAlternatives.isEmpty {
            finding(
                ok: false,
                title: app.t("Alternative never needed in ", "Alternativa que nunca faz falta em ") + names(analysis.coveredAlternatives),
                detail: app.t(
                    "Another alternative of the same choice already matches everything it does, as in <code>\"0\"..\"9\" | \"5\"</code>. Remove it.",
                    "Outra alternativa da mesma escolha já lê tudo o que ela lê, como em <code>\"0\"..\"9\" | \"5\"</code>. Tire-a."
                )
            )
        }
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
        Text(app.t(
            "The analysis looks for left recursion, rules that never finish, names without a rule, repeated or unreachable rules, impossible ranges, alternatives covered by others, and repetition of something empty. It finds the most common ambiguity, not every one, and it can't tell whether the grammar describes the language you have in mind.",
            "A análise procura recursão à esquerda, regras que nunca terminam, nomes sem regra, regras repetidas ou inalcançáveis, faixas impossíveis, alternativas cobertas por outras e repetição de algo vazio. Ela acha a ambiguidade mais comum, não todas, e não sabe se a gramática descreve a linguagem que você tem em mente."
        ))
        .font(Theme.scaled(12, scale: scale))
        .foregroundStyle(Theme.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The learner's rules with the recursion already removed.
    private var rewritten: String {
        analysis.withRepetition.map { rule in
            let text = "\(rule.name) = \(rule.expr.ebnf)"
            return "<code>" + text.replacing("&", with: "&amp;").replacing("<", with: "&lt;").replacing(">", with: "&gt;") + "</code>"
        }.joined(separator: ", ")
    }

    private func names(_ list: [String]) -> String { list.joined(separator: ", ") }

    private func finding(ok: Bool, title: String, detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill").accessibilityRemoveTraits(.isSelected)
                .foregroundStyle(ok ? Theme.pass : Theme.warn)
                .font(Theme.scaled(14, scale: scale, maxFactor: 1.4))
                .accessibilityLabel(ok ? app.t("No problem", "Sem problemas") : app.t("Warning", "Aviso"))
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
                        .accessibilityAddTraits(.isHeader)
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
        .scrollEdgeEffectStyle(.hard, for: .top)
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
