import AppKit
import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// An exercise: the editor on top and, below, the tests or the compiler errors. The statement and
/// the hints are in the right panel.
struct ExerciseView: View {
    @Environment(CourseModel.self) private var app
    @Bindable var session: ExerciseSession
    @Binding var showInspector: Bool
    @State private var revealLine: LineReveal?
    @State private var headerHeight: CGFloat = 0
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                ExerciseHeader(session: session)
                if session.keepsOtherCode { OtherLanguageNote() }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
            Divider().overlay(Theme.hairline)
            if let run = session.reviewing {
                ReviewBanner(run: run) { session.endReview() }
                Divider().overlay(Theme.hairline)
            }
            if !showInspector {
                PromptBanner(reserved: headerHeight + (session.exercise.kind == .predict ? 360 : 350)) { showInspector = true } prompt: {
                    MarkdownText(text: session.exercise.summary, size: 13)
                }
                Divider().overlay(Theme.hairline)
            }
            if session.exercise.kind == .predict {
                // The program and the answers sit side by side as soon as its longest line fits in
                // a little less than half; stacked, the program has the height of its lines.
                AdaptiveSplit(.prediction, sideBySideFrom: max(1000, programWidth / 0.46),
                              stacked: .init(0.64, ideal: height(lines: lines(of: session.exercise.starter)), minFirst: 150, minSecond: 210),
                              sideBySide: .init(0.46, minFirst: 360, minSecond: 480)) {
                    CodeEditor(text: .constant(session.exercise.starter), language: EditorLanguage(app.engine), palette: CodePalette.editor,
                               marks: predictionMarks, revealLine: revealLine, document: app.language, editable: false, name: session.exercise.fileName) { session.runTests() }
                        .background(Theme.panel)
                } second: {
                    PredictPanel(session: session) { revealLine = LineReveal(line: $0) }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                // Stacked, the editor has the height of the exercise, with room to write, and the
                // tests get the rest.
                let written = max(lines(of: session.exercise.starter), lines(of: session.exercise.solution))
                AdaptiveSplit(.exercise, stacked: .init(0.56, ideal: height(lines: written + 3), minFirst: 160, minSecond: 190)) {
                    CodeEditor(text: $session.code, language: EditorLanguage(app.engine), palette: CodePalette.editor,
                               marks: session.marks, revealLine: revealLine, document: app.language, name: session.exercise.fileName) { session.runTests() }
                        .background(Theme.panel)
                } second: {
                    VStack(spacing: 0) {
                        if app.toolchainState.isMissing {
                            ToolchainMissing()
                        } else {
                            TestPanel(session: session) { revealLine = LineReveal(line: $0) }
                                .explainScope(session.explainScope)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .toolbar { actions }
        .announcesResult(session.resultText.map(MarkdownText.plain), run: session.runs)
        .announcesResult(session.verdict.map { MarkdownText.plain([$0.title, $0.answer].compactMap(\.self).joined(separator: " ")) })
        .confirmationDialog(app.t("See the solution before you finish?", "Ver a solução antes de terminar?"),
                            isPresented: $session.confirmingSolution) {
            Button(app.t("See the Solution", "Ver a solução")) { session.openSolution() }
            Button(app.t("Keep Trying", "Continuar tentando"), role: .cancel) {}
        } message: {
            Text(session.reviewing == nil ? app.spec.solutionNudge(app.language) : app.language.solutionInReview)
        }
        .confirmationDialog(app.t("Restore the starter code?", "Restaurar o código inicial?"), isPresented: $session.confirmingReset) {
            Button(app.t("Restore", "Restaurar"), role: .destructive) { session.resetToStarter() }
            Button(app.t("Cancel", "Cancelar"), role: .cancel) {}
        } message: {
            Text(app.t("Your code is replaced by the code the exercise started with.", "O seu código dá lugar ao do começo do exercício."))
        }
        .confirmationDialog(app.t("Replace the Playground code?", "Trocar o código do Rascunho?"), isPresented: $session.confirmingPlayground) {
            Button(app.t("Replace", "Trocar"), role: .destructive) { session.openPlayground() }
            Button(app.t("Cancel", "Cancelar"), role: .cancel) {}
        } message: {
            Text(app.t("Everything you have in the Playground gives way to a copy of this code, and Undo doesn't bring it back.",
                       "Tudo o que está no Rascunho dá lugar a uma cópia deste código, e o Desfazer não traz de volta."))
        }
        .sheet(isPresented: $session.showingSolution) {
            SolutionSheet(session: session, room: pane.size)
        }
    }

    private func lines(of code: String) -> Int {
        code.split(separator: "\n", omittingEmptySubsequences: false).count
    }

    /// The editor's height with that many lines.
    private func height(lines: Int) -> CGFloat { CGFloat(lines) * 13 * scale * 1.28 + 28 }

    /// The width of the program's longest line in the editor, with the number margin, at scale 1.
    private var programWidth: CGFloat {
        let longest = session.exercise.starter.split(separator: "\n").map(\.count).max() ?? 0
        return CGFloat(longest) * 13 * 0.62 + 64
    }

    /// After the answer, the errors and the panic marked in the program.
    private var predictionMarks: [LineMark] {
        guard let outcome = session.revealed else { return [] }
        let file = session.exercise.fileName
        var marks = outcome.errors.compactMap { d in d.line(in: file).map { LineMark(line: $0, message: d.message, severity: .error) } }
        if let location = outcome.panic?.location, location.file == file {
            marks.append(LineMark(line: location.line, message: outcome.panic?.message ?? app.t("panic", "pânico"), severity: .error))
        }
        return marks
    }

    // The previous/next arrows go in CourseHost's `.navigation` area, to keep at most 3 groups of
    // controls in the toolbar (navigation, secondary actions + primary action, panel).
    //
    // Where not everything fits, the toolbar sends to the overflow menu (») what has the least
    // priority: the path and these actions, which the Exercise menu also has, and never Test.
    @ToolbarContentBuilder
    private var actions: some ToolbarContent {
        ToolbarSpacer(.flexible, placement: .primaryAction)
        if #available(macOS 26.1, *) {
            if session.exercise.kind != .predict {
                codeActions.visibilityPriority(.low)
                ToolbarSpacer(.fixed, placement: .primaryAction)
            }
            mainAction.visibilityPriority(.high)
        } else {
            if session.exercise.kind != .predict {
                codeActions
                ToolbarSpacer(.fixed, placement: .primaryAction)
            }
            mainAction
        }
    }

    private var codeActions: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button { session.requestReset() } label: {
                Label(app.t("Restore Starter Code", "Restaurar o código inicial"), systemImage: "arrow.counterclockwise")
            }
            .disabled(!session.canReset)
            .accessibilityLabel(app.t("Restore Starter Code", "Restaurar o código inicial"))
            .help(app.t("Restore the starter code", "Restaurar o código inicial"))
            Button { session.requestSolution() } label: {
                Label(app.t("Show Solution", "Mostrar a solução"), systemImage: "eye")
            }
            .accessibilityLabel(app.t("Show Solution", "Mostrar a solução"))
            .help(app.t("Show the reference solution", "Mostrar a solução de referência"))
            if session.opensInPlayground {
                Button { session.requestPlayground() } label: {
                    Label(app.t("Open in Playground", "Abrir no Rascunho"), systemImage: "square.and.pencil")
                }
                .accessibilityLabel(app.t("Open in Playground", "Abrir no Rascunho"))
                .help(app.t("Copy this code to the Playground to run it and see what it prints",
                            "Copiar este código para o Rascunho, para executar e ver o que ele imprime"))
            }
        }
    }

    private var mainAction: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            if session.exercise.kind == .predict {
                Button { session.answer() } label: {
                    HStack(spacing: 6) {
                        Label(app.t("Answer", "Responder"), systemImage: "checkmark").labelStyle(.titleAndIcon)
                        KeyHint(keys: "⌘↩")
                    }
                }
                .buttonStyle(.glassProminent)
                .tint(Theme.accent)
                .keyboardShortcut(.run)
                .disabled(session.choice == nil || session.answered != nil)
                .accessibilityLabel(app.t("Answer", "Responder"))
                .help(answerHelp)
                .id(answerHelp)
            } else {
                Button { session.runTests() } label: {
                    HStack(spacing: 6) {
                        Label(app.t("Run Tests", "Testar"), systemImage: "play.fill").labelStyle(.titleAndIcon)
                        KeyHint(keys: "⌘↩")
                    }
                }
                .buttonStyle(.glassProminent)
                .tint(Theme.accent)
                .keyboardShortcut(.run)
                .disabled(app.runner == nil)
                .accessibilityLabel(app.t("Run Tests", "Testar"))
                .help(app.missingTool ?? app.spec.runTestsHelp(app.language) + " (⌘↩)")
                .id(app.missingTool)
            }
        }
    }

    /// Disabled, the button says what is missing. The toolbar only reads the tooltip again when the
    /// `id` changes.
    private var answerHelp: String {
        if session.answered != nil {
            return app.t("You have already answered. Answer Again clears your answer.", "Você já respondeu. O Responder de novo apaga a sua resposta.")
        }
        if session.choice == nil { return app.t("Pick an answer first", "Escolha uma resposta primeiro") }
        return app.t("Answer and see what \(app.spec.tool) does (⌘↩)", "Responder e ver o que o \(app.spec.tool) faz (⌘↩)")
    }
}

private struct ExerciseHeader: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let session: ExerciseSession

    var body: some View {
        let exercise = session.exercise
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                eyebrow
                // Without width for the whole concept, it disappears instead of turning into a
                // letter and an ellipsis: the English titles are longer and got to that in the
                // minimum window.
                ViewThatFits(in: .horizontal) {
                    if showsConcept {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            title
                            Text(exercise.concept)
                                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                                .foregroundStyle(Theme.secondary)
                                .fixedSize()
                        }
                    }
                    title.minimumScaleFactor(0.6).help(showsConcept ? exercise.concept : "")
                }
            }
            Spacer(minLength: 12)
            status
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private var showsConcept: Bool { session.progress.showsConcept || session.answered != nil }

    private var title: some View {
        Text(session.exercise.title).font(Theme.screenTitle(scale)).accessibilityAddTraits(.isHeader).foregroundStyle(Theme.text).lineLimit(1)
    }

    /// The kind and the position always show in full; what shortens is the file name, which
    /// disappears when there is not enough width left to recognize it: with large type it became a
    /// dash between two dots.
    private var eyebrow: some View {
        let all = app.course.exercises
        let n = (all.firstIndex(of: session.exercise) ?? 0) + 1
        let color = app.spec.id.accessibleColor
        let kind = LabelText(app.engine.kindLabel(session.exercise.kind, in: app.language), color: color).fixedSize()
        let position = LabelText(" · " + app.t("\(n) of \(all.count)", "\(n) de \(all.count)"), color: color).fixedSize()
        let file = FileName(session.exercise.fileName, color: color).lineLimit(1).truncationMode(.middle)
        let dot = LabelText(" · ", color: color).fixedSize()
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) { kind; dot; file; position }
            HStack(spacing: 0) { kind; dot; file.frame(minWidth: 80, idealWidth: 80); position }
            HStack(spacing: 0) { kind; position }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var status: some View {
        let saved = session.progress
        if session.exercise.kind == .predict {
            if session.answered == nil {
                if saved.solved {
                    Pill(text: session.sawAnswer ? app.t("Solved on a retry", "Resolvido na nova tentativa") : app.t("Solved", "Resolvido"),
                         color: session.sawAnswer ? Theme.secondary : Theme.pass, symbol: "checkmark")
                } else {
                    Pill(text: app.t("Not answered", "Sem resposta"), color: Theme.secondary)
                }
            } else if session.answeredRight {
                Pill(text: session.sawAnswer ? app.t("Right on a retry", "Acertou na nova tentativa") : app.t("Right", "Acertou"),
                     color: session.sawAnswer ? Theme.secondary : Theme.pass, symbol: "checkmark")
            } else {
                Pill(text: app.t("Wrong", "Errou"), color: Theme.fail, symbol: "xmark")
            }
        } else if session.running {
            Pill(text: app.spec.runningPill(app.language), color: Theme.secondary, symbol: "circle.dotted")
        } else if session.finishedOnce, let violations = session.violations {
            // The name of the first, and how many others: the whole sentence is in the panel.
            let others = Set(violations.map(\.word)).count - 1
            Pill(((violations[0].line == nil ? app.t("Missing ", "Falta ") : app.t("Uses ", "Usa ")) + violations[0].word.ruleMarkdown
                  + (others > 0 ? app.t(" and \(others) more", " e mais \(others)") : "")).inlineMarkdown,
                 color: Theme.fail, symbol: "nosign")
        } else if session.emptyFile {
            Pill(text: app.t("Empty file", "Arquivo vazio"), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
        } else if session.finishedOnce, let errors = session.compileErrors {
            Pill(text: app.spec.pill(forRejected: errors.filter { $0.level == .error })(app.language), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
        } else {
            switch session.codeState {
            case .solved:
                Pill(text: app.t("Solved", "Resolvido"), color: Theme.pass, symbol: "checkmark")
            case .solvedBefore:
                Pill(text: app.t("Solved before", "Já resolvido"), color: Theme.secondary, symbol: "checkmark")
                    .help(app.t("You have solved this exercise. The code in the editor has not been tested yet.",
                                "Você já resolveu este exercício. O código que está no editor ainda não foi testado."))
            case .tested:
                Pill(text: app.language.tests(session.passedCount, of: session.total), color: Theme.warn)
            case .untested:
                if let saved = session.savedRun {
                    Pill(text: app.language.tests(saved.passed, of: saved.total), color: Theme.warn)
                } else {
                    Pill(text: session.total == 1 ? app.t("1 test", "1 teste") : app.t("\(session.total) tests", "\(session.total) testes"), color: Theme.secondary)
                }
            }
        }
    }
}

private struct SolutionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let session: ExerciseSession
    /// The size of the exercise screen behind the sheet.
    let room: CGSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                LabelText(app.t("Reference Solution", "Solução de referência"))
                Text(session.exercise.title).font(Theme.scaled(18, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(Theme.text)
            }
            ScrollView {
                Text(CodePalette.attributed(session.exercise.solution, size: max(12.5 * scale, Theme.minimumSize), language: app.engine))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
            }
            .card(radius: Theme.innerRadius, fill: Theme.panel)
            .frame(height: codeSize.height)
            HStack {
                CopyButton(app.t("Copy", "Copiar"), text: session.exercise.solution)
                Spacer()
                Button(app.t("Close", "Fechar")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                LoadSolutionButton(code: session.code, starter: session.exercise.starter, solution: session.exercise.solution) {
                    session.loadSolution()
                    dismiss()
                }
            }
        }
        .padding(20)
        .frame(width: codeSize.width + 40)
    }

    /// The size of the code, as far as the screen behind the sheet allows: then the lines wrap and
    /// it scrolls.
    private var codeSize: CGSize {
        let lines = session.exercise.solution.split(separator: "\n", omittingEmptySubsequences: false)
        let body = 12.5 * scale
        let width = CGFloat(lines.map(\.count).max() ?? 0) * body * 0.62 + 32
        let height = CGFloat(lines.count) * body * 1.25 + 28
        return CGSize(width: max(640, min(width, 960, room.width - 80)),
                      height: max(140, min(height, max(300, room.height * 0.7))))
    }
}

extension ExerciseSession {
    /// The Exercise menu while this exercise is open. In a prediction there is no code to restore
    /// or solution to show: ⌘↩ answers.
    var menu: MenuContent {
        let lang = app.language
        let predicts = exercise.kind == .predict
        return MenuContent(title: lang.t("Exercise", "Exercício"), items: [
            .init(predicts ? lang.t("Answer", "Responder") : lang.t("Run Tests", "Testar"), shortcut: .run) { self.runTests() },
            .init(lang.t("Restore Starter Code…", "Restaurar o código inicial…"), enabled: canReset && !predicts, startsGroup: true) { self.requestReset() },
            .init(lang.t("Show Solution", "Mostrar a solução"), enabled: !predicts) { self.requestSolution() },
            .init(lang.t("Open in Playground", "Abrir no Rascunho"), enabled: opensInPlayground) { self.requestPlayground() },
            .init(fromGuide ? lang.t("Read the Guide", "Ler o guia") : lang.t("Read the Chapter", "Ler o capítulo")) { self.showChapter() },
        ])
    }
}

extension Exercise.Kind {
    /// The kind's icon, in the sidebar and in the chapter links.
    var symbol: String {
        switch self {
        case .fix: "wrench.adjustable"
        case .write: "chevron.left.forwardslash.chevron.right"
        case .predict: "questionmark.bubble"
        case .refactor: "arrow.triangle.2.circlepath"
        }
    }
}
