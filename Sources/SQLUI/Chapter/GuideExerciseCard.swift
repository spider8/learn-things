import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// Um exercício do guia: enunciado, editor com o rascunho salvo, Executar, Verificar, dicas e
/// solução. Executar roda na loja e desfaz ao final, ou numa cópia dela quando o script precisa gravar de
/// verdade; Verificar corrige sempre numa cópia.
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

    /// A revisão do dia refazendo este exercício: o código e as dicas ficam nela.
    private var review: GuideReview? {
        app.guideReview.flatMap { $0.run.item == exercise.id ? $0 : nil }
    }

    /// O salvo, ou o da revisão em andamento.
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

    /// Com letra grande e o selo, o que sobrava para o título apertava o número e quebrava o selo no meio da
    /// palavra: aí o título desce para a linha dele.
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

    /// Na coluna estreita os botões vão em duas linhas, com o rótulo inteiro.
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
            // O lugar do indicador fica guardado, para os botões não mudarem de linha ao rodar.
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
                        // O veredito e a saída eram do código anterior; a solução continua aberta.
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

    /// Uma resposta em texto num exercício aberto: rodá-la só daria erro de sintaxe.
    private var isProse: Bool { exercise.check == .none && !SQLText.looksLikeSQL(code) }

    private func execute() {
        guard last.busy == nil, app.db.isReady, !isProse else { return }
        let source = code
        let nests = exercise.check != .error && !exercise.controlsTransaction
        let statements = SQLText.split(source)
        // O que o app não consegue desfazer roda na cópia dos corretores, como foi escrito.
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
                if !run.unmetModes.isEmpty { run = try await app.db.runAsWritten(ticket, source, searchPath: path) }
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

    /// Mostra a saída e marca no editor a linha do erro, quando ele cai no código do aluno (o
    /// corretor roda a verificação depois dele).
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

/// O que aparece embaixo dos botões. O veredito vem primeiro: abaixo do resultado, uma tabela de 34
/// linhas o tirava da tela, e quem errava não via aviso nenhum.
struct GuideExerciseOutcome<Hints: View>: View {
    @Environment(\.pageScroll) private var pageScroll
    let exercise: GuideExercise
    let verdict: GuideVerdict?
    let failure: PGError?
    let output: ScriptRun?
    /// Quantas vezes o aluno verificou: a cada uma, o aviso é trazido à vista.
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
                // Só a correção sabe se o erro é o pedido: o mesmo código pode vir de outro comando.
                RunOutputView(run: output, expectError: exercise.check == .error && verdict?.ok == true ? exercise.expectError : nil,
                              tail: verdict?.tail, inCase: verdict?.inCase == true, caseChangesRows: verdict?.caseChangesRows == true, inExercise: true,
                              errorShown: verdict?.ok == false)
            }
        }
        .onChange(of: attempt) { showVerdict() }
    }

    private var markID: String { exercise.id + "/verdict" }

    /// O alvo da rolagem: o aviso e uma folga embaixo, para ele não parar rente ao pé da janela.
    private var mark: some View {
        Color.clear
            .id(markID)
            .padding(.bottom, -16)
            .accessibilityHidden(true)
    }

    /// Com o cartão no pé da janela, o aviso nasce fora da vista.
    private func showVerdict() {
        guard let pageScroll else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(50)) // o aviso novo ainda não tem lugar
            pageScroll.reveal(markID)
        }
    }
}

/// Dificuldade de 1 a 3 em bolinhas.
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
