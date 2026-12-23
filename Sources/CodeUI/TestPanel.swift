import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// Os testes do exercício: o resultado da rodada numa faixa em cima, a lista à esquerda e o
/// teste escolhido à direita. Quando o arquivo não compila, o lugar todo é dos erros.
struct TestPanel: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var panelWidth: CGFloat = 600
    let session: ExerciseSession
    let onReveal: (Int) -> Void

    private var listWidth: CGFloat {
        min(360, max(240, panelWidth * 0.30))
    }

    var body: some View {
        VStack(spacing: 0) {
            RunSummary(session: session)
            Divider().overlay(Theme.hairline)
            if let violations = session.violations {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(violations.contains { $0.line == nil }
                            ? lang.t("The tests pass, but the code is missing something this exercise asks you to use. Comments and quoted strings don't count.",
                                     "Os testes passam, mas falta no código algo que este exercício pede para usar. Comentários e textos entre aspas não contam.")
                            : session.app.spec.notEvenRun(lang) + lang.t(
                                ": this exercise asks you to reach the same result without what is listed below. Comments and quoted strings don't count.",
                                ": este exercício pede para chegar ao mesmo resultado sem o que está abaixo. Comentários e textos entre aspas não contam."))
                            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        ForEach(violations, id: \.self) { violation in
                            Notice(symbol: "nosign", color: Theme.fail, title: violation.line.map { lang.t("Line \($0) uses \(violation.word)", "A linha \($0) usa \(violation.word)") }
                                       ?? lang.t("Missing \(violation.word)", "Falta \(violation.word)")) {
                                VStack(alignment: .leading, spacing: 6) {
                                    MarkdownText(text: violation.reason, size: 13)
                                    if let line = violation.line {
                                        Button(lang.t("Go to Line \(line)", "Ir para a linha \(line)")) { onReveal(line) }
                                            .buttonStyle(.link)
                                            .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                                    }
                                }
                            }
                        }
                    }
                    .padding(20)
                    .frame(maxWidth: 860, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else if session.emptyFile {
                EmptyState(symbol: "doc", title: lang.t("The file is empty.", "O arquivo está vazio."),
                           text: lang.t("Write your answer in the editor, or use Restore Starter Code in the toolbar to go back to the beginning.",
                                        "Escreva a resposta no editor, ou use Restaurar o código inicial, na barra, para voltar ao começo."))
            } else if let errors = session.compileErrors {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        let key = session.explainScope + "/compile"
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(LocalizedStringKey(session.app.spec.intro(forRejected: errors.filter { $0.level == .error })(lang)))
                                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                                .foregroundStyle(Theme.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: Theme.wideWidth, alignment: .leading)
                            Spacer(minLength: 0)
                            ExplainButton(key: key) { session.compileReport(errors) }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .fixedSize()
                        }
                        ExplanationCard(key: key).frame(maxWidth: Theme.wideWidth * scale, alignment: .leading)
                        DiagnosticList(diagnostics: errors, file: session.exercise.fileName, onReveal: onReveal)
                    }
                    .padding(20)
                    .frame(maxWidth: Theme.wideMaxWidth, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else if CompactTestPicker<ExerciseSession.TestSelection>.isNeeded(width: panelWidth, scale: scale) {
                CompactTestPicker(items: tests, selection: Bindable(session).selection)
                Divider().overlay(Theme.hairline)
                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(spacing: 0) {
                    TestList(session: session)
                        .frame(width: listWidth)
                    Divider().overlay(Theme.hairline)
                    detail
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { panelWidth = $0 }
    }

    private var tests: [CompactTestPicker<ExerciseSession.TestSelection>.Item] {
        let tests = session.exercise.tests.enumerated().map { i, test in
            let outcome = session.result(i)?.outcome
            return CompactTestPicker<ExerciseSession.TestSelection>.Item(
                id: .test(i), title: test.title, symbol: TestRow.symbolName(outcome), state: TestRow.state(outcome, lang))
        }
        guard !session.warnings.isEmpty else { return tests }
        return tests + [.init(id: .warnings, title: warningCount(session.warnings.count, lang), symbol: "exclamationmark.triangle.fill", state: "")]
    }

    @ViewBuilder private var detail: some View {
        if let failure = session.failure {
            Notice(symbol: "bolt.horizontal.circle", color: Theme.fail, title: lang.t("The app could not run the tests.", "O app não conseguiu rodar os testes.")) {
                Text(failure)
                    .font(.system(size: max(12 * scale, Theme.minimumSize), design: .monospaced))
                    .textSelection(.enabled)
            }
            .padding(20)
            .frame(maxWidth: 860, alignment: .leading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            switch session.selection {
            case .warnings:
                ScrollView {
                    DiagnosticList(diagnostics: session.warnings, file: session.exercise.fileName, onReveal: onReveal)
                        .padding(20)
                        .frame(maxWidth: Theme.wideMaxWidth, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            case .test(let index):
                if let run = session.result(index) {
                    TestDetail(session: session, run: run, onReveal: onReveal).id(run.index)
                } else if session.exercise.tests.indices.contains(index) {
                    TestPreview(session: session, test: session.exercise.tests[index]).id(index)
                }
            case nil:
                EmptyState(symbol: "play.circle", title: lang.t("Run Tests", "Testar"),
                           text: session.app.spec.testsIntro(lang))
            }
        }
    }
}

/// O resultado da última rodada. Fica numa faixa acima da lista, e não flutuando sobre ela,
/// para nunca cobrir os últimos testes.
private struct RunSummary: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let session: ExerciseSession

    var body: some View {
        ResultRow(textWidth: 240) {
            status
        } actions: {
            if session.allPassed {
                Button { session.requestSolution() } label: { Label(lang.t("Compare", "Comparar"), systemImage: "eye") }
                    .help(lang.t("Compare with the reference solution", "Comparar com a solução de referência"))
                if let next = session.nextReading {
                    Button { session.app.route = .chapter(next.id) } label: { Label(lang.t("Next Chapter", "Próximo capítulo"), systemImage: "book") }
                        .buttonStyle(.borderedProminent)
                        .help(lang.t("Read \(next.title)", "Ler \(next.title)"))
                } else if let next = session.nextExercise {
                    Button { session.showNext() } label: { Label(lang.t("Next Exercise", "Próximo exercício"), systemImage: "arrow.right") }
                        .buttonStyle(.borderedProminent)
                        .help(lang.t("Open \(next.title) (⌘])", "Abrir \(next.title) (⌘])"))
                }
            }
        }
        .font(Theme.scaled(13, scale: scale, maxFactor: 1.45))
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .frame(minHeight: 46)
        .background(session.allPassed ? Theme.pass.opacity(0.1) : .clear)
        .motionSafeAnimation(.smooth(duration: 0.25), value: session.allPassed)
    }

    @ViewBuilder private var status: some View {
        if session.running {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(session.app.spec.testingProgress(lang)).foregroundStyle(Theme.secondary)
            }
        } else if session.allPassed, let text = session.resultText {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                    .font(Theme.scaled(16, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.pass)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(text).fontWeight(.semibold).foregroundStyle(Theme.text)
                    Text(session.successText)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                }
            }
            .accessibilityElement(children: .combine)
        } else if let text = session.resultText {
            HStack(spacing: 8) {
                if !session.compiles || session.emptyFile || session.violations != nil || session.failure != nil {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.fail).accessibilityHidden(true)
                } else {
                    ZeroSafeProgressBar(value: Double(session.passedCount), total: Double(max(session.total, 1)), tint: Theme.warn)
                        .frame(width: 80)
                        .accessibilityHidden(true)
                }
                Text(text).foregroundStyle(Theme.text).monospacedDigit().contentTransition(.numericText())
            }
        } else {
            Text(session.total == 1 ? lang.t("1 test, not run yet.", "1 teste, ainda sem rodar.")
                 : lang.t("\(session.total) tests, not run yet.", "\(session.total) testes, ainda sem rodar."))
                .foregroundStyle(Theme.secondary)
                .monospacedDigit()
        }
    }
}

private func warningCount(_ count: Int, _ lang: AppLanguage) -> String {
    count == 1 ? lang.t("1 warning", "1 aviso") : lang.t("\(count) warnings", "\(count) avisos")
}

private struct TestList: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Bindable var session: ExerciseSession

    var body: some View {
        List(selection: $session.selection) {
            ForEach(Array(session.exercise.tests.enumerated()), id: \.offset) { i, test in
                TestRow(name: test.title, outcome: session.result(i)?.outcome, dimmed: session.running)
                    .tag(ExerciseSession.TestSelection.test(i))
            }
            if !session.warnings.isEmpty {
                Label {
                    Text(warningCount(session.warnings.count, lang))
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.45))
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.warn)
                }
                .padding(.leading, 6)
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
    @Environment(\.textScale) private var scale
    let name: String
    let outcome: TestResult.Outcome?
    let dimmed: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            symbol.frame(width: 15)
            Text(name)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.45))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .opacity(dimmed ? 0.55 : 1)
        .padding(.leading, 6)
        .padding(.vertical, 3)
        .help(name)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name), \(Self.state(outcome, lang))")
    }

    static func state(_ outcome: TestResult.Outcome?, _ lang: AppLanguage) -> String {
        switch outcome {
        case .passed: lang.t("passed", "passou")
        case .failed: lang.t("failed", "falhou")
        case .timedOut: lang.t("timed out", "passou do tempo")
        case .printedTooMuch: lang.t("printed too much", "imprimiu demais")
        case nil: lang.t("not run", "não rodou")
        }
    }

    static func symbolName(_ outcome: TestResult.Outcome?) -> String {
        switch outcome {
        case .passed: "checkmark.circle.fill"
        case .failed: "xmark.circle.fill"
        case .timedOut: "hourglass.circle.fill"
        case .printedTooMuch: "exclamationmark.circle.fill"
        case nil: "circle.dashed"
        }
    }

    private var symbol: some View {
        let color = switch outcome {
        case .passed: Theme.pass
        case .failed: Theme.fail
        case .timedOut, .printedTooMuch: Theme.warn
        case nil: Theme.secondary
        }
        return Image(systemName: Self.symbolName(outcome)).foregroundStyle(color)
    }
}

/// O teste escolhido: o que se esperava e o que veio, onde quebrou e o que o código imprimiu.
private struct TestDetail: View {
    @Environment(\.appLanguage) private var lang
    let session: ExerciseSession
    let run: TestResult
    let onReveal: (Int) -> Void
    @Environment(\.textScale) private var scale

    private var size: CGFloat { max(12.5 * scale, Theme.minimumSize) }
    private var spec: CourseSpec { session.app.spec }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                TestHeading(test: run.test, file: session.exercise.fileName, spec: spec)
                switch run.outcome {
                case .passed:
                    Label(lang.t("Passed.", "Passou."), systemImage: "checkmark.circle.fill")
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
                        .foregroundStyle(Theme.pass)
                case .timedOut:
                    Notice(symbol: "hourglass", color: Theme.warn,
                           title: lang.t("Took longer than \(limit) s and was stopped.", "Passou de \(limit) s e foi interrompido.")) {
                        MarkdownText(text: spec.testTimeoutHint(lang), size: 13)
                    }
                case .printedTooMuch:
                    Notice(symbol: "scissors", color: Theme.warn,
                           title: lang.t("The \(spec.program(.en)) was stopped because it printed too much.",
                                         "O \(spec.program(.pt)) foi interrompido porque imprimiu demais.")) {
                        MarkdownText(text: lang.t("Probably a loop that never ends: check the condition that should stop it. Below is how the output starts.",
                                                  "Provavelmente um laço que não termina: confira a condição que devia fazê-lo parar. Abaixo, como a saída começa."), size: 13)
                    }
                case .failed:
                    failure
                }
                if !run.passed, run.failure == nil {
                    let key = session.explainScope + "/test\(run.index)"
                    ExplainButton(key: key) { session.testReport(run) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    ExplanationCard(key: key).frame(maxWidth: Theme.wideWidth * scale, alignment: .leading)
                }
                TestInputs(test: run.test)
                if !run.passed, let code = session.exercise.testCode(of: run.test) {
                    VStack(alignment: .leading, spacing: 6) {
                        LabelText(lang.t("the test", "o teste"))
                        RenderedText(text: code.numbered(marking: run.location.flatMap { $0.file == session.exercise.fileName ? nil : $0.line }))
                    }
                }
                if run.passed, let program = run.test.program { FilesLeft(program: program) }
                if let process = run.process {
                    if run.passed || process.truncated, !process.stdout.isEmpty {
                        Block(label: lang.t("output", "saída"), text: process.stdout, size: process.truncated ? .endless : .full)
                    }
                    if !process.stderr.isEmpty {
                        ErrorOutput(process: process, diagnostics: run.diagnostics, onReveal: onReveal)
                    }
                } else if !run.output.isEmpty {
                    Block(label: spec.printedLabel(lang), text: run.output, color: Theme.secondary,
                          size: run.outcome == .printedTooMuch ? .endless : .full)
                }
            }
            .padding(20)
            .frame(maxWidth: Theme.wideMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var limit: Int { (session.app.runner?.testTimeLimit ?? .seconds(3)).seconds }

    @ViewBuilder private var failure: some View {
        if let failure = run.failure {
            Notice(symbol: "bolt.horizontal.circle", color: Theme.fail, title: lang.t("The app could not run this test.", "O app não conseguiu rodar este teste.")) {
                Text(failure)
                    .font(.system(size: size, design: .monospaced))
                    .textSelection(.enabled)
            }
        }
        ForEach(Array(run.mismatches.enumerated()), id: \.offset) { _, mismatch in
            MismatchView(mismatch: mismatch)
        }
        ForEach(Array(run.comparisons.enumerated()), id: \.offset) { _, comparison in
            VStack(alignment: .leading, spacing: 8) {
                if let what = comparison.what {
                    Text(what)
                        .font(.system(size: size, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.text)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                    GridRow {
                        LabelText(spec.expectedLabel(lang)).fixedSize()
                        value(comparison.expected, color: Theme.pass)
                    }
                    GridRow {
                        LabelText(spec.obtainedLabel(lang)).fixedSize()
                        value(comparison.obtained, color: Theme.fail)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: Theme.innerRadius)
        }
        if let message = run.message, !message.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        complaint
                        place
                        Spacer(minLength: 8)
                        goToLine
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        complaint
                        HStack(spacing: 10) { place; goToLine }
                    }
                }
                OutputText(text: message, color: Theme.text, size: .full)
                if run.panicked, let entry = session.app.engine.glossary(forPanic: message, in: lang) {
                    GlossaryNote(entry: entry)
                }
                testPlace
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: Theme.innerRadius, fill: Theme.fail.opacity(0.07))
        } else {
            testPlace
        }
    }

    private var complaint: some View {
        LabelText(run.panicked ? lang.t("panic", "pânico") : lang.t("the test complained", "o teste reclamou"), color: Theme.fail)
            .fixedSize()
    }

    @ViewBuilder private var place: some View {
        if let location = run.location {
            Text("\(location.file):\(location.line)")
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.45, design: .monospaced))
                .foregroundStyle(Theme.secondary)
        }
    }

    @ViewBuilder private var goToLine: some View {
        if let location = run.location, location.file == session.exercise.fileName {
            Button(lang.t("Go to Line \(location.line)", "Ir para a linha \(location.line)")) { onReveal(location.line) }
                .buttonStyle(.link)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                .fixedSize()
        }
    }

    @ViewBuilder private var testPlace: some View {
        if let location = run.location, location.file == session.app.engine.testFile(for: session.exercise) {
            Text(lang.t("Line \(location.line) of the test, marked below, is the one that failed. The defect is in your code.",
                        "A linha \(location.line) do teste, marcada abaixo, é a que falhou. O defeito está no seu código."))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                .foregroundStyle(Theme.secondary)
        }
    }

    private func value(_ text: String, color: Color) -> some View {
        OutputText(text: text, color: color, size: .compared)
    }
}

/// Um teste que ainda não rodou: o que ele vai mandar para o programa e o que espera de volta.
private struct TestPreview: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let session: ExerciseSession
    let test: TestCase

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                TestHeading(test: test, file: session.exercise.fileName, spec: session.app.spec)
                Text(lang.t("This test hasn't run yet. Use Run Tests (⌘↩).", "Este teste ainda não rodou. Use Testar (⌘↩)."))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 12) { expectations }
                    VStack(alignment: .leading, spacing: 12) { expectations }
                }
            }
            .padding(20)
            .frame(maxWidth: Theme.wideMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// O que o teste manda e o que espera, lado a lado quando as linhas cabem inteiras.
    @ViewBuilder private var expectations: some View {
        TestInputs(test: test)
        if let stdout = test.program?.stdout {
            Block(label: lang.t("expected output", "saída esperada"), text: stdout, color: Theme.pass)
        }
    }
}

/// O nome do teste e, embaixo ou ao lado, a função que ele chama ou a linha de comando com que
/// ele roda o script.
private struct TestHeading: View {
    @Environment(\.textScale) private var scale
    let test: TestCase
    let file: String
    let spec: CourseSpec

    private var title: some View {
        Text(test.title)
            .font(Theme.scaled(15, scale: scale, maxFactor: 1.45, weight: .semibold))
            .foregroundStyle(Theme.text)
    }

    var body: some View {
        if let program = test.program {
            VStack(alignment: .leading, spacing: 4) {
                title.fixedSize(horizontal: false, vertical: true)
                Text("$ " + program.commandLine(runner: spec.scriptRunner, file: file))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.45, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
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
        }
    }

    private var function: some View {
        Text("\(spec.functionKeyword) \(test.function ?? "")")
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.45, design: .monospaced))
            .foregroundStyle(Theme.secondary)
            .lineLimit(1)
            .truncationMode(.middle)
    }
}

/// A entrada padrão e os arquivos que o teste põe na pasta antes de rodar.
private struct TestInputs: View {
    @Environment(\.appLanguage) private var lang
    let test: TestCase

    var body: some View {
        if let program = test.program {
            if let stdin = program.stdin {
                Block(label: lang.t("standard input", "entrada padrão"), text: stdin.isEmpty ? lang.t("(empty)", "(vazia)") : stdin)
            }
            ForEach(program.files.keys.sorted(), id: \.self) { name in
                Block(label: lang.t("file", "arquivo"), name: name, text: program.files[name] ?? "")
            }
        }
    }
}

/// Num teste que passou, como a pasta ficou: o que o teste conferiu nos arquivos.
private struct FilesLeft: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let program: ProgramTest

    var body: some View {
        ForEach(program.filesAfter.keys.sorted(), id: \.self) { name in
            Block(label: lang.t("file at the end", "arquivo no fim"), name: name, text: program.filesAfter[name] ?? "")
        }
        if !program.absent.isEmpty {
            Text(lang.t("Not in the folder at the end: ", "Fora da pasta no fim: ") + program.absent.joined(separator: ", "))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// O que não bateu, com o esperado e o obtido lado a lado quando cabe.
private struct MismatchView: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let mismatch: Mismatch

    var body: some View {
        switch mismatch {
        case .stdout(let expected, let got):
            Comparison(title: lang.t("The output is different", "A saída é diferente"), expected: expected, got: got)
        case .status(let expected, let got):
            Notice(symbol: "number.circle", color: Theme.fail, title: lang.t("Exit status \(got), expected \(expected)", "Código de saída \(got), esperado \(expected)")) {
                MarkdownText(text: statusText(expected: expected, got: got), size: 13)
            }
        case .stderr(let expected, _):
            Notice(symbol: "text.badge.xmark", color: Theme.fail, title: lang.t("Standard error should mention this", "A saída de erro devia citar isto")) {
                Text(expected)
                    .font(.system(size: max(12 * scale, Theme.minimumSize), design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .textSelection(.enabled)
                MarkdownText(text: lang.t("Error messages go to standard error: `echo \"...\" >&2`.",
                                          "Mensagens de erro vão para a saída de erro: `echo \"...\" >&2`."), size: 13)
            }
        case .file(let name, let expected, let got):
            Comparison(title: lang.t("\(name) has different contents", "\(name) tem outro conteúdo"), expected: expected, got: got)
        case .missing(let name, let expected, let existed):
            Notice(symbol: "doc.badge.ellipsis", color: Theme.fail,
                   title: existed ? lang.t("\(name) is no longer there", "\(name) não está mais lá") : lang.t("\(name) was not created", "\(name) não foi criado")) {
                if existed {
                    note(lang.t("It was in the folder, and the script removed or renamed it. It should have stayed.",
                                "Ele estava na pasta, e o script o apagou ou trocou o nome dele. Devia ter ficado."))
                }
                Block(label: lang.t("expected contents", "conteúdo esperado"), text: expected, color: Theme.pass)
            }
        case .leftover(let name, let existed):
            Notice(symbol: "trash", color: Theme.fail,
                   title: existed ? lang.t("\(name) is still there", "\(name) continua lá") : lang.t("\(name) should not exist", "\(name) não devia existir")) {
                note(existed ? lang.t("The script should have removed it before finishing.", "O script devia apagá-lo antes de terminar.")
                     : lang.t("The script created it, and in this test it should not be left in the folder.", "O script o criou, e neste teste ele não devia ficar na pasta."))
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func statusText(expected: Int32, got: Int32) -> String {
        if got >= 128 {
            return lang.t("A code above 128 means the script was killed by a signal (\(got - 128)).", "Um código acima de 128 quer dizer que o script foi morto por um sinal (\(got - 128)).")
        }
        if expected == 0 {
            return lang.t("A script's status is that of its last command, or the number given to `exit`. Something at the end failed, or an `exit` with a number other than 0 ran.",
                          "O código de um script é o do último comando, ou o número dado ao `exit`. Algo no fim falhou, ou rodou um `exit` com número diferente de 0.")
        }
        if expected == 1 {
            return lang.t("A script's status is that of its last command, or the number given to `exit`. The 1 this test expects can come from a command (`grep` ends with 1 when it finds nothing) or from an `exit 1` at the right point.",
                          "O código de um script é o do último comando, ou o número dado ao `exit`. O 1 que este teste espera pode vir de um comando (o `grep` termina com 1 quando não acha nada) ou de um `exit 1` no ponto certo.")
        }
        return lang.t("This test expects the script to signal the problem: `exit \(expected)` at the right point.",
                      "Este teste espera que o script avise o problema: `exit \(expected)` no ponto certo.")
    }
}

/// Esperado e obtido, com as linhas que diferem marcadas no obtido: lado a lado quando são várias
/// linhas e elas cabem inteiras, um embaixo do outro no resto.
private struct Comparison: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let title: String
    let expected: String
    let got: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.fail).accessibilityHidden(true)
                Text(title)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
                    .foregroundStyle(Theme.text)
            }
            ViewThatFits(in: .horizontal) {
                // Com uma ou duas linhas, uma embaixo da outra é mais fácil de comparar.
                if max(Self.split(expected).count, Self.split(got).count) > 3 {
                    HStack(alignment: .top, spacing: 12) {
                        // Na largura do próprio texto: em duas metades iguais, um lado quebrava as
                        // linhas com o outro sobrando.
                        column(lang.t("want", "esperado")) { lines(expected, against: nil) }.fixedSize(horizontal: true, vertical: false)
                        Theme.hairline.frame(width: 1)
                        column(lang.t("got", "obtido")) { obtained }.fixedSize(horizontal: true, vertical: false)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 8) {
                    GridRow {
                        LabelText(lang.t("want", "esperado")).fixedSize()
                        lines(expected, against: nil)
                    }
                    GridRow {
                        LabelText(lang.t("got", "obtido")).fixedSize()
                        obtained
                    }
                }
            }
            if let hint {
                Text(hint)
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: Theme.innerRadius, fill: Theme.fail.opacity(0.06))
    }

    private func column(_ label: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(label)
            content()
        }
    }

    @ViewBuilder private var obtained: some View {
        if got.isEmpty {
            Text(lang.t("(nothing)", "(nada)"))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                .foregroundStyle(Theme.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            lines(got, against: expected)
        }
    }

    /// Uma pista para as diferenças que não aparecem a olho: espaços sobrando e linhas a mais.
    private var hint: String? {
        let want = Self.split(expected), have = Self.split(got)
        if want.map({ $0.trimmingCharacters(in: .whitespaces) }) == have.map({ $0.trimmingCharacters(in: .whitespaces) }) {
            return lang.t("The difference is only in spaces at the start or end of some line.", "A diferença está só em espaços no começo ou no fim de alguma linha.")
        }
        if have.count != want.count {
            return lang.t("Lines that came out: \(have.count). Expected: \(want.count).", "Linhas que saíram: \(have.count). Esperadas: \(want.count).")
        }
        return nil
    }

    static func split(_ text: String) -> [String] {
        var lines = text.components(separatedBy: "\n")
        if lines.last == "" { lines.removeLast() }
        return lines
    }

    private func lines(_ text: String, against reference: String?) -> some View {
        // Cada linha é um texto à parte, e o `ViewThatFits` mede tudo duas vezes.
        let head = OutputHead(text, size: .compared)
        let rows = head.lineCount == 0 ? [] : head.text.components(separatedBy: "\n")
        let other = reference.map(Self.split)
        return VStack(alignment: .leading, spacing: 1) {
            ForEach(Array(rows.enumerated()), id: \.offset) { i, line in
                let differs = other.map { i >= $0.count || $0[i] != line } ?? false
                Text(Self.visible(line))
                    .font(.system(size: max(12.5 * scale, Theme.minimumSize), design: .monospaced))
                    .foregroundStyle(differs ? Theme.fail : Theme.text)
                    .padding(.horizontal, 3)
                    .background(differs ? Theme.fail.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 3))
                    .fixedSize(horizontal: false, vertical: true)
            }
            OutputRest(head: head, size: .compared, output: text)
        }
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Espaços no fim da linha e tabulações viram símbolos visíveis.
    static func visible(_ line: String) -> String {
        let trailing = line.reversed().prefix { $0 == " " }.count
        let shown = line.replacingOccurrences(of: "\t", with: "→   ")
        return trailing == 0 ? shown : String(shown.dropLast(trailing)) + String(repeating: "·", count: trailing)
    }
}

/// Um aviso com ícone e título, para quando não há resultado de teste para mostrar.
struct Notice<Content: View>: View {
    @Environment(\.textScale) private var scale
    let symbol: String
    let color: Color
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
                    .foregroundStyle(Theme.text)
                content
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .card(radius: Theme.innerRadius, fill: color.opacity(0.08))
        .frame(maxHeight: .infinity, alignment: .top)
    }
}
