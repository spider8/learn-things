import AppKit
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// Um exercício do playground: enunciado e dicas no topo, o editor e, embaixo, os testes e o
/// Experimentar.
struct ExerciseView: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Bindable var session: ExerciseSession
    @State private var tab: BottomTab = .tests
    @State private var revealLine: LineReveal?
    @State private var confirmSolution = false
    @State private var confirmReset = false
    @State private var showSolution = false

    enum BottomTab: Hashable { case tests, tryIt }

    var body: some View {
        let lang = app.language
        VStack(spacing: 0) {
            ExerciseHeader(session: session) { nav.go(.exercise($0.id)) }
            Divider().overlay(Theme.hairline)
            // O enunciado fica com a altura do texto (rola a partir de 240 pt); quem divide o resto
            // é o editor com os testes.
            BriefPane(session: session, onSolution: requestSolution)
                .frame(maxHeight: 240)
                .fixedSize(horizontal: false, vertical: true)
            Divider().overlay(Theme.hairline)
            VSplitView {
                CodeEditor(text: $session.code, language: .sql, palette: CodePalette.editor, marks: session.marks,
                           revealLine: revealLine) { session.runTests() }
                    .frame(minHeight: 140, idealHeight: 300)
                bottomPanel
                    .frame(minHeight: 200, idealHeight: 340)
            }
        }
        .toolbar { actions }
        // Os botões da barra também no menu Exercício. Fora de um exercício os itens ficam
        // desligados, e item desligado deixa o ⌘↩ passar para o editor do capítulo.
        .focusedSceneValue(\.exerciseMenu, MenuContent(title: lang.t("Exercise", "Exercício"), items: [
            .init(lang.t("Run Tests", "Rodar os testes"), shortcut: .run) { session.runTests() },
            .init(lang.t("Show Solution…", "Ver a solução…"), startsGroup: true) { requestSolution() },
            .init(lang.t("Reset to Starter Code…", "Restaurar o código inicial…"), enabled: session.code != session.exercise.starter) { confirmReset = true },
        ]))
        .overlay(alignment: .top) {
            if session.justSolved {
                SolvedToast().padding(.top, 12).transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.smooth(duration: 0.25), value: session.justSolved)
        .task(id: session.justSolved) {
            guard session.justSolved else { return }
            try? await Task.sleep(for: .seconds(3))
            session.dismissSolvedBanner()
        }
        .confirmationDialog(lang.t("View solution before solving?", "Ver a solução antes de resolver?"), isPresented: $confirmSolution) {
            Button(lang.t("Show solution", "Ver a solução")) { openSolution() }
            Button(lang.t("Keep trying", "Continuar tentando"), role: .cancel) {}
        } message: {
            Text(lang.t("It will still be here later. A single hint is usually enough to get unstuck.", "Ela continua aqui depois. Uma dica costuma bastar para destravar."))
        }
        .confirmationDialog(lang.t("Reset to starter code?", "Restaurar o código inicial?"), isPresented: $confirmReset) {
            Button(lang.t("Reset", "Restaurar"), role: .destructive) { session.resetToStarter() }
            Button(lang.t("Cancel", "Cancelar"), role: .cancel) {}
        } message: {
            Text(lang.t("Your current code will be replaced with the exercise's starter code.", "O seu código atual dá lugar ao código inicial do exercício."))
        }
        .sheet(isPresented: $showSolution) {
            SolutionSheet(session: session)
        }
    }

    @ToolbarContentBuilder
    private var actions: some ToolbarContent {
        let lang = app.language
        ToolbarSpacer(.flexible, placement: .primaryAction)
        ToolbarItemGroup(placement: .primaryAction) {
            Button { confirmReset = true } label: { Label(lang.t("Reset", "Restaurar"), systemImage: "arrow.counterclockwise") }
                .help(lang.t("Reset to starter code", "Restaurar o código inicial"))
                .disabled(session.code == session.exercise.starter)
            Button { requestSolution() } label: { Label(lang.t("Solution", "Solução"), systemImage: "eye") }
                .help(lang.t("View reference solution", "Ver a solução de referência"))
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Button { session.runTests() } label: {
                HStack(spacing: 6) {
                    Label(lang.t("Test", "Testar"), systemImage: "play.fill").labelStyle(.titleAndIcon)
                    KeyHint(keys: "⌘↩")
                }
            }
            .buttonStyle(.glassProminent)
            .tint(Theme.accent)
            .disabled(!app.db.isReady)
            .help(app.db.isReady ? lang.t("Run all tests (⌘↩)", "Rodar todos os testes (⌘↩)") : lang.t("PostgreSQL is still starting up", "O PostgreSQL ainda está iniciando"))
        }
    }

    private func requestSolution() {
        if session.progress.solved || session.progress.sawSolution { openSolution() } else { confirmSolution = true }
    }

    private func openSolution() {
        session.noteSolutionSeen()
        showSolution = true
    }

    private var bottomPanel: some View {
        let lang = app.language
        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                Picker(lang.t("Panel", "Painel"), selection: $tab) {
                    let testsLabel = lang.t("Tests", "Testes")
                    Text(testsBadge.isEmpty ? testsLabel : "\(testsLabel)  \(testsBadge)").monospacedDigit().tag(BottomTab.tests)
                    Text(lang.t("Try it", "Experimentar")).tag(BottomTab.tryIt)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                Spacer()
                if session.running {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.small)
                        Text(lang.t("Testing…", "Testando…")).font(.system(size: 12)).foregroundStyle(Theme.secondary)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            Divider().overlay(Theme.hairline)
            switch tab {
            case .tests:
                TestResultsView(session: session) { line in
                    revealLine = LineReveal(line: line)
                } onTry: { i in
                    tab = .tryIt
                    session.openInTry(test: i)
                }
                .safeAreaInset(edge: .bottom) {
                    if session.allPassed {
                        SolvedBar(session: session, onSolution: requestSolution) { nav.go(.exercise($0.id)) }
                            .padding(12)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(.smooth(duration: 0.25), value: session.allPassed)
            case .tryIt:
                TryItView(session: session)
            }
        }
    }

    private var testsBadge: String {
        if session.forbidMessage != nil { return "!" }
        guard session.finishedOnce || session.running else { return "" }
        return "\(session.passedCount)/\(session.total)"
    }
}

private struct ExerciseHeader: View {
    @Environment(CourseModel.self) private var app
    let session: ExerciseSession
    let onGo: (Exercise) -> Void

    var body: some View {
        let ex = session.exercise
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                LabelText(eyebrow, color: Catalog.exercises)
                // O conceito some quando não cabe inteiro ao lado do título (ele está no painel):
                // truncado, sobrava uma letra solta.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(ex.title).font(Theme.screenTitle)
                        Text(ex.concept).font(.system(size: 13)).foregroundStyle(Theme.secondary)
                    }
                    .lineLimit(1)
                    Text(ex.title).font(Theme.screenTitle).lineLimit(1)
                }
            }
            Spacer(minLength: 12)
            status
            ActionBar(spacing: 4) {
                let lang = app.language
                Button { session.previousExercise.map(onGo) } label: { Image(systemName: "chevron.left") }
                    .disabled(session.previousExercise == nil)
                    .help(session.previousExercise.map { lang.t("Previous: \($0.title)", "Anterior: \($0.title)") } ?? lang.t("This is the first exercise", "Este é o primeiro exercício"))
                Button { session.nextExercise.map(onGo) } label: { Image(systemName: "chevron.right") }
                    .disabled(session.nextExercise == nil)
                    .help(session.nextExercise.map { lang.t("Next: \($0.title)", "Próximo: \($0.title)") } ?? lang.t("This is the last exercise", "Este é o último exercício"))
            }
            .buttonStyle(.glass)
            .controlSize(.small)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private var eyebrow: String {
        let lang = app.language
        let ex = session.exercise
        let all = app.book.exercises
        let n = (all.firstIndex { $0.id == ex.id } ?? 0) + 1
        // O nome do módulo já está na barra e no painel.
        return lang.t("Module \(ex.module + 1) · exercise \(n) of \(all.count)", "Módulo \(ex.module + 1) · exercício \(n) de \(all.count)")
    }

    @ViewBuilder private var status: some View {
        let lang = app.language
        let saved = session.progress
        if session.running {
            Pill(text: lang.t("Testing", "Testando"), color: Theme.secondary, symbol: "circle.dotted")
        } else if session.forbidMessage != nil {
            Pill(text: lang.t("Prompt rule", "Regra do enunciado"), color: Theme.fail, symbol: "hand.raised.fill")
        } else if session.allPassed || (!session.finishedOnce && saved.solved) {
            Pill(text: lang.t("Solved", "Resolvido"), color: Theme.pass, symbol: "checkmark")
        } else if session.finishedOnce {
            Pill(text: lang.t("\(session.passedCount) of \(session.total) tests", "\(session.passedCount) de \(session.total) testes"), color: Theme.warn)
        } else if saved.total > 0 {
            Pill(text: lang.t("\(saved.passed) of \(saved.total) tests", "\(saved.passed) de \(saved.total) testes"), color: Theme.warn)
        } else {
            Pill(text: lang.t("\(session.total) tests", "\(session.total) testes"), color: Theme.secondary)
        }
    }
}

/// O enunciado, as colunas esperadas e as dicas, abertas uma de cada vez.
private struct BriefPane: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let session: ExerciseSession
    let onSolution: () -> Void

    var body: some View {
        let ex = session.exercise
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    GuideText(html: ex.summary, size: 15)
                    if let cols = ex.cols, !cols.isEmpty {
                        columns(cols, ordered: ex.ordered)
                    }
                    hints
                }
                .frame(maxWidth: 760 * scale, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .onChange(of: session.progress.hintsShown) { _, shown in
                guard shown > 0 else { return }
                withAnimation(.smooth) { proxy.scrollTo("hint-\(shown - 1)", anchor: .bottom) }
            }
        }
    }

    private func columns(_ cols: [String], ordered: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(lang.t("Result columns", "Colunas do resultado"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(cols, id: \.self) { c in
                        Text(c)
                            .font(.system(size: 12 * scale, design: .monospaced))
                            .foregroundStyle(TokenPalette.identifier)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Theme.inlineCode, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                    }
                    Text(ordered
                         ? lang.t("in this order; row order also matters", "nesta ordem; a ordem das linhas também conta")
                         : lang.t("in this order; row order does not matter", "nesta ordem; a ordem das linhas não importa"))
                        .font(.system(size: 12 * scale))
                        .foregroundStyle(Theme.secondary)
                        .padding(.leading, 4)
                }
            }
        }
    }

    private var hints: some View {
        let hints = session.exercise.hints
        let shown = min(session.progress.hintsShown, hints.count)
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(0..<shown, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(lang.t("HINT \(i + 1)", "DICA \(i + 1)")).font(Theme.label()).tracking(1).foregroundStyle(Theme.warn)
                    GuideText(html: hints[i], size: 14)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.warn.opacity(0.07), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
                .id("hint-\(i)")
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
            HStack(spacing: 10) {
                if shown < hints.count {
                    Button { withAnimation(.smooth) { session.showNextHint() } } label: {
                        Label(shown == 0 ? lang.t("Show a hint", "Mostrar uma dica") : lang.t("Another hint", "Mais uma dica"), systemImage: "lightbulb")
                    }
                    .buttonStyle(.glass)
                    Text(lang.t("\(shown + 1) of \(hints.count)", "\(shown + 1) de \(hints.count)")).font(.system(size: 11)).foregroundStyle(Theme.secondary)
                } else {
                    if !hints.isEmpty {
                        Text(lang.t("Those are all the hints.", "Essas são todas as dicas.")).font(.system(size: 12)).foregroundStyle(Theme.secondary)
                    }
                    Button { onSolution() } label: { Label(lang.t("Show solution", "Ver a solução"), systemImage: "eye") }
                        .buttonStyle(.glass)
                }
                Spacer()
                if shown > 0 {
                    Button(lang.t("Hide hints", "Esconder as dicas")) { withAnimation(.smooth) { session.hideHints() } }
                        .buttonStyle(.link)
                        .font(.system(size: 12))
                }
            }
            .controlSize(.small)
        }
    }
}

/// Faixa que aparece sobre os testes quando todos passam.
private struct SolvedBar: View {
    @Environment(\.appLanguage) private var lang
    let session: ExerciseSession
    let onSolution: () -> Void
    let onGo: (Exercise) -> Void

    var body: some View {
        ActionBar(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.pass)
                VStack(alignment: .leading, spacing: 1) {
                    Text(lang.t("All \(session.total) tests passed.", "Todos os \(session.total) testes passaram.")).font(.system(size: 13, weight: .semibold))
                    Text(session.nextExercise.map { lang.t("Up next: \($0.title).", "Próxima parada: \($0.title).") } ?? lang.t("That was the last exercise on the track.", "Era o último exercício da trilha."))
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .glassEffect(.regular.tint(Theme.pass.opacity(0.18)), in: .capsule)
            Spacer(minLength: 0)
            Button { onSolution() } label: { Label(lang.t("Compare with solution", "Comparar com a solução"), systemImage: "eye") }
                .buttonStyle(.glass)
            if let next = session.nextExercise {
                Button { onGo(next) } label: { Label(lang.t("Next exercise", "Próximo exercício"), systemImage: "arrow.right") }
                    .buttonStyle(.glassProminent)
                    .tint(Theme.accent)
            }
        }
        .controlSize(.regular)
    }
}

private struct SolvedToast: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.pass)
            Text(lang.t("Exercise solved.", "Exercício resolvido.")).fontWeight(.semibold)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassEffect(.regular.tint(Theme.pass.opacity(0.2)), in: .capsule)
    }
}

private struct SolutionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appLanguage) private var lang
    let session: ExerciseSession

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                LabelText(lang.t("Reference solution", "Solução de referência"))
                Text(session.exercise.title).font(.system(size: 18, weight: .semibold))
            }
            ScrollView { CodeBlock(code: session.exercise.solution, size: 13) }
                .frame(minHeight: 280)
            HStack {
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(session.exercise.solution, forType: .string)
                } label: { Label(lang.t("Copy", "Copiar"), systemImage: "doc.on.doc") }
                Spacer()
                ActionBar {
                    Button(lang.t("Close", "Fechar")) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                    Button(lang.t("Load into editor", "Carregar no editor")) {
                        session.loadSolution()
                        dismiss()
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Theme.accent)
                    .keyboardShortcut(.defaultAction)
                    .help(lang.t("Replaces your code with the solution", "Troca o seu código pela solução"))
                }
            }
            .buttonStyle(.glass)
        }
        .padding(20)
        .frame(width: 640, height: 500)
    }
}
