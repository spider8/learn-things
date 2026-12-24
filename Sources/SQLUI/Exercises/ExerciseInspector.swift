import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// O painel da direita de um exercício: enunciado, colunas pedidas, dicas, o ambiente dos testes, as
/// seções do guia que explicam o assunto e os atalhos.
struct ExerciseInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let session: ExerciseSession

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView { content }
                    .scrollEdgeEffectStyle(.hard, for: .top)
                    .onChange(of: session.progress.hintsShown) { _, shown in
                        guard shown > 0 else { return }
                        withAnimation(reduceMotion ? nil : .smooth) { proxy.scrollTo("hint-\(shown - 1)", anchor: .bottom) }
                    }
            }
            if !session.exercise.hints.isEmpty {
                Divider().overlay(Theme.hairline)
                HintsBar(session: session)
            }
        }
    }

    private var content: some View {
        let lang = app.language
        let ex = session.exercise
        return VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    LabelText(lang.t("Prompt", "Enunciado"), color: Catalog.exercises)
                    Text(ex.title)
                        .font(Theme.panelTitle(scale))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                GuideText(html: ex.summary, size: 13.5, design: .default)
                ResultColumns(exercise: ex)
                OpenedHints(session: session)
            }

            section(lang.t("How tests run", "Como os testes rodam")) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(environment, id: \.text) { item in
                        fact(item.symbol, item.text)
                    }
                }
            }

            if !ex.manual.isEmpty {
                section(lang.t("In the guide", "No guia")) {
                    VStack(alignment: .leading, spacing: 18) {
                        ForEach(ex.manual, id: \.self) { id in
                            if let found = app.guide.section(id: id) {
                                ManualSection(chapter: found.chapter, section: found.section) {
                                    nav.go(.chapter(found.chapter.id), anchor: found.section.id)
                                }
                            }
                        }
                    }
                }
            }

            section(lang.t("Shortcuts", "Atalhos")) {
                VStack(alignment: .leading, spacing: 6) {
                    shortcut("⌘↩", lang.t("Test", "Testar"))
                    shortcut("⌘/", lang.t("Comment or uncomment line", "Comentar ou descomentar a linha"))
                    shortcut("⌘F", lang.t("Find in editor", "Buscar no editor"))
                    shortcut("⌘Z", lang.t("Undo in editor", "Desfazer no editor"))
                    shortcut("⌥⌘0", lang.t("Show or hide this inspector", "Mostrar ou esconder este painel"))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
    }

    private struct Fact {
        let symbol: String
        let text: String
    }

    private var environment: [Fact] {
        let lang = app.language
        let ex = session.exercise
        var out: [Fact] = []
        out.append(Fact(symbol: "arrow.uturn.backward", text: lang.t(
            "Each test runs inside a rolled-back transaction; BEGIN and COMMIT in your code are ignored.",
            "Cada teste roda numa transação desfeita no final; BEGIN e COMMIT do seu código são ignorados."
        )))
        if !ex.prep.isEmpty {
            out.append(Fact(symbol: "arrow.clockwise", text: lang.t(
                "This exercise's tables are recreated from scratch before every test.",
                "As tabelas deste exercício são recriadas do zero antes de cada teste."
            )))
        }
        for id in ex.needs {
            let title = app.guide.chapter(id: id).map { lang.t("chapter \($0.num), \($0.title)", "capítulo \($0.num), \($0.title)") } ?? id
            out.append(Fact(symbol: "tablecells", text: lang.t("Uses tables from \(title) (schema \(id)).", "Usa as tabelas do \(title) (schema \(id)).")))
        }
        if ex.searchPath != "public" {
            out.append(Fact(symbol: "signpost.right", text: "search_path: \(ex.searchPath)"))
        }
        out.append(Fact(symbol: "clock", text: lang.t(
            "Each test has up to \(seconds(ex.limitMs)); exceeding it counts as a failure.",
            "Cada teste tem até \(seconds(ex.limitMs)); passou disso, conta como falha."
        )))
        out.append(Fact(symbol: "checklist", text: lang.t("Tests ", "Os testes ") + kinds + "."))
        return out
    }

    private var kinds: String {
        let lang = app.language
        let checks = Set(session.exercise.tests.map(\.check))
        var what: [String] = []
        if checks.contains(.rows) { what.append(lang.t("compare the output of your last statement against the reference solution", "comparam o resultado do seu último comando com o da solução")) }
        if checks.contains(.state) { what.append(lang.t("run a verification query after your code", "rodam uma consulta de verificação depois do seu código")) }
        if checks.contains(.probe) { what.append(lang.t("run probes the database must accept or reject", "tentam comandos que o banco deve aceitar ou recusar")) }
        if checks.contains(.plan) { what.append(lang.t("inspect the execution plan with EXPLAIN", "conferem o plano de execução com EXPLAIN")) }
        if checks.contains(.stmts) { what.append(lang.t("count statements", "contam os comandos")) }
        guard what.count > 1 else { return what.first ?? "" }
        return what.dropLast().joined(separator: ", ") + lang.t(" and ", " e ") + what.last!
    }

    private func seconds(_ ms: Int) -> String {
        (Double(ms) / 1000).formatted(.number.precision(.fractionLength(0...1)).locale(app.language.locale)) + " s"
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LabelText(title)
            content()
        }
    }

    private func fact(_ symbol: String, _ text: String, color: Color = Theme.secondary) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol).font(Theme.scaled(11, scale: scale)).foregroundStyle(color).frame(width: 16 * min(scale, 1.4))
            Text(text).font(Theme.scaled(13, scale: scale)).monospacedDigit().foregroundStyle(Theme.prose).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func shortcut(_ keys: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            Text(keys)
                .font(Theme.scaled(12, scale: scale, weight: .medium, design: .monospaced))
                .foregroundStyle(Theme.text)
                .frame(width: 44 * min(scale, 1.4), alignment: .leading)
            Text(text).font(Theme.scaled(13, scale: scale)).foregroundStyle(Theme.secondary)
        }
    }
}

/// As colunas que o resultado precisa ter e se a ordem das linhas conta.
struct ResultColumns: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let exercise: Exercise

    var body: some View {
        if let columns = exercise.cols, !columns.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                LabelText(lang.t("Result columns", "Colunas do resultado"))
                FlowLayout(spacing: 6) {
                    ForEach(columns, id: \.self) { column in
                        Text(column)
                            .font(Theme.scaled(12, scale: scale, design: .monospaced))
                            .foregroundStyle(TokenPalette.identifier)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Theme.inlineCode, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    if exercise.ordered {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(Theme.scaled(10, scale: scale, weight: .semibold))
                            .foregroundStyle(Theme.warn)
                            .accessibilityHidden(true)
                    }
                    Text(exercise.ordered
                         ? lang.t("Columns in this order; row order also matters (ORDER BY)", "Colunas nesta ordem; a ordem das linhas também conta (ORDER BY)")
                         : lang.t("Columns in this order; row order does not matter", "Colunas nesta ordem; a ordem das linhas não importa"))
                        .font(Theme.scaled(12, scale: scale, weight: exercise.ordered ? .medium : .regular))
                        .foregroundStyle(exercise.ordered ? Theme.prose : Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

private struct OpenedHints: View {
    @Environment(\.appLanguage) private var lang
    let session: ExerciseSession

    var body: some View {
        let hints = session.exercise.hints
        let shown = min(session.progress.hintsShown, hints.count)
        if shown > 0 {
            VStack(alignment: .leading, spacing: 8) {
                LabelText(lang.t("Hints", "Dicas"))
                ForEach(0..<shown, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 4) {
                        LabelText(lang.t("Hint \(i + 1)", "Dica \(i + 1)"), color: Theme.warn)
                        GuideText(html: hints[i], size: 13, design: .default)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.warn.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
                    .id("hint-\(i)")
                    .transition(.opacity)
                }
            }
        }
    }
}

/// Presa no pé do painel, para o botão de dica ficar à mão sem rolar.
private struct HintsBar: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let session: ExerciseSession

    var body: some View {
        let count = session.exercise.hints.count
        let shown = min(session.progress.hintsShown, count)
        HStack(spacing: 10) {
            if shown < count {
                Button { withAnimation(reduceMotion ? nil : .smooth) { session.showNextHint() } } label: {
                    Label(shown == 0 ? lang.t("Show a Hint", "Mostrar uma dica") : lang.t("Another Hint", "Mais uma dica"), systemImage: "lightbulb")
                }
            } else {
                Button { session.requestSolution() } label: { Label(lang.t("Show Solution", "Mostrar a solução"), systemImage: "eye") }
            }
            Text(lang.t("\(shown) of \(count)", "\(shown) de \(count)"))
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                .monospacedDigit()
                .foregroundStyle(Theme.secondary)
            Spacer()
            if shown > 0 {
                Button(lang.t("Hide", "Esconder")) { withAnimation(reduceMotion ? nil : .smooth) { session.hideHints() } }
                    .buttonStyle(.link)
            }
        }
        .controlSize(.small)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

/// Uma seção do guia, em versão de leitura: texto, código e exemplos, sem a parte interativa.
private struct ManualSection: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let chapter: Chapter
    let section: SQLCore.Section
    let onOpen: () -> Void
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("§\(chapter.num).\(number)")
                .font(Theme.scaled(11, scale: scale, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.secondary)
            Text(section.title)
                .font(Theme.scaled(14, scale: scale, weight: .semibold))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            if open {
                ManualBlocks(blocks: section.blocks)
                    .padding(.top, 4)
            }
            HStack(spacing: 8) {
                Button(open ? lang.t("Collapse", "Recolher") : lang.t("Read here", "Ler aqui")) {
                    if reduceMotion { open.toggle() } else { withAnimation(.smooth) { open.toggle() } }
                }
                Button { onOpen() } label: { Label(lang.t("Open in guide", "Abrir no guia"), systemImage: "book") }
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    private var number: String {
        section.id.split(separator: "-").last.map(String.init) ?? ""
    }
}

private struct ManualBlocks: View {
    @Environment(\.textScale) private var scale
    let blocks: [GuideBlock]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .prose(let html):
                    GuideText(html: html, size: 14)
                case .heading(_, let text, _):
                    Text(text).font(.system(size: 13 * scale, weight: .semibold)).foregroundStyle(Theme.text).padding(.top, 4)
                case .quote(let html):
                    GuideText(html: html, size: 14, color: Theme.secondary)
                        .padding(.leading, 10)
                        .overlay(alignment: .leading) { Rectangle().fill(Theme.hairline).frame(width: 2) }
                case .definitions(let items):
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(items, id: \.term) { item in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(GuideText.line(item.term, size: 13 * scale, design: .default, bold: true)).foregroundStyle(Theme.text)
                                GuideText(html: item.html, size: 13)
                            }
                        }
                    }
                case .code(let lang, _, let text):
                    CodeBlock(code: text, language: lang, size: 12)
                case .example(let ex):
                    VStack(alignment: .leading, spacing: 5) {
                        LabelText(ex.title)
                        CodeBlock(code: ex.sql, size: 12)
                    }
                case .callout(_, let label, let title, let inner):
                    VStack(alignment: .leading, spacing: 6) {
                        LabelText(label, color: Theme.warn)
                        if !title.isEmpty {
                            Text(title).font(.system(size: 13 * scale, weight: .semibold)).foregroundStyle(Theme.text)
                        }
                        ManualBlocks(blocks: inner)
                    }
                    .padding(10)
                    .background(Theme.warn.opacity(0.06), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
                default:
                    EmptyView()
                }
            }
        }
    }
}
