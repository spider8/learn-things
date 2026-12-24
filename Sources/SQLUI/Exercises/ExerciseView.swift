import AppKit
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// Um exercício do playground: o editor e, embaixo ou ao lado, os testes e o Experimentar. O
/// enunciado e as dicas ficam no painel da direita.
struct ExerciseView: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    @AppStorage(SettingsKey.showInspector) private var showInspector = true
    @Bindable var session: ExerciseSession
    @State private var tab: ResultsTab = .tests
    @State private var revealLine: LineReveal?
    @State private var headerHeight: CGFloat = 0
    @State private var expandedTests: Set<Int> = []

    enum ResultsTab: Hashable { case tests, tryIt }

    var body: some View {
        let lang = app.language
        VStack(spacing: 0) {
            ExerciseHeader(session: session)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
            Divider().overlay(Theme.hairline)
            if let run = session.reviewing {
                ReviewBanner(run: run) { session.endReview() }
                Divider().overlay(Theme.hairline)
            }
            if session.justSolved {
                SolvedToast()
                    .transition(.opacity)
                Divider().overlay(Theme.hairline)
            }
            if !showInspector {
                PromptBanner(reserved: headerHeight + 300) { showInspector = true } prompt: {
                    VStack(alignment: .leading, spacing: 10) {
                        GuideText(html: session.exercise.summary, size: 13, design: .default)
                        ResultColumns(exercise: session.exercise)
                    }
                }
                Divider().overlay(Theme.hairline)
            }
            // Na janela larga, o editor ao lado dos testes: um embaixo do outro, os dois rolariam
            // com metade da largura vazia.
            if pane.size.width >= 1240 {
                HSplitView {
                    // O HSplitView ignora a largura ideal: quem divide é o mínimo do editor, e os
                    // resultados, com a prioridade, ficam com o resto.
                    editor
                        .frame(minWidth: min(pane.size.width * 0.42, 720 * scale), maxWidth: .infinity, maxHeight: .infinity)
                    results
                        .frame(minWidth: 560, maxWidth: .infinity, maxHeight: .infinity)
                        .layoutPriority(1)
                }
            } else {
                VSplitView {
                    editor.frame(minHeight: 150, idealHeight: 420)
                    results.frame(minHeight: 150, idealHeight: 300)
                }
            }
        }
        .toolbar { actions }
        .explainScope(session.explainScope)
        // Os botões da barra também no menu Exercício. Fora de um exercício os itens ficam
        // desligados, e item desligado deixa o ⌘↩ passar para o editor do capítulo.
        .focusedSceneValue(\.exerciseMenu, MenuContent(title: lang.t("Exercise", "Exercício"), items: [
            .init(lang.t("Run Tests", "Testar"), shortcut: .run) { session.runTests() },
            .init(lang.t("Show a Hint", "Mostrar uma dica"), enabled: session.progress.hintsShown < session.exercise.hints.count, startsGroup: true) { session.showNextHint() },
            .init(lang.t("Show Solution", "Mostrar a solução")) { session.requestSolution() },
            .init(lang.t("Restore Starter Code…", "Restaurar o código inicial…"), enabled: session.canReset, startsGroup: true) { session.requestReset() },
            .init(lang.t("Previous Exercise", "Exercício anterior"), shortcut: .previous, enabled: session.previousExercise != nil, startsGroup: true) {
                if let prev = session.previousExercise { nav.go(.exercise(prev.id)) }
            },
            .init(lang.t("Next Exercise", "Próximo exercício"), shortcut: .next, enabled: session.nextExercise != nil) {
                if let next = session.nextExercise { nav.go(.exercise(next.id)) }
            },
        ]))
        .motionSafeAnimation(.smooth(duration: 0.25), value: session.justSolved)
        .task(id: session.justSolved) {
            guard session.justSolved else { return }
            try? await Task.sleep(for: .seconds(3))
            session.dismissSolvedBanner()
        }
        .confirmationDialog(lang.t("View solution before solving?", "Ver a solução antes de resolver?"), isPresented: $session.confirmingSolution) {
            Button(lang.t("Show solution", "Ver a solução")) { session.openSolution() }
            Button(lang.t("Keep trying", "Continuar tentando"), role: .cancel) {}
        } message: {
            Text(session.reviewing != nil ? lang.solutionInReview
                 : lang.t("It will still be here later. A single hint is usually enough to get unstuck.", "Ela continua aqui depois. Uma dica costuma bastar para destravar."))
        }
        .confirmationDialog(lang.t("Reset to starter code?", "Restaurar o código inicial?"), isPresented: $session.confirmingReset) {
            Button(lang.t("Reset", "Restaurar"), role: .destructive) { session.resetToStarter() }
            Button(lang.t("Cancel", "Cancelar"), role: .cancel) {}
        } message: {
            Text(lang.t("Your current code will be replaced with the exercise's starter code.", "O seu código atual dá lugar ao código inicial do exercício."))
        }
        .sheet(isPresented: $session.showingSolution) {
            SolutionSheet(session: session, pane: pane)
        }
    }

    @ToolbarContentBuilder
    private var actions: some ToolbarContent {
        ToolbarSpacer(.flexible, placement: .primaryAction)
        // Onde não cabe tudo, quem vai para o menu de sobra (») é o Restaurar e a Solução, e nunca o Testar.
        if #available(macOS 26.1, *) {
            codeActions.visibilityPriority(.low)
            ToolbarSpacer(.fixed, placement: .primaryAction)
            testAction.visibilityPriority(.high)
        } else {
            codeActions
            ToolbarSpacer(.fixed, placement: .primaryAction)
            testAction
        }
    }

    private var codeActions: some ToolbarContent {
        let lang = app.language
        return ToolbarItemGroup(placement: .primaryAction) {
            Button { session.requestReset() } label: {
                Label(lang.t("Restore Starter Code", "Restaurar o código inicial"), systemImage: "arrow.counterclockwise")
            }
            .disabled(!session.canReset)
            .accessibilityLabel(lang.t("Restore Starter Code", "Restaurar o código inicial"))
            .help(lang.t("Restore the starter code", "Restaurar o código inicial"))
            Button { session.requestSolution() } label: {
                Label(lang.t("Show Solution", "Mostrar a solução"), systemImage: "eye")
            }
            .accessibilityLabel(lang.t("Show Solution", "Mostrar a solução"))
            .help(lang.t("Show the reference solution", "Mostrar a solução de referência"))
        }
    }

    private var testAction: some ToolbarContent {
        let lang = app.language
        return ToolbarItem(placement: .primaryAction) {
            Button { session.runTests() } label: {
                HStack(spacing: 6) {
                    Label(lang.t("Run Tests", "Testar"), systemImage: "play.fill").labelStyle(.titleAndIcon)
                    KeyHint(keys: "⌘↩")
                }
            }
            .buttonStyle(.glassProminent)
            .tint(Theme.accent)
            .keyboardShortcut(.return, modifiers: .command)
            .disabled(!app.db.isReady)
            .help(app.db.isReady ? lang.t("Run all tests (⌘↩)", "Rodar todos os testes (⌘↩)") : app.db.notReadyText)
        }
    }

    private var editor: some View {
        CodeEditor(text: $session.code, language: .sql, palette: CodePalette.editor, marks: session.marks,
                   revealLine: revealLine, name: session.exercise.title) { session.runTests() }
    }

    private var results: some View {
        let lang = app.language
        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                Picker(lang.t("Panel", "Painel"), selection: $tab) {
                    let testsLabel = lang.t("Tests", "Testes")
                    Text(testsBadge.isEmpty ? testsLabel : "\(testsLabel)  \(testsBadge)").monospacedDigit().tag(ResultsTab.tests)
                    Text(lang.t("Try it", "Experimentar")).tag(ResultsTab.tryIt)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                Spacer()
                if session.running {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.small)
                        Text(lang.t("Testing…", "Testando…")).font(Theme.scaled(12, scale: scale)).foregroundStyle(Theme.secondary)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            Divider().overlay(Theme.hairline)
            switch tab {
            case .tests:
                TestResultsView(session: session, expanded: $expandedTests) { line in
                    revealLine = LineReveal(line: line)
                } onTry: { i in
                    tab = .tryIt
                    session.openInTry(test: i)
                }
                .safeAreaInset(edge: .bottom) {
                    if session.allPassed {
                        SolvedBar(session: session, onSolution: session.requestSolution) { nav.go(.exercise($0.id)) }
                            .padding(12)
                            .transition(.opacity)
                    }
                }
                .motionSafeAnimation(.smooth(duration: 0.25), value: session.allPassed)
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
    @Environment(\.textScale) private var scale
    let session: ExerciseSession

    var body: some View {
        let ex = session.exercise
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                LabelText(eyebrow, color: Catalog.exercises)
                // O conceito aparece ao lado quando cabe inteiro; títulos longos podem quebrar
                // em até duas linhas em vez de terminar em reticências.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(ex.title).font(Theme.screenTitle(scale))
                        Text(ex.concept).font(Theme.scaled(13, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                    }
                    .lineLimit(1)
                    Text(ex.title)
                        .font(Theme.screenTitle(scale))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 10)
            status.fixedSize()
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
        } else if session.allPassed {
            Pill(text: lang.t("Solved", "Resolvido"), color: Theme.pass, symbol: "checkmark")
        } else if !session.finishedOnce, saved.solved {
            // `solved` diz que algum código já passou; o do editor ainda não foi testado.
            Pill(text: lang.t("Solved before", "Já resolvido"), color: Theme.secondary, symbol: "checkmark")
                .help(lang.t("You have solved this exercise. The code in the editor has not been tested yet.",
                             "Você já resolveu este exercício. O código que está no editor ainda não foi testado."))
        } else if session.finishedOnce {
            Pill(text: lang.t("\(session.passedCount) of \(session.total) tests", "\(session.passedCount) de \(session.total) testes"), color: Theme.warn)
        } else if saved.total > 0 {
            Pill(text: lang.t("\(saved.passed) of \(saved.total) tests", "\(saved.passed) de \(saved.total) testes"), color: Theme.warn)
        } else {
            Pill(text: lang.t("\(session.total) tests", "\(session.total) testes"), color: Theme.secondary)
        }
    }
}

/// Faixa que aparece sob os testes quando todos passam.
private struct SolvedBar: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let session: ExerciseSession
    let onSolution: () -> Void
    let onGo: (Exercise) -> Void

    /// Ao lado dos botões quando cabe inteiro; na coluna estreita, em cima deles.
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                message
                Spacer(minLength: 8)
                buttons
            }
            VStack(alignment: .leading, spacing: 10) {
                message
                buttons
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .controlSize(.small)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .tinted(Theme.pass)
        .background(.background, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    private var message: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.pass).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(lang.t("All \(session.total) tests passed.", "Todos os \(session.total) testes passaram."))
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.35, weight: .semibold))
                    .monospacedDigit()
                Text(session.nextExercise.map { lang.t("Up next: \($0.title).", "Próxima parada: \($0.title).") } ?? lang.t("That was the last exercise on the track.", "Era o último exercício da trilha."))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
            }
        }
    }

    private var buttons: some View {
        HStack(spacing: 10) {
            Button { onSolution() } label: { Label(lang.t("See the Solution", "Ver a solução"), systemImage: "eye") }
                .buttonStyle(.bordered)
            if let next = session.nextExercise {
                Button { onGo(next) } label: { Label(lang.t("Next exercise", "Próximo exercício"), systemImage: "arrow.right") }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
            }
        }
    }
}

private struct SolvedToast: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.pass).accessibilityHidden(true)
            Text(lang.t("Exercise solved.", "Exercício resolvido."))
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.35, weight: .semibold))
                .foregroundStyle(Theme.text)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(Theme.pass.opacity(0.12))
    }
}

private struct SolutionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let session: ExerciseSession
    /// O espaço da tela por trás da folha.
    let pane: Pane

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                LabelText(lang.t("Reference solution", "Solução de referência"))
                Text(session.exercise.title).font(Theme.scaled(18, scale: scale, maxFactor: 1.4, weight: .semibold))
            }
            ScrollView { CodeBlock(code: session.exercise.solution, size: 13) }
            HStack {
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(session.exercise.solution, forType: .string)
                } label: { Label(lang.t("Copy", "Copiar"), systemImage: "doc.on.doc") }
                    .buttonStyle(.bordered)
                Spacer()
                HStack(spacing: 8) {
                    Button(lang.t("Close", "Fechar")) { dismiss() }
                        .buttonStyle(.bordered)
                        .keyboardShortcut(.cancelAction)
                    LoadSolutionButton(code: session.code, starter: session.exercise.starter, solution: session.exercise.solution) {
                        session.loadSolution()
                        dismiss()
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .padding(20)
        .frame(width: size.width, height: size.height)
    }

    /// A folha do tamanho do código, até onde a janela deixa.
    private var size: CGSize {
        let lines = session.exercise.solution.split(separator: "\n", omittingEmptySubsequences: false)
        let font = EditorPalette.font(13 * scale)
        let advance = ("0" as NSString).size(withAttributes: [.font: font]).width
        let width = CGFloat(lines.map(\.count).max() ?? 0) * advance + 64
        let height = CGFloat(lines.count) * (font.ascender - font.descender + 2) + 150 * min(scale, 1.3)
        return CGSize(width: max(640, min(width, pane.size.width * 0.95)), height: max(360, min(height, pane.size.height * 0.95)))
    }
}
