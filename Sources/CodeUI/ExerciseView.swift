import AppKit
import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// Um exercício: o editor em cima e, embaixo, os testes ou os erros do compilador. O enunciado
/// e as dicas ficam no painel da direita.
struct ExerciseView: View {
    @Environment(CourseModel.self) private var app
    @Bindable var session: ExerciseSession
    @Binding var showInspector: Bool
    @State private var revealLine: LineReveal?
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane

    var body: some View {
        VStack(spacing: 0) {
            ExerciseHeader(session: session)
            Divider().overlay(Theme.hairline)
            if let run = session.reviewing {
                ReviewBanner(run: run) { session.endReview() }
                Divider().overlay(Theme.hairline)
            }
            if !showInspector {
                PromptBanner(summary: session.exercise.summary) {
                    showInspector = true
                }
                Divider().overlay(Theme.hairline)
            }
            if session.exercise.kind == .predict {
                // O programa e as respostas ficam lado a lado assim que a maior linha dele couber em
                // pouco menos da metade; empilhados, o programa tem a altura das linhas.
                AdaptiveSplit(sideBySideFrom: max(1000, programWidth / 0.46),
                              stacked: .init(0.64, ideal: height(lines: lines(of: session.exercise.starter)), minFirst: 150, minSecond: 210),
                              sideBySide: .init(0.46, minFirst: 360, minSecond: 480)) {
                    CodeEditor(text: .constant(session.exercise.starter), language: EditorLanguage(app.engine), palette: CodePalette.editor,
                               marks: predictionMarks, revealLine: revealLine, editable: false, name: session.exercise.fileName) { session.runTests() }
                        .background(Theme.panel)
                } second: {
                    PredictPanel(session: session) { revealLine = LineReveal(line: $0) }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                // Empilhado, o editor tem a altura do exercício, com folga para escrever, e os testes
                // ficam com o resto.
                let written = max(lines(of: session.exercise.starter), lines(of: session.exercise.solution))
                AdaptiveSplit(stacked: .init(0.56, ideal: height(lines: written + 3), minFirst: 160, minSecond: 190)) {
                    CodeEditor(text: $session.code, language: EditorLanguage(app.engine), palette: CodePalette.editor,
                               marks: session.marks, revealLine: revealLine, name: session.exercise.fileName) { session.runTests() }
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
        .focusedSceneValue(\.exerciseMenu, session.menu)
        .onChange(of: session.resultText) { _, text in
            if let text { AccessibilityNotification.Announcement(text.replacingOccurrences(of: "`", with: "")).post() }
        }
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

    /// A altura do editor com tantas linhas.
    private func height(lines: Int) -> CGFloat { CGFloat(lines) * 13 * scale * 1.28 + 28 }

    /// A largura da maior linha do programa no editor, com a margem dos números, na escala 1.
    private var programWidth: CGFloat {
        let longest = session.exercise.starter.split(separator: "\n").map(\.count).max() ?? 0
        return CGFloat(longest) * 13 * 0.62 + 64
    }

    /// Depois da resposta, os erros e o pânico marcados no programa.
    private var predictionMarks: [LineMark] {
        guard let outcome = session.revealed else { return [] }
        let file = session.exercise.fileName
        var marks = outcome.errors.compactMap { d in d.line(in: file).map { LineMark(line: $0, message: d.message, severity: .error) } }
        if let location = outcome.panic?.location, location.file == file {
            marks.append(LineMark(line: location.line, message: outcome.panic?.message ?? app.t("panic", "pânico"), severity: .error))
        }
        return marks
    }

    // As setas anterior/próximo ficam na área `.navigation` do CourseHost para manter no máximo
    // 3 grupos de controles na barra (navegação, ações secundárias + ação principal, painel).
    //
    // Onde não cabe tudo, a barra manda para o menu de sobra (») o que tem menos prioridade: o caminho
    // e estas ações, que o menu Exercício também tem, e nunca o Testar.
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
                .disabled(app.runner == nil)
                .accessibilityLabel(app.t("Run Tests", "Testar"))
                .help(app.missingTool ?? app.spec.runTestsHelp(app.language) + " (⌘↩)")
                .id(app.missingTool)
            }
        }
    }

    /// Desligado, o botão diz o que falta. A barra só lê a dica de novo quando o `id` muda.
    private var answerHelp: String {
        if session.answered != nil {
            return app.t("You have already answered. Answer Again clears your answer.", "Você já respondeu. O Responder de novo apaga a sua resposta.")
        }
        if session.choice == nil { return app.t("Pick an answer first", "Escolha uma resposta primeiro") }
        return app.t("Answer and see what \(app.spec.tool) does (⌘↩)", "Responder e ver o que o \(app.spec.tool) faz (⌘↩)")
    }
}

/// Faixa discreta no topo do exercício quando o painel da direita está fechado, para o aluno
/// nunca ficar sem o enunciado nem o atalho de reabrir o painel.
private struct PromptBanner: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    @State private var expanded = false
    @State private var textHeight: CGFloat = 0
    let summary: String
    let onShowInspector: () -> Void

    private var full: some View {
        MarkdownText(text: summary, size: 13)
            .frame(maxWidth: Theme.wideWidth * scale, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Com altura de sobra na tela, o enunciado inteiro aparece sem pedir.
    private var fits: Bool { textHeight > 0 && textHeight <= pane.height(0.25, atLeast: 60) }

    /// O primeiro parágrafo. Um que termina em dois-pontos anuncia o que vem depois: se é um bloco
    /// curto, ele aparece junto; senão, as reticências dizem que há mais.
    private var preview: (text: String, block: String?) {
        let paragraph = (summary.components(separatedBy: "\n\n").first ?? summary)
        let text = paragraph.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.hasSuffix(":") else { return (text, nil) }
        let rest = summary.dropFirst(paragraph.count).trimmingCharacters(in: .newlines).components(separatedBy: "\n")
        if rest.first?.hasPrefix("```") == true, let end = rest.dropFirst().firstIndex(where: { $0.hasPrefix("```") }), end <= 7 {
            return (text, rest[...end].joined(separator: "\n"))
        }
        return (text + " …", nil)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                LabelText(app.t("Prompt", "Enunciado"), color: app.spec.id.accessibleColor)
                Spacer(minLength: 8)
                if !fits {
                    Button {
                        expanded.toggle()
                    } label: {
                        Text(expanded ? app.t("Less", "Recolher") : app.t("Read all", "Ler tudo"))
                            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35, weight: .medium))
                    }
                    .buttonStyle(.link)
                }
                Button(action: onShowInspector) {
                    Label(app.t("Show Inspector", "Mostrar enunciado"), systemImage: "sidebar.right")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(app.t("Open the right panel with the full prompt and hints (⌥⌘0)",
                            "Abrir o painel da direita com o enunciado completo e as dicas (⌥⌘0)"))
            }
            if expanded || fits {
                ScrollView { full }
                    .scrollBounceBehavior(.basedOnSize)
                    .verticalScrollFade()
                    // Só um teto: a altura mínima da janela não depende dele.
                    .frame(maxHeight: min(textHeight, pane.height(0.35, atLeast: 160)))
            } else {
                let preview = preview
                Text(MarkdownText.attributed(preview.text, size: max(13 * min(scale, 1.45), Theme.minimumSize)))
                    .foregroundStyle(Theme.prose)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if let block = preview.block { MarkdownText(text: block, size: 13) }
            }
        }
        .background(alignment: .top) {
            full.fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { textHeight = $0 }
                .hidden()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fill)
        .motionSafeAnimation(.easeInOut(duration: 0.18), value: expanded)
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
                // Sem largura para o conceito inteiro, ele some em vez de virar uma letra e reticências:
                // os títulos em inglês são mais longos e chegavam a isso na janela mínima.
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
        Text(session.exercise.title).font(Theme.screenTitle(scale)).foregroundStyle(Theme.text).lineLimit(1)
    }

    /// O tipo e a posição aparecem sempre inteiros; quem encurta é o nome do arquivo, que some quando
    /// não sobra largura para reconhecê-lo: com a letra grande ele virava um risco entre dois pontos.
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
            Pill(markdown: (violations[0].line == nil ? app.t("Missing ", "Falta ") : app.t("Uses ", "Usa ")) + violations[0].word.ruleMarkdown,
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
    /// O tamanho da tela do exercício atrás da folha.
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

    /// Do tamanho do código, até onde a tela atrás da folha deixa: aí as linhas quebram e ele rola.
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
    /// O menu Exercício enquanto este exercício está aberto. Numa previsão não há código para
    /// restaurar nem solução para mostrar: o ⌘↩ responde.
    var menu: MenuContent {
        let lang = app.language
        let predicts = exercise.kind == .predict
        return MenuContent(title: lang.t("Exercise", "Exercício"), items: [
            .init(predicts ? lang.t("Answer", "Responder") : lang.t("Run Tests", "Testar"), shortcut: .run) { self.runTests() },
            .init(lang.t("Restore Starter Code…", "Restaurar o código inicial…"), enabled: canReset && !predicts, startsGroup: true) { self.requestReset() },
            .init(lang.t("Show Solution", "Mostrar a solução"), enabled: !predicts) { self.requestSolution() },
            .init(lang.t("Open in Playground", "Abrir no Rascunho"), enabled: opensInPlayground) { self.requestPlayground() },
            .init(fromGuide ? lang.t("Read the Guide", "Ler o guia") : lang.t("Read the Chapter", "Ler o capítulo")) { self.showChapter() },
            .init(lang.t("Previous Exercise", "Exercício anterior"), shortcut: .previous, enabled: previousExercise != nil, startsGroup: true) { self.showPrevious() },
            .init(lang.t("Next Exercise", "Próximo exercício"), shortcut: .next, enabled: nextExercise != nil) { self.showNext() },
        ])
    }
}

extension Exercise.Kind {
    /// O ícone do tipo, na barra lateral e nos links dos capítulos.
    var symbol: String {
        switch self {
        case .fix: "wrench.adjustable"
        case .write: "chevron.left.forwardslash.chevron.right"
        case .predict: "questionmark.bubble"
        case .refactor: "arrow.triangle.2.circlepath"
        }
    }
}
