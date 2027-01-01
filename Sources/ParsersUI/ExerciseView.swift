import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

struct ExerciseView: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    @AppStorage(SettingsKey.showInspector) private var showInspector = true
    @Bindable var session: ExerciseSession
    @State private var tab: BottomTab = .tests
    @State private var revealLine: LineReveal?
    @State private var headerHeight: CGFloat = 0

    enum BottomTab: Hashable { case tests, tryIt, console }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                ExerciseHeader(session: session)
                if session.keepsOtherCode { OtherLanguageNote() }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
            if let run = session.reviewing {
                Divider().overlay(Theme.hairline)
                ReviewBanner(run: run) { session.endReview() }
            }
            if !showInspector {
                Divider().overlay(Theme.hairline)
                PromptBanner(reserved: headerHeight + 300) { showInspector = true } prompt: {
                    GuideText(html: session.exercise.summary, size: 13, color: Theme.prose, design: .default)
                }
            }
            Divider().overlay(Theme.hairline)
            AdaptiveSplit(.exercise, sideBySideFrom: nil, stacked: .init(0.5, minFirst: 150, minSecond: 150)) {
                CodeEditor(text: $session.code, language: .typeScript(session.completer), palette: CodePalette.editor, marks: session.marks,
                           focusLine: focusLine, revealLine: revealLine, document: app.language, name: session.exercise.title)
                    .background(Theme.panel)
            } second: {
                bottomPanel
            }
        }
        .toolbar { actions }
        .explainScope(session.explainScope)
        .announcesResult(session.resultText, run: session.runs)
        .overlay(alignment: .top) {
            if session.justSolved { SolvedBanner().padding(.top, 70).transition(.move(edge: .top).combined(with: .opacity)) }
        }
        .motionSafeAnimation(.easeOut(duration: 0.25), value: session.justSolved)
        .task(id: app.language) { await session.completer.warmUp() }
        .task(id: session.justSolved) {
            guard session.justSolved else { return }
            try? await Task.sleep(for: .seconds(3))
            session.dismissSolvedBanner()
        }
        .confirmationDialog(app.t("View the solution before solving?", "Ver a solução antes de resolver?"), isPresented: $session.confirmingSolution) {
            Button(app.t("View solution", "Ver a solução")) { session.openSolution() }
            Button(app.t("Keep trying", "Continuar tentando"), role: .cancel) {}
        } message: {
            Text(session.reviewing != nil ? app.language.solutionInReview
                 : app.t("It'll still be here later. A single hint is usually enough to get unstuck.", "Ela continua aqui depois. Uma dica costuma bastar para destravar."))
        }
        .confirmationDialog(app.t("Restore the starter code?", "Restaurar o código inicial?"), isPresented: $session.confirmingReset) {
            Button(app.t("Restore", "Restaurar"), role: .destructive) { session.resetToStarter() }
            Button(app.t("Cancel", "Cancelar"), role: .cancel) {}
        } message: {
            Text(app.t("Your code is replaced by the code the exercise started with.", "O seu código dá lugar ao do começo do exercício."))
        }
        .sheet(isPresented: $session.showingSolution) {
            // The code's width, up to that of the middle column; the height follows the window.
            SolutionSheet(session: session)
                .frame(
                    width: max(640, min(CodeBlock.width(of: session.exercise.solution, scale: scale) + 60, pane.size.width)),
                    height: pane.height(0.8, atLeast: 520, upTo: 860)
                )
        }
    }

    private var focusLine: Int? { tab == .tryIt ? traceFocusLine : nil }
    @State private var traceFocusLine: Int?

    @ToolbarContentBuilder
    private var actions: some ToolbarContent {
        ToolbarSpacer(.flexible, placement: .primaryAction)
        // Where not everything fits, the ones that go to the overflow menu (») are Restore and
        // Solution, and never Test.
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
        ToolbarItemGroup(placement: .primaryAction) {
            Button { session.requestReset() } label: {
                Label(app.t("Restore Starter Code", "Restaurar o código inicial"), systemImage: "arrow.counterclockwise")
            }
            .disabled(!session.canReset)
            .accessibilityLabel(app.t("Restore Starter Code", "Restaurar o código inicial"))
            .help(app.t("Restore the starter code (⌘Z in the editor undoes)", "Restaurar o código inicial (⌘Z no editor desfaz)"))
            Button { session.requestSolution() } label: {
                Label(app.t("Show Solution", "Mostrar a solução"), systemImage: "eye")
            }
            .accessibilityLabel(app.t("Show Solution", "Mostrar a solução"))
            .help(app.t("Show the reference solution", "Mostrar a solução de referência"))
        }
    }

    private var testAction: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button { session.runTests() } label: {
                HStack(spacing: 6) {
                    Label(app.t("Run Tests", "Testar"), systemImage: "play.fill").labelStyle(.titleAndIcon)
                    KeyHint(keys: "⌘↩")
                }
            }
            .buttonStyle(.glassProminent)
            .tint(Theme.accent)
            .keyboardShortcut(.run)
            .accessibilityLabel(app.t("Run Tests", "Testar"))
            .help(app.t("Run all tests (⌘↩)", "Rodar todos os testes (⌘↩)"))
        }
    }

    private func autoRun(_ title: String) -> some View {
        Toggle(title, isOn: Binding(get: { app.progress.autoRun }, set: { app.progress.autoRun = $0 }))
            .toggleStyle(.namedSwitch)
            .controlSize(.mini)
            .foregroundStyle(Theme.secondary)
            .lineLimit(1)
            .fixedSize()
            .accessibilityLabel(app.t("Run on edit", "Rodar ao editar"))
    }

    private var bottomPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Picker(app.t("Panel", "Painel"), selection: $tab) {
                    Text(app.t("Tests  \(testsBadge)", "Testes  \(testsBadge)")).monospacedDigit().tag(BottomTab.tests)
                    Text(app.t("Try it", "Experimentar")).tag(BottomTab.tryIt)
                    Text(logCount > 0 ? "Console  \(logCount)" : "Console").monospacedDigit().tag(BottomTab.console)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                Spacer(minLength: 0)
                if session.running { ProgressView().controlSize(.small) }
                // In the minimum window the whole name doesn't fit next to the tabs.
                ViewThatFits(in: .horizontal) {
                    autoRun(app.t("Run on edit", "Rodar ao editar"))
                    autoRun(app.t("On edit", "Ao editar"))
                    autoRun("").labelsHidden()
                }
                .help(app.t("Runs tests whenever the code changes", "Roda os testes a cada mudança no código"))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            Divider().overlay(Theme.hairline)
            switch tab {
            case .tests:
                TestResultsView(session: session) { line in revealLine = LineReveal(line: line) } onTry: { input in
                    tab = .tryIt
                    session.runTrace(input: input)
                }
            case .tryIt:
                TryItView(session: session, focusLine: $traceFocusLine)
            case .console:
                ConsoleView(session: session)
            }
        }
    }

    private var testsBadge: String {
        if session.compileError != nil { return "!" }
        if !session.finishedOnce && !session.running { return "\(session.exercise.tests.count)" }
        return "\(session.passedCount)/\(session.exercise.tests.count)"
    }

    private var logCount: Int {
        session.results.compactMap { $0 }.reduce(0) { $0 + $1.logs.count } + (session.trace?.logs.count ?? 0)
    }
}

struct ExerciseHeader: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let session: ExerciseSession

    var body: some View {
        let ex = session.exercise
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                LabelText(eyebrow, color: Catalog.exercisesColor)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(ex.title)
                            .font(Theme.screenTitle(scale))
                            .accessibilityAddTraits(.isHeader)
                            .foregroundStyle(Theme.text)
                            .fixedSize(horizontal: true, vertical: false)
                        Text(ex.concept)
                            .font(Theme.scaled(13, scale: scale))
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(ex.title)
                            .font(Theme.screenTitle(scale))
                            .accessibilityAddTraits(.isHeader)
                            .foregroundStyle(Theme.text)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(ex.concept)
                            .font(Theme.scaled(13, scale: scale))
                            .foregroundStyle(Theme.secondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .layoutPriority(1)
            }
            Spacer(minLength: 8)
            status.fixedSize()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    /// The module name is already in the toolbar path.
    private var eyebrow: String {
        let all = app.book.exercises
        let n = (all.firstIndex { $0.id == session.exercise.id } ?? 0) + 1
        return app.t("Module \(session.exercise.module + 1) · exercise \(n) of \(all.count)",
                     "Módulo \(session.exercise.module + 1) · exercício \(n) de \(all.count)")
    }

    @ViewBuilder private var status: some View {
        let saved = session.progress
        let total = session.exercise.tests.count
        if session.running {
            Pill(text: app.t("Testing", "Testando"), color: Theme.secondary, symbol: "circle.dotted")
        } else if session.compileError != nil {
            Pill(text: app.t("Compile error", "Não compila"), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
        } else if session.allPassed {
            Pill(text: app.t("Solved", "Resolvido"), color: Theme.pass, symbol: "checkmark")
        } else if session.finishedOnce {
            Pill(text: app.language.tests(session.passedCount, of: total), color: Theme.warn)
        } else if saved.solved {
            // `solved` says some code has already passed; the one in the editor hasn't been tested yet.
            Pill(text: app.t("Solved before", "Já resolvido"), color: Theme.secondary, symbol: "checkmark")
                .help(app.t("You have solved this exercise. The code in the editor has not been tested yet.",
                            "Você já resolveu este exercício. O código que está no editor ainda não foi testado."))
        } else if session.canReset, saved.total > 0 {
            Pill(text: app.language.tests(saved.passed, of: saved.total), color: Theme.warn)
        } else {
            Pill(text: app.t("\(total) tests", "\(total) testes"), color: Theme.secondary)
        }
    }
}

struct LevelDots: View {
    @Environment(CourseModel.self) private var app
    let level: Int
    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...3, id: \.self) { k in
                Circle().fill(k <= level ? Catalog.exercisesColor : Theme.hairline).frame(width: 6, height: 6)
            }
        }
        .help(app.t("Difficulty \(level) of 3", "Dificuldade \(level) de 3"))
        .accessibilityElement()
        .accessibilityLabel(app.t("Difficulty \(level) of 3", "Dificuldade \(level) de 3"))
    }
}

private struct SolvedBanner: View {
    @Environment(CourseModel.self) private var app
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.pass).accessibilityHidden(true)
            Text(app.t("All tests passed.", "Todos os testes passaram.")).fontWeight(.semibold)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassEffect(.regular.tint(Theme.pass.opacity(0.2)), in: Capsule())
    }
}

private struct SolutionSheet: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let session: ExerciseSession

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(app.t("Solution: \(session.exercise.title)", "Solução: \(session.exercise.title)")).font(.headline)
            ScrollView { CodeBlock(code: session.exercise.solution) }
                .frame(minHeight: 300)
            HStack {
                Button(app.t("Copy", "Copiar")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(session.exercise.solution, forType: .string)
                }
                Spacer()
                Button(app.t("Close", "Fechar")) { dismiss() }.keyboardShortcut(.cancelAction)
                LoadSolutionButton(code: session.code, starter: session.exercise.starter, solution: session.exercise.solution) {
                    session.loadSolution()
                    dismiss()
                }
            }
        }
        .padding(20)
    }
}

struct ConsoleView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let session: ExerciseSession

    var body: some View {
        let lines = consoleLines
        if lines.isEmpty {
            EmptyState(
                symbol: "terminal",
                title: app.t("Nothing in console", "Nada no console"),
                detail: app.t(
                    "Use console.log(...) in your code. Output from each test and from Try it appears here.",
                    "Use console.log(...) no seu código. A saída de cada teste e do Experimentar aparece aqui."
                )
            )
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(line.source).font(Theme.mono(scale)).foregroundStyle(Theme.secondary).frame(width: 96 * scale, alignment: .leading)
                            Text(line.text).font(Theme.mono(scale)).foregroundStyle(line.text.hasPrefix("erro:") || line.text.hasPrefix("error:") ? Theme.fail : Theme.text)
                                .textSelection(.enabled)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
            }
        }
    }

    private var consoleLines: [(source: String, text: String)] {
        var out: [(String, String)] = []
        if let t = session.trace { out += t.logs.map { (app.t("try it", "experimentar"), $0) } }
        for r in session.results.compactMap({ $0 }) { out += r.logs.map { (app.t("test \(r.index + 1)", "teste \(r.index + 1)"), $0) } }
        return out
    }
}
