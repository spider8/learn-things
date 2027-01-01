import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// A guide exercise: statement, editor with the saved draft, Run, Check, hints and solution. Run
/// runs on the store and undoes at the end, or on a copy of it when the script needs to really
/// write; Check always grades on a copy.
struct GuideExerciseCard: View {
    @Environment(CourseModel.self) private var app
    @Environment(ChapterCards.self) private var cards
    @Environment(\.textScale) private var scale
    let exercise: GuideExercise
    let chapter: Chapter

    @State private var revealLine: LineReveal?
    @State private var confirmSolution = false

    private var last: GuideAttempt { cards.attempt(exercise.id) }

    var body: some View {
        TitledCard {
            header
        } content: {
            VStack(alignment: .leading, spacing: 14) {
                if let review {
                    ReviewBanner(run: review.run) { app.endGuideReview() }
                        .clipShape(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
                        .asksNoWidth()
                }
                GuideText(html: exercise.task, size: 15)
                    .asksNoWidth()
                CardEditor(text: codeBinding, original: exercise.starter, language: exercise.check == .none ? .sqlOrProse : .sql,
                           marks: last.marks, revealLine: revealLine, minimumLines: 4, spareLines: 1, onRun: primaryAction)
                if exercise.check == .none {
                    Text(app.language.t("A scratchpad for your answer, in plain text or SQL. Run only works with SQL.",
                                        "Rascunho para a sua resposta, em texto ou em SQL. Executar só funciona com SQL."))
                        .font(Theme.scaled(12, scale: scale))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .asksNoWidth()
                }
                actions
                    .asksNoWidth()
                GuideExerciseOutcome(exercise: exercise, verdict: last.verdict, failure: last.failure, output: last.output, attempt: last.count) {
                    .sql($0, exercise: exercise, code: last.checkedCode ?? code, line: last.marks.first?.line, language: app.language)
                } hints: {
                    if hintsShown > 0 { hints.asksNoWidth() }
                }
                if last.showSolution || last.verdict?.ok == true { reveal.asksNoWidth() }
            }
        }
        .motionSafeAnimation(.smooth, value: hintsShown)
        .motionSafeAnimation(.smooth, value: last.showSolution)
        .motionSafeAnimation(.smooth, value: last.count)
        .confirmationDialog(app.language.t("View solution before solving?", "Ver a solução antes de resolver?"), isPresented: $confirmSolution) {
            Button(app.language.t("Show solution", "Ver a solução")) { openSolution() }
            Button(app.language.t("Keep trying", "Continuar tentando"), role: .cancel) {}
        } message: {
            Text(review != nil ? app.language.solutionInReview : exercise.hints.isEmpty
                 ? app.language.t("It will still be here later.", "Ela continua aqui depois.")
                 : app.language.t("It will still be here later. A single hint is usually enough to get unstuck.", "Ela continua aqui depois. Uma dica costuma bastar para destravar."))
        }
    }

    /// The day's review redoing this exercise: the code and the hints live in it.
    private var review: GuideReview? {
        app.guideReview.flatMap { $0.run.item == exercise.id ? $0 : nil }
    }

    /// The saved one, or that of the review in progress.
    private var progress: ExerciseProgress {
        guard let review else { return app.progress.progress(exercise.id) }
        var shown = ExerciseProgress()
        shown.solved = review.run.outcome == .right || review.run.outcome == .hard
        shown.sawSolution = review.run.outcome == .wrong
        shown.hintsShown = review.hintsShown
        return shown
    }
    private var code: String { review?.code ?? progress.code ?? exercise.starter }
    private var hintsShown: Int { min(progress.hintsShown, exercise.hints.count) }

    private var codeBinding: Binding<String> {
        Binding(get: { code }, set: { setCode($0) })
    }

    private func setCode(_ new: String) {
        guard new != code else { return }
        if let review {
            review.code = new
        } else {
            app.progress.update(exercise.id) { $0.code = new == exercise.starter ? nil : new }
        }
        last.marks = []
    }

    /// With large text and the badge, what was left for the title squeezed the number and broke the
    /// badge mid-word: in that case the title moves down to its own line.
    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                number
                title.frame(idealWidth: 140 * scale, maxWidth: .infinity, alignment: .leading)
                marks
            }
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    number
                    Spacer(minLength: 8)
                    marks
                }
                .padding(.top, 10)
                title
            }
        }
    }

    private var number: some View {
        LabelText(exercise.num, color: Catalog.color(ofPart: chapter.part)).fixedSize()
    }

    private var title: some View {
        HighlightedText(exercise.title)
            .font(Theme.cardTitle(scale))
            .foregroundStyle(Theme.text)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 10)
    }

    private var marks: some View {
        let lang = app.language
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            if progress.solved {
                Pill(text: lang.t("solved", "resolvido"), color: Theme.pass, symbol: "checkmark").fixedSize()
            } else if progress.sawSolution {
                Pill(text: lang.t("solution viewed", "solução vista"), color: Theme.secondary, symbol: "eye").fixedSize()
            }
            if exercise.check == .none {
                Pill(text: lang.t("no auto-grading", "sem correção automática"), color: Theme.secondary).fixedSize()
            }
            LevelDots(level: exercise.level, color: Catalog.color(ofPart: chapter.part))
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 3 }
        }
    }

    /// In the narrow column the buttons go on two lines, with the full label.
    private var actions: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                runButtons
                Spacer(minLength: 8)
                helpButtons
            }
            VStack(alignment: .leading, spacing: 8) {
                runButtons
                helpButtons
            }
        }
        .figureControls()
    }

    private var runButtons: some View {
        let lang = app.language
        return HStack(spacing: 10) {
            HStack(spacing: 8) {
                if last.busy == .running {
                    Button { app.db.cancel(last.ticket) } label: { Label(lang.t("Stop", "Parar"), systemImage: "stop.fill") }
                        .buttonStyle(.bordered)
                } else {
                    Button(action: execute) { Label(lang.t("Run", "Executar"), systemImage: "play.fill") }
                        .buttonStyle(.bordered)
                        .help(lang.t("Runs only, without grading; rolled back at the end", "Só executa, sem corrigir; tudo é desfeito ao final"))
                        .disabled(last.busy != nil || !app.db.isReady || isProse)
                }
                if exercise.check == .none {
                    if progress.solved {
                        Button(action: toggleDone) { Label(lang.t("Unmark", "Desmarcar"), systemImage: "arrow.uturn.backward") }
                            .buttonStyle(.bordered)
                    } else {
                        Button(action: toggleDone) { Label(lang.t("Mark as done", "Marcar como feito"), systemImage: "checkmark") }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.accent)
                    }
                } else {
                    Button(action: check) {
                        HStack(spacing: 6) {
                            Label(lang.t("Check", "Verificar"), systemImage: "checkmark")
                            KeyHint(keys: "⌘↩")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .help(lang.t("Grade your answer (⌘↩ in editor)", "Corrigir a resposta (⌘↩ no editor)"))
                    .disabled(last.busy != nil || !app.db.isReady)
                }
            }
            // The indicator's place is reserved, so the buttons don't change line while running.
            Color.clear.frame(width: 16, height: 16)
                .overlay { if last.busy != nil { ProgressView().controlSize(.small) } }
            if last.busy == .running, last.ticket?.waiting == true { WaitingTurn() }
        }
    }

    private var helpButtons: some View {
        let lang = app.language
        return FlowLayout(spacing: 8) {
            Button(action: showNextHint) {
                Label(exercise.hints.isEmpty ? lang.t("No hints", "Sem dicas") : lang.t("Hint \(hintsShown)/\(exercise.hints.count)", "Dica \(hintsShown)/\(exercise.hints.count)"), systemImage: "lightbulb")
                    .monospacedDigit()
            }
            .disabled(hintsShown >= exercise.hints.count)
            Button {
                if last.showSolution {
                    last.showSolution = false
                } else if progress.solved || progress.sawSolution {
                    openSolution()
                } else {
                    confirmSolution = true
                }
            } label: {
                Label(solutionTitle, systemImage: last.showSolution ? "eye.slash" : "eye")
            }
            .disabled(exercise.solution.isEmpty && exercise.explain.isEmpty)
            Button(action: reset) { Label(lang.t("Reset", "Limpar"), systemImage: "arrow.counterclockwise") }
                .help(lang.t("Reset to starter code", "Voltar ao código inicial"))
                .disabled(code == exercise.starter && last.output == nil && last.verdict == nil)
        }
        .buttonStyle(.bordered)
    }

    private var solutionTitle: String {
        let lang = app.language
        if last.showSolution { return lang.t("Hide solution", "Ocultar solução") }
        return exercise.check == .none
            ? lang.t("Show annotated solution", "Ver solução comentada")
            : lang.t("Show solution", "Ver solução")
    }

    private var hints: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(0..<hintsShown, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(i + 1).")
                        .font(.system(size: 13 * scale, weight: .semibold))
                        .foregroundStyle(Theme.warn)
                    GuideText(html: exercise.hints[i], size: 14)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tinted(Theme.warn)
        .transition(.opacity)
    }

    private var reveal: some View {
        let lang = app.language
        return VStack(alignment: .leading, spacing: 10) {
            if !exercise.solution.isEmpty {
                HStack {
                    LabelText(lang.t("Reference solution", "Solução de referência"))
                    Spacer()
                    Button {
                        // The verdict and the output were for the previous code; the solution stays open.
                        last.clear()
                        last.showSolution = true
                        setCode(exercise.solution)
                    } label: {
                        Label(lang.t("Copy to editor", "Copiar para o editor"), systemImage: "arrow.up.doc")
                    }
                    .buttonStyle(.borderless)
                    .figureControls()
                    .help(lang.t("Replaces your code with the solution. Press ⌘Z in the editor to undo.", "Troca o seu código pela solução. ⌘Z no editor desfaz."))
                    .disabled(code == exercise.solution)
                }
                CodeBlock(code: exercise.solution, wraps: true)
            }
            if !exercise.explain.isEmpty {
                LabelText(lang.t("Why", "Por quê")).padding(.top, 4)
                BlockList(blocks: exercise.explain, chapter: chapter, textSize: 15)
            }
        }
        .transition(.opacity)
    }

    private func primaryAction() {
        exercise.check == .none ? execute() : check()
    }

    /// A text answer in an open exercise: running it would only give a syntax error.
    private var isProse: Bool { exercise.check == .none && !SQLText.looksLikeSQL(code) }

    private func execute() {
        guard last.busy == nil, app.db.isReady, !isProse else { return }
        let source = code
        let nests = exercise.check != .error && !exercise.controlsTransaction
        let statements = SQLText.split(source)
        // What the app can't undo runs in the graders' copy, as written.
        let inCopy = statements.contains { SQLText.needsNoTx($0.text) || (!nests && SQLText.isTxControl($0.text)) }
        let path = app.searchPath(forChapter: chapter.id)
        let ticket = QueryTicket()
        last.ticket = ticket
        last.busy = .running
        last.verdict = nil
        Task {
            defer { last.busy = nil }
            do {
                let script: @Sendable (PGConnection) throws -> ScriptRun = { c in
                    var run = try ScriptRunner.run(c, source, searchPath: path, mode: .rollback, nestsTx: nests, timeoutMs: 20_000)
                    run.inCopy = inCopy
                    return run
                }
                var run = inCopy ? try await app.db.grade(ticket, script) : try await app.db.run(ticket, script)
                run = try await app.db.withRealCommit(run, ticket, source, searchPath: path)
                show(run, source: source)
            } catch {
                fail(error)
            }
        }
    }

    private func check() {
        guard exercise.check != .none, last.busy == nil, app.db.isReady else { return }
        let source = code
        let ex = exercise
        let path = app.searchPath(forChapter: chapter.id)
        last.busy = .checking
        Task {
            defer { last.busy = nil }
            do {
                let lang = app.language
                let v = try await app.db.grade { c in try GuideGrader.check(c, ex, code: source, searchPath: path, language: lang) }
                last.verdict = v
                last.checkedCode = source
                last.count += 1
                if let user = v.user { show(user, source: source) } else { last.output = nil; last.failure = nil }
                if v.ok, let review {
                    review.run.passed()
                } else if v.ok {
                    app.progress.update(ex.id) { $0.solved = true }
                    app.study.record(.solved, ex.id)
                }
            } catch {
                last.verdict = nil
                fail(error)
                last.count += 1
            }
        }
    }

    /// Shows the output and marks the error line in the editor, when it falls in the learner's code
    /// (the grader runs the verification after it).
    private func show(_ run: ScriptRun, source: String) {
        last.output = run
        last.failure = nil
        guard !(exercise.check == .error && last.verdict?.ok == true), let st = run.errorStatement, st.start < source.utf16.count,
              let mark = run.errorLine(in: source) else {
            last.marks = []
            return
        }
        last.marks = [mark]
        revealLine = LineReveal(line: mark.line)
    }

    private func fail(_ error: any Error) {
        last.output = nil
        last.marks = []
        last.failure = error as? PGError ?? PGError(message: error.localizedDescription)
    }

    private func showNextHint() {
        let next = hintsShown + 1
        if let review {
            review.hintsShown = next
            return review.run.hintShown()
        }
        app.progress.update(exercise.id) { $0.hintsShown = max($0.hintsShown, next) }
        app.study.record(.hint, exercise.id)
    }

    private func openSolution() {
        if let review {
            review.run.solutionOpened()
        } else {
            if !progress.solved { app.progress.update(exercise.id) { $0.sawSolution = true } }
            app.study.record(.solution, exercise.id)
        }
        last.showSolution = true
    }

    private func toggleDone() {
        let done = !progress.solved
        app.progress.update(exercise.id) { $0.solved = done }
        last.showSolution = done
    }

    private func reset() {
        setCode(exercise.starter)
        last.clear()
    }
}

/// What appears below the buttons. The verdict comes first: below the result, a 34-row table pushed
/// it off screen, and whoever got it wrong saw no notice at all.
struct GuideExerciseOutcome<Hints: View>: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.pageScroll) private var pageScroll
    let exercise: GuideExercise
    let verdict: GuideVerdict?
    let failure: PGError?
    let output: ScriptRun?
    /// How many times the learner has checked: on each one, the notice is brought into view.
    let attempt: Int
    let report: (GuideVerdict) -> ErrorReport
    @ViewBuilder let hints: Hints

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let failure {
                ErrorBox(error: failure)
                    .asksNoWidth()
                    .background { mark }
            } else if let verdict {
                GuideVerdictBanner(verdict: verdict, exercise: exercise, explainKey: "sql/guide:\(exercise.id)#\(attempt)/check") { report(verdict) }
                    .id(attempt)
                    .background { mark }
            }
            hints
            if failure == nil, let output {
                // Only grading knows whether the error is the requested one: the same code can come
                // from another command.
                RunOutputView(run: output, expectError: exercise.check == .error && verdict?.ok == true ? exercise.expectError : nil,
                              tail: verdict?.tail, inCase: verdict?.inCase == true, caseChangesRows: verdict?.caseChangesRows == true, inExercise: true,
                              errorShown: verdict?.ok == false)
            }
        }
        .onChange(of: attempt) { showVerdict() }
        .announcesResult(spoken, run: attempt)
    }

    private var spoken: String? {
        if let failure { return failure.message }
        guard let verdict else { return nil }
        return (verdict.ok ? lang.t("Correct. ", "Correto. ") : "") + verdict.message(for: exercise, lang)
    }

    private var markID: String { exercise.id + "/verdict" }

    /// The scroll target: the notice and some room below, so it doesn't stop flush with the bottom
    /// of the window.
    private var mark: some View {
        Color.clear
            .id(markID)
            .padding(.bottom, -16)
            .accessibilityHidden(true)
    }

    /// With the card at the bottom of the window, the notice is born out of view.
    private func showVerdict() {
        guard let pageScroll else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(50)) // the new notice doesn't have a place yet
            pageScroll.reveal(markID)
        }
    }
}

/// Difficulty from 1 to 3 as dots.
private struct LevelDots: View {
    @Environment(\.appLanguage) private var lang
    let level: Int
    var color: Color = Theme.accent

    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...3, id: \.self) { k in
                if k <= level {
                    Circle().fill(color).frame(width: 6, height: 6)
                } else {
                    Circle().strokeBorder(Theme.tertiary, lineWidth: 1).frame(width: 6, height: 6)
                }
            }
        }
        .help(lang.t("Difficulty \(level) of 3", "Dificuldade \(level) de 3"))
        .accessibilityElement()
        .accessibilityLabel(lang.t("Difficulty \(level) of 3", "Dificuldade \(level) de 3"))
    }
}
