import LearnCore
import LearnUI
import SwiftUI
import RustCore

/// Os testes do exercício: o resultado da rodada numa faixa em cima, a lista à esquerda e o
/// teste escolhido à direita. Quando o arquivo não compila, o lugar todo é dos erros.
struct TestPanel: View {
    @Environment(\.appLanguage) private var lang
    let session: ExerciseSession
    let onReveal: (Int) -> Void

    var body: some View {
        VStack(spacing: 0) {
            RunSummary(session: session)
            Divider().overlay(Theme.hairline)
            if let violations = session.violations {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(lang.t("The file was not even compiled: this exercise asks you to reach the same result without what is listed below. Comments and quoted strings don't count.",
                                    "O arquivo nem foi compilado: este exercício pede para chegar ao mesmo resultado sem o que está abaixo. Comentários e textos entre aspas não contam."))
                            .font(.callout)
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        ForEach(violations, id: \.self) { violation in
                            Notice(symbol: "nosign", color: Theme.fail, title: lang.t("Line \(violation.line) uses \(violation.word)", "A linha \(violation.line) usa \(violation.word)")) {
                                VStack(alignment: .leading, spacing: 6) {
                                    MarkdownText(text: violation.reason, size: 13)
                                    Button(lang.t("Go to Line \(violation.line)", "Ir para a linha \(violation.line)")) { onReveal(violation.line) }
                                        .buttonStyle(.link)
                                        .font(.callout)
                                }
                            }
                        }
                    }
                    .padding(14)
                }
            } else if let errors = session.compileErrors {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(lang.t("The compiler rejected the file, so the tests did not run. Start with the first error: the ones after it are often a consequence of it.",
                                    "O compilador recusou o arquivo, e os testes não rodaram. Comece pelo primeiro erro: os seguintes costumam ser consequência dele."))
                            .font(.callout)
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        DiagnosticList(diagnostics: errors, file: session.exercise.fileName, onReveal: onReveal)
                    }
                    .padding(14)
                }
            } else {
                HStack(spacing: 0) {
                    TestList(session: session)
                        .frame(width: 270)
                    Divider().overlay(Theme.hairline)
                    detail
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }

    @ViewBuilder private var detail: some View {
        if let failure = session.failure {
            Notice(symbol: "bolt.horizontal.circle", color: Theme.fail, title: lang.t("The app could not run the tests.", "O app não conseguiu rodar os testes.")) {
                Text(failure).font(.callout.monospaced()).textSelection(.enabled)
            }
            .padding(14)
        } else {
            switch session.selection {
            case .warnings:
                ScrollView {
                    DiagnosticList(diagnostics: session.warnings, file: session.exercise.fileName, onReveal: onReveal)
                        .padding(14)
                }
            case .test(let index):
                if let run = session.result(index) {
                    TestDetail(session: session, run: run, onReveal: onReveal).id(run.index)
                } else {
                    EmptyState(symbol: "circle.dashed", title: session.exercise.testCases[index].title,
                               text: lang.t("This test hasn't run yet. Use Run Tests (⌘↩).", "Este teste ainda não rodou. Use Testar (⌘↩)."))
                }
            case nil:
                EmptyState(symbol: "play.circle", title: lang.t("Run the tests", "Rode os testes"),
                           text: lang.t("Use Run Tests (⌘↩). rustc compiles your file together with the tests; if it doesn't compile, the errors show up down here.",
                                        "Use Testar (⌘↩). O rustc compila o seu arquivo junto com os testes; se não compilar, os erros aparecem aqui embaixo."))
            }
        }
    }
}

/// O resultado da última rodada. Fica numa faixa acima da lista, e não flutuando sobre ela,
/// para nunca cobrir os últimos testes.
private struct RunSummary: View {
    @Environment(\.appLanguage) private var lang
    let session: ExerciseSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 12) {
            status
            Spacer(minLength: 8)
            if session.allPassed {
                HStack(spacing: 8) {
                    Button { session.requestSolution() } label: { Label(lang.t("Compare", "Comparar"), systemImage: "eye") }
                        .help(lang.t("Compare with the reference solution", "Comparar com a solução de referência"))
                    if let next = session.nextExercise {
                        Button { session.showNext() } label: { Label(lang.t("Next Exercise", "Próximo exercício"), systemImage: "arrow.right") }
                            .buttonStyle(.borderedProminent)
                            .help(lang.t("Open \(next.title) (⌘])", "Abrir \(next.title) (⌘])"))
                    }
                }
                .transition(.opacity)
            }
        }
        .font(.body)
        .padding(.horizontal, 14)
        .frame(minHeight: 46)
        .background(session.allPassed ? Theme.pass.opacity(0.1) : .clear)
        .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: session.allPassed)
    }

    @ViewBuilder private var status: some View {
        if session.running {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(lang.t("Compiling and testing…", "Compilando e testando…")).foregroundStyle(Theme.secondary)
            }
        } else if session.allPassed, let text = session.resultText {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.title3)
                    .foregroundStyle(Theme.pass)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(text).fontWeight(.semibold).foregroundStyle(Theme.text)
                    Text(session.app.course.successMessage(after: session.exercise, solvedCount: session.app.solvedCount))
                        .font(.callout)
                        .foregroundStyle(Theme.secondary)
                }
            }
            .accessibilityElement(children: .combine)
        } else if let text = session.resultText {
            HStack(spacing: 8) {
                if !session.compiles || session.violations != nil || session.failure != nil {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.fail).accessibilityHidden(true)
                } else {
                    ProgressView(value: Double(session.passedCount), total: Double(max(session.total, 1)))
                        .tint(Theme.warn)
                        .frame(width: 80)
                        .accessibilityHidden(true)
                }
                Text(text).foregroundStyle(Theme.text).contentTransition(.numericText())
            }
        } else {
            Text(session.total == 1 ? lang.t("1 test, not run yet.", "1 teste, ainda sem rodar.")
                 : lang.t("\(session.total) tests, not run yet.", "\(session.total) testes, ainda sem rodar."))
                .foregroundStyle(Theme.secondary)
        }
    }
}

private struct TestList: View {
    @Environment(\.appLanguage) private var lang
    @Bindable var session: ExerciseSession

    var body: some View {
        List(selection: $session.selection) {
            ForEach(Array(session.exercise.testCases.enumerated()), id: \.offset) { i, test in
                TestRow(name: test.title, outcome: session.result(i)?.outcome, dimmed: session.running)
                    .tag(ExerciseSession.TestSelection.test(i))
            }
            if !session.warnings.isEmpty {
                Label {
                    Text(session.warnings.count == 1 ? lang.t("1 compiler warning", "1 aviso do compilador")
                         : lang.t("\(session.warnings.count) compiler warnings", "\(session.warnings.count) avisos do compilador"))
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.warn)
                }
                .tag(ExerciseSession.TestSelection.warnings)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .accessibilityLabel(lang.t("Tests", "Testes"))
    }
}

private struct TestRow: View {
    @Environment(\.appLanguage) private var lang
    let name: String
    let outcome: TestResult.Outcome?
    let dimmed: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            symbol.frame(width: 14)
            Text(name).font(.body).lineLimit(2)
            Spacer(minLength: 0)
        }
        .opacity(dimmed ? 0.55 : 1)
        .padding(.vertical, 2)
        .help(name)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name), \(state)")
    }

    private var state: String {
        switch outcome {
        case .passed: lang.t("passed", "passou")
        case .failed: lang.t("failed", "falhou")
        case .timedOut: lang.t("timed out", "passou do tempo")
        case nil: lang.t("not run", "não rodou")
        }
    }

    @ViewBuilder private var symbol: some View {
        switch outcome {
        case .passed: Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.pass)
        case .failed: Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.fail)
        case .timedOut: Image(systemName: "hourglass.circle.fill").foregroundStyle(Theme.warn)
        case nil: Image(systemName: "circle.dashed").foregroundStyle(Theme.tertiary)
        }
    }
}

/// O teste escolhido: o que se esperava e o que veio, onde quebrou e o que o código imprimiu.
private struct TestDetail: View {
    @Environment(\.appLanguage) private var lang
    let session: ExerciseSession
    let run: TestResult
    let onReveal: (Int) -> Void
    @Environment(\.textScale) private var scale

    private var size: CGFloat { 12.5 * scale }

    private var title: some View {
        Text(run.test.title).font(.title3.weight(.semibold)).foregroundStyle(Theme.text)
    }

    private var function: some View {
        Text("fn \(run.test.function)")
            .font(.callout.monospaced())
            .foregroundStyle(Theme.secondary)
            .lineLimit(1)
            .truncationMode(.middle)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // Lado a lado quando cabe; numa janela estreita o nome da função desce, em vez de
                // espremer o título em quatro linhas.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        title.fixedSize()
                        Spacer(minLength: 8)
                        function.fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        title
                        function
                    }
                }
                switch run.outcome {
                case .passed:
                    Label(lang.t("Passed.", "Passou."), systemImage: "checkmark.circle.fill").foregroundStyle(Theme.pass)
                case .timedOut:
                    Notice(symbol: "hourglass", color: Theme.warn,
                           title: lang.t("Took longer than \(RustRunner.testTimeLimit.components.seconds) s and was stopped.",
                                         "Passou de \(RustRunner.testTimeLimit.components.seconds) s e foi interrompido.")) {
                        MarkdownText(text: lang.t("Probably an endless loop: check the stopping condition of your `loop`, `while` and `for`.",
                                                "Provável laço sem fim: confira a condição de parada dos seus `loop`, `while` e `for`."), size: 13)
                    }
                case .failed:
                    failure
                }
                if !run.output.isEmpty { printed }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private var failure: some View {
        if run.left != nil || run.right != nil {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    LabelText(lang.t("expected", "esperado"))
                    value(run.right ?? "", color: Theme.pass)
                }
                GridRow {
                    LabelText(lang.t("actual", "obtido"))
                    value(run.left ?? "", color: Theme.fail)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: Theme.innerRadius)
        }
        if let message = run.message, !message.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    LabelText("panic", color: Theme.fail)
                    if let location = run.location {
                        Text("\(location.file):\(location.line)")
                            .font(.callout.monospaced())
                            .foregroundStyle(Theme.secondary)
                    }
                    Spacer(minLength: 0)
                    if let location = run.location, location.file == session.exercise.fileName {
                        Button(lang.t("Go to Line \(location.line)", "Ir para a linha \(location.line)")) { onReveal(location.line) }
                            .buttonStyle(.link)
                            .font(.callout)
                    }
                }
                Text(message)
                    .font(.system(size: size, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if let location = run.location, location.file == session.exercise.testModule + ".rs" {
                    Text(lang.t("The failing test is in tests.rs, line \(location.line); the defect is in your code.",
                                "O teste que falhou está em testes.rs, linha \(location.line); o defeito está no seu código."))
                        .font(.callout)
                        .foregroundStyle(Theme.secondary)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: Theme.innerRadius, fill: Theme.fail.opacity(0.07))
        }
    }

    private var printed: some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText("println!")
            Text(run.output)
                .font(.system(size: size, design: .monospaced))
                .foregroundStyle(Theme.secondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: Theme.innerRadius)
    }

    private func value(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: size, design: .monospaced))
            .foregroundStyle(color)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Um aviso com ícone e título, para quando não há resultado de teste para mostrar.
struct Notice<Content: View>: View {
    let symbol: String
    let color: Color
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(Theme.text)
                content
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .card(radius: Theme.innerRadius, fill: color.opacity(0.08))
        .frame(maxHeight: .infinity, alignment: .top)
    }
}
