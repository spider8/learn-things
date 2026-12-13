import AppKit
import LearnCore
import LearnUI
import SwiftUI
import RustCore

/// Um exercício: o editor em cima e, embaixo, os testes ou os erros do compilador. O enunciado
/// e as dicas ficam no painel da direita.
struct ExerciseView: View {
    @Environment(AppModel.self) private var app
    @Bindable var session: ExerciseSession
    @State private var revealLine: LineReveal?
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(spacing: 0) {
            ExerciseHeader(session: session)
            Divider().overlay(Theme.hairline)
            if session.exercise.kind == .predict {
                // O programa não muda, então ocupa só a altura das suas linhas: o espaço que sobra
                // vai para as respostas, a explicação e a saída do rustc.
                VStack(spacing: 0) {
                    CodeEditor(text: .constant(session.exercise.starter), marks: predictionMarks,
                               revealLine: revealLine, editable: false) { session.runTests() }
                        .frame(height: programHeight)
                        .background(Theme.panel)
                    Divider()
                    PredictPanel(session: session) { revealLine = LineReveal(line: $0) }
                        .frame(maxHeight: .infinity)
                }
            } else {
                VSplitView {
                    CodeEditor(text: $session.code, marks: session.marks, revealLine: revealLine) { session.runTests() }
                        .frame(minHeight: 160, idealHeight: 380)
                        .background(Theme.panel)
                    Group {
                        if app.toolchainState == .missing {
                            ToolchainMissing()
                        } else {
                            TestPanel(session: session) { revealLine = LineReveal(line: $0) }
                        }
                    }
                    .frame(minHeight: 220, idealHeight: 320)
                }
            }
        }
        .toolbar { actions }
        .focusedSceneValue(\.exerciseMenu, session.menu)
        .onChange(of: session.resultText) { _, text in
            if let text { AccessibilityNotification.Announcement(text).post() }
        }
        .confirmationDialog(app.t("See the solution before you finish?", "Ver a solução antes de terminar?"),
                            isPresented: $session.confirmingSolution) {
            Button(app.t("See the Solution", "Ver a solução")) { session.openSolution() }
            Button(app.t("Keep Trying", "Continuar tentando"), role: .cancel) {}
        } message: {
            Text(app.t("It will still be here later. A hint, or the compiler's message read carefully, is usually enough.",
                       "Ela continua aqui depois. Uma dica, ou a mensagem do compilador lida com calma, costuma bastar."))
        }
        .confirmationDialog(app.t("Restore the starter code?", "Restaurar o código inicial?"), isPresented: $session.confirmingReset) {
            Button(app.t("Restore", "Restaurar"), role: .destructive) { session.resetToStarter() }
            Button(app.t("Cancel", "Cancelar"), role: .cancel) {}
        } message: {
            Text(app.t("Your code is replaced by the code the exercise started with.", "O seu código dá lugar ao do começo do exercício."))
        }
        .sheet(isPresented: $session.showingSolution) {
            SolutionSheet(session: session)
        }
    }

    private var programHeight: CGFloat {
        let lines = session.exercise.starter.split(separator: "\n", omittingEmptySubsequences: false).count
        return min(CGFloat(lines) * 13 * scale * 1.25 + 24, 320)
    }

    /// Depois da resposta, os erros do rustc marcados no programa.
    private var predictionMarks: [LineMark] {
        guard let outcome = session.revealed else { return [] }
        let file = session.exercise.fileName
        var marks = outcome.errors.compactMap { d in d.line(in: file).map { LineMark(line: $0, message: d.message, severity: .error) } }
        if let location = outcome.panic?.location, location.file == file {
            marks.append(LineMark(line: location.line, message: outcome.panic?.message ?? "panic", severity: .error))
        }
        return marks
    }

    // Os atalhos ficam no menu Exercício (ExerciseSession.menu), que chama as mesmas ações.
    @ToolbarContentBuilder
    private var actions: some ToolbarContent {
        ToolbarSpacer(.flexible, placement: .primaryAction)
        ToolbarItemGroup(placement: .primaryAction) {
            Button { session.showPrevious() } label: {
                Label(app.t("Previous Exercise", "Exercício anterior"), systemImage: "chevron.left")
            }
            .disabled(session.previousExercise == nil)
            .help(session.previousExercise.map { app.t("Previous exercise: ", "Exercício anterior: ") + "\($0.title) (⌘[)" }
                  ?? app.t("This is the first exercise", "Este é o primeiro exercício"))
            Button { session.showNext() } label: {
                Label(app.t("Next Exercise", "Próximo exercício"), systemImage: "chevron.right")
            }
            .disabled(session.nextExercise == nil)
            .help(session.nextExercise.map { app.t("Next exercise: ", "Próximo exercício: ") + "\($0.title) (⌘])" }
                  ?? app.t("This is the last exercise", "Este é o último exercício"))
        }
        if session.exercise.kind != .predict {
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItemGroup(placement: .primaryAction) {
            Button { session.requestReset() } label: {
                Label(app.t("Restore Starter Code", "Restaurar o código inicial"), systemImage: "arrow.counterclockwise")
            }
            .disabled(!session.canReset)
            .help(app.t("Restore the starter code", "Restaurar o código inicial"))
            Button { session.requestSolution() } label: {
                Label(app.t("Show Solution", "Mostrar a solução"), systemImage: "eye")
            }
            .help(app.t("Show the reference solution", "Mostrar a solução de referência"))
        }
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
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
                .help(app.t("Answer and see what rustc does (⌘↩)", "Responder e ver o que o rustc faz (⌘↩)"))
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
                .help(app.t("Compile and run every test (⌘↩)", "Compilar e rodar todos os testes (⌘↩)"))
            }
        }
    }
}

private struct ExerciseHeader: View {
    @Environment(AppModel.self) private var app
    let session: ExerciseSession

    var body: some View {
        let exercise = session.exercise
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                LabelText(eyebrow, color: Theme.link)
                // Sem largura para o conceito inteiro, ele some em vez de virar uma letra e reticências:
                // os títulos em inglês são mais longos e chegavam a isso na janela mínima.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        title
                        Text(exercise.concept)
                            .font(.body)
                            .foregroundStyle(Theme.secondary)
                            .fixedSize()
                    }
                    title.help(exercise.concept)
                }
            }
            Spacer(minLength: 12)
            status
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private var title: some View {
        Text(session.exercise.title).font(Theme.screenTitle).foregroundStyle(Theme.text).lineLimit(1)
    }

    private var eyebrow: String {
        let all = app.course.exercises
        let n = (all.firstIndex(of: session.exercise) ?? 0) + 1
        return "\(session.exercise.kind.label(app.language)) · \(session.exercise.fileName) · " + app.t("\(n) of \(all.count)", "\(n) de \(all.count)")
    }

    @ViewBuilder private var status: some View {
        let saved = session.progress
        if session.exercise.kind == .predict {
            if session.answered == nil {
                Pill(text: saved.solved ? app.t("Solved", "Resolvido") : app.t("Not answered", "Sem resposta"), color: saved.solved ? Theme.pass : Theme.secondary,
                     symbol: saved.solved ? "checkmark" : nil)
            } else if session.answeredRight {
                Pill(text: app.t("Right", "Acertou"), color: Theme.pass, symbol: "checkmark")
            } else {
                Pill(text: app.t("Wrong", "Errou"), color: Theme.fail, symbol: "xmark")
            }
        } else if session.running {
            Pill(text: app.t("Compiling", "Compilando"), color: Theme.secondary, symbol: "circle.dotted")
        } else if session.finishedOnce, let violations = session.violations {
            Pill(text: app.t("Uses ", "Usa ") + violations[0].word, color: Theme.fail, symbol: "nosign")
        } else if session.finishedOnce, !session.compiles {
            Pill(text: app.t("Doesn't compile", "Não compila"), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
        } else if session.allPassed || (!session.finishedOnce && saved.solved) {
            Pill(text: app.t("Solved", "Resolvido"), color: Theme.pass, symbol: "checkmark")
        } else if session.finishedOnce, session.failure == nil {
            Pill(text: app.t("\(session.passedCount) of \(session.total) tests", "\(session.passedCount) de \(session.total) testes"), color: Theme.warn)
        } else if saved.total > 0 {
            Pill(text: app.t("\(saved.passed) of \(saved.total) tests", "\(saved.passed) de \(saved.total) testes"), color: Theme.warn)
        } else {
            Pill(text: session.total == 1 ? app.t("1 test", "1 teste") : app.t("\(session.total) tests", "\(session.total) testes"), color: Theme.secondary)
        }
    }
}

private struct SolutionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var app
    @Environment(\.textScale) private var scale
    let session: ExerciseSession

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                LabelText(app.t("Reference Solution", "Solução de referência"))
                Text(session.exercise.title).font(.title2.weight(.semibold)).foregroundStyle(Theme.text)
            }
            ScrollView {
                Text(CodePalette.attributed(session.exercise.solution, size: 12.5 * scale))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
            }
            .card(radius: Theme.innerRadius, fill: Theme.panel)
            .frame(height: codeHeight)
            HStack {
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(session.exercise.solution, forType: .string)
                } label: { Label(app.t("Copy", "Copiar"), systemImage: "doc.on.doc") }
                Spacer()
                Button(app.t("Close", "Fechar")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(app.t("Load in Editor", "Carregar no editor")) {
                    session.loadSolution()
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .help(app.t("Replaces your code with the solution", "Troca o seu código pela solução"))
            }
        }
        .padding(20)
        .frame(width: 680)
    }

    /// Do tamanho do código, até o ponto em que ele passa a rolar: a altura fixa de antes
    /// deixava metade da folha vazia nas soluções curtas.
    private var codeHeight: CGFloat {
        let lines = session.exercise.solution.split(separator: "\n", omittingEmptySubsequences: false).count
        return min(max(CGFloat(lines) * 12.5 * scale * 1.25 + 28, 140), 460)
    }
}

extension ExerciseSession {
    /// O menu Exercício enquanto este exercício está aberto. Numa previsão não há código para
    /// restaurar nem solução para mostrar: o ⌘↩ responde.
    var menu: ExerciseMenu {
        let lang = app.language
        let predicts = exercise.kind == .predict
        return ExerciseMenu(title: lang.t("Exercise", "Exercício"), items: [
            .init(predicts ? lang.t("Answer", "Responder") : lang.t("Run Tests", "Testar"), shortcut: .run) { self.runTests() },
            .init(lang.t("Restore Starter Code…", "Restaurar o código inicial…"), enabled: canReset && !predicts, startsGroup: true) { self.requestReset() },
            .init(lang.t("Show Solution", "Mostrar a solução"), enabled: !predicts) { self.requestSolution() },
            .init(lang.t("Read the Chapter", "Ler o capítulo")) { self.showChapter() },
            .init(lang.t("Previous Exercise", "Exercício anterior"), shortcut: .previous, enabled: previousExercise != nil, startsGroup: true) { self.showPrevious() },
            .init(lang.t("Next Exercise", "Próximo exercício"), shortcut: .next, enabled: nextExercise != nil) { self.showNext() },
        ])
    }
}

extension Playground {
    var menu: ExerciseMenu {
        ExerciseMenu(title: language.t("Playground", "Rascunho"), items: [
            .init(language.t("Run", "Executar"), shortcut: .run) { self.run() },
            .init(language.t("Run Tests", "Rodar testes"), shortcut: KeyboardShortcut(.return, modifiers: [.command, .shift])) { self.runTests() },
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
