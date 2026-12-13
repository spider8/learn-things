import AppKit
import struct CodeCore.ProcessResult
import LearnCore
import LearnUI
import SwiftUI
import GoCore

extension EnvironmentValues {
    /// Os blocos de código ganham Executar. Fora dos capítulos (dicas, explicações do
    /// compilador) eles só aparecem.
    @Entry var runsExamples = false
}

/// Um bloco de código num texto. Nos capítulos, um exemplo em Go tem Executar, a saída logo
/// abaixo e um atalho para continuar mexendo nele no Rascunho.
struct CodeBlock: View {
    let example: CodeExample
    let size: CGFloat
    @Environment(\.runsExamples) private var runsExamples
    @Environment(AppModel.self) private var app: AppModel?
    @Environment(\.appLanguage) private var lang
    @State private var running = false
    @State private var outcome: RunOutcome?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                Text(highlighted)
                    .lineSpacing(3)
                    .fixedSize()
                    .textSelection(.enabled)
                    .padding(12)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if runsExamples, example.runnable, let app {
                Divider().overlay(Theme.hairline)
                toolbar(app)
                if let outcome {
                    Divider().overlay(Theme.hairline)
                    RunOutput(outcome: outcome, fileName: "main.go", compact: true)
                        .padding(12)
                }
            }
        }
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Theme.hairline))
    }

    private var codeSize: CGFloat { max(size * 0.76, Theme.minimumSize + 1) }

    private var highlighted: AttributedString {
        if example.language == "go" || example.mode != .display {
            return CodePalette.attributed(example.display, size: codeSize)
        }
        var plain = AttributedString(example.display)
        plain.font = .system(size: codeSize, design: .monospaced)
        plain.foregroundColor = Theme.text
        return plain
    }

    private func toolbar(_ app: AppModel) -> some View {
        HStack(spacing: 10) {
            Button { run(app) } label: {
                Label(example.mode == .compileFail ? lang.t("Compile", "Compilar") : lang.t("Run", "Executar"), systemImage: "play.fill")
            }
            .disabled(app.runner == nil || running)
            .help(app.runner == nil ? lang.t("Install Go to run the examples", "Instale o Go para rodar os exemplos")
                  : lang.t("Compile and run this example", "Compilar e rodar este exemplo"))
            if running {
                ProgressView().controlSize(.small)
            } else if outcome == nil, let note {
                Text(note)
                    .font(.callout)
                    .foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 8)
            if outcome != nil {
                Button(lang.t("Clear", "Limpar")) { outcome = nil }.buttonStyle(.link).font(.callout)
            }
            Button { app.playground.open(example.editable) } label: {
                Label(lang.t("Open in Playground", "Abrir no Rascunho"), systemImage: "square.and.pencil")
            }
            .labelStyle(.iconOnly)
            .help(lang.t("Copy this example to the Playground and change it freely", "Copiar este exemplo para o Rascunho e mexer à vontade"))
        }
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    /// O que esperar do exemplo, quando ele não termina bem de propósito.
    private var note: String? {
        if example.mode == .compileFail { return lang.t("This example doesn't compile, on purpose.", "Este exemplo não compila de propósito.") }
        if example.panics { return lang.t("This example ends in a panic, on purpose.", "Este exemplo termina em pânico de propósito.") }
        if example.warns { return lang.t("This example runs, but go vet complains.", "Este exemplo roda, mas o go vet reclama.") }
        return nil
    }

    private func run(_ app: AppModel) {
        guard let runner = app.runner else { return }
        running = true
        let source = example.source
        Task {
            let result = await runner.run(source)
            outcome = example.localize(result)
            running = false
        }
    }
}

/// O resultado de um programa: os erros do compilador ou, se compilou, o que ele imprimiu.
struct RunOutput: View {
    let outcome: RunOutcome
    let fileName: String
    /// Nos exemplos dos capítulos: num erro de compilação, só os erros, sem os avisos.
    var compact = false
    var onReveal: ((Int) -> Void)?
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let process = outcome.process {
                status(process)
                if !process.stdout.isEmpty { stream(process.stdout, color: Theme.text) }
                if let panic = outcome.panic {
                    PanicBox(panic: panic, fileName: fileName, onReveal: onReveal)
                } else if !process.stderr.isEmpty {
                    stream(process.stderr, color: Theme.fail)
                }
                if process.stdout.isEmpty, process.stderr.isEmpty {
                    Text(lang.t("The program printed nothing.", "O programa não imprimiu nada.")).font(.callout).foregroundStyle(Theme.secondary)
                }
                if !outcome.warnings.isEmpty {
                    DiagnosticList(diagnostics: outcome.warnings, file: fileName, onReveal: onReveal)
                }
            } else {
                DiagnosticList(diagnostics: compact ? outcome.errors.ifEmpty(outcome.diagnostics) : outcome.diagnostics,
                               file: fileName, onReveal: onReveal)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func status(_ process: ProcessResult) -> some View {
        let (text, color, symbol): (String, Color, String) =
            if process.timedOut {
                (lang.t("Stopped after \(GoRunner.runTimeLimit.components.seconds) s: an endless loop?",
                        "Interrompido depois de \(GoRunner.runTimeLimit.components.seconds) s: laço sem fim?"), Theme.warn, "hourglass")
            } else if process.truncated { (lang.t("Stopped: printed too much", "Interrompido: imprimiu demais"), Theme.warn, "scissors") }
            else if outcome.panic != nil {
                (lang.t("Ended in a panic (code \(process.status))", "Terminou em pânico (código \(process.status))"), Theme.fail, "exclamationmark.triangle.fill")
            } else if process.status == 0 { (lang.t("Finished", "Terminou"), Theme.pass, "checkmark.circle.fill") }
            else { (lang.t("Finished with code \(process.status)", "Terminou com o código \(process.status)"), Theme.warn, "exclamationmark.circle") }
        return HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
            Text(text).foregroundStyle(Theme.text)
            Spacer(minLength: 8)
            Text(lang.t("compiled in \(Self.ms(outcome.compileTime, lang)) · ran in \(Self.ms(process.duration, lang))",
                        "compilou em \(Self.ms(outcome.compileTime, lang)) · rodou em \(Self.ms(process.duration, lang))"))
                .foregroundStyle(Theme.secondary)
                .monospacedDigit()
        }
        .font(.callout)
        .lineLimit(1)
    }

    private func stream(_ text: String, color: Color) -> some View {
        Text(text.hasSuffix("\n") ? String(text.dropLast()) : text)
            .font(.system(size: 12.5 * scale, design: .monospaced))
            .foregroundStyle(color)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(Theme.panel.opacity(0.6), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
    }

    static func ms(_ duration: Duration, _ language: AppLanguage) -> String {
        let ms = Int(duration.components.seconds * 1000 + duration.components.attoseconds / 1_000_000_000_000_000)
        guard ms >= 1000 else { return "\(ms) ms" }
        return (Double(ms) / 1000).formatted(.number.precision(.fractionLength(1)).locale(language.locale)) + " s"
    }
}

/// Um pânico (ou um erro fatal do runtime): a mensagem, onde foi e, se for um dos conhecidos,
/// a explicação curta.
struct PanicBox: View {
    let panic: RunOutcome.Panic
    let fileName: String
    var onReveal: ((Int) -> Void)?
    @Environment(\.appLanguage) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                LabelText(panic.fatal ? "fatal error" : "panic", color: Theme.fail)
                if let location = panic.location {
                    Text("\(location.file):\(location.line)")
                        .font(.callout.monospaced())
                        .foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 0)
                if let location = panic.location, location.file == fileName, let onReveal {
                    Button(lang.t("Go to Line \(location.line)", "Ir para a linha \(location.line)")) { onReveal(location.line) }
                        .buttonStyle(.link)
                        .font(.callout)
                }
            }
            Text(panic.message)
                .font(.callout.monospaced())
                .foregroundStyle(Theme.text)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            if let entry = ErrorGlossary.match(panic.message, in: lang) {
                GlossaryNote(entry: entry)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: Theme.innerRadius, fill: Theme.fail.opacity(0.08))
    }
}

private extension Array {
    func ifEmpty(_ other: [Element]) -> [Element] { isEmpty ? other : self }
}

/// A explicação curta de uma mensagem conhecida, no idioma do app.
struct GlossaryNote: View {
    let entry: ErrorGlossary.Entry
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.title).font(.system(size: 13 * scale, weight: .semibold)).foregroundStyle(Theme.text)
            MarkdownText(text: entry.text, size: 13)
        }
    }
}
