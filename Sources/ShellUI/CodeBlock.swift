import AppKit
import struct CodeCore.ProcessResult
import LearnCore
import LearnUI
import SwiftUI
import ShellCore

extension EnvironmentValues {
    /// Os blocos de código ganham Executar. Fora dos capítulos (dicas, explicações do
    /// glossário) eles só aparecem.
    @Entry var runsExamples = false
}

/// Um bloco de código num texto. Nos capítulos, um exemplo em shell tem Executar, a saída logo
/// abaixo, Etapas quando termina num pipeline, e um atalho para continuar mexendo nele no Rascunho.
struct CodeBlock: View {
    let example: CodeExample
    let size: CGFloat
    @Environment(\.runsExamples) private var runsExamples
    @Environment(AppModel.self) private var app: AppModel?
    @Environment(\.appLanguage) private var lang
    @State private var running = false
    @State private var outcome: RunOutcome?
    @State private var stages: [StageResult]?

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
                if let stages {
                    Divider().overlay(Theme.hairline)
                    StagesView(stages: stages).padding(12)
                } else if let outcome {
                    Divider().overlay(Theme.hairline)
                    RunOutput(outcome: outcome, fileName: CodeExample.fileName(app.language), compact: true)
                        .padding(12)
                }
            }
        }
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Theme.hairline))
    }

    private var codeSize: CGFloat { max(size * 0.76, Theme.minimumSize + 1) }

    private var highlighted: AttributedString {
        if example.mode == .run || example.language == "bash" || example.language == "sh" {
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
                Label(lang.t("Run", "Executar"), systemImage: "play.fill")
            }
            .disabled(running)
            .help(lang.t("Run this example with bash, in a folder with the course's sample files",
                         "Rodar este exemplo com o bash, numa pasta com os arquivos de exemplo do curso"))
            if example.pipeline != nil {
                Button { showStages(app) } label: {
                    Label(lang.t("Stages", "Etapas"), systemImage: "line.3.horizontal.decrease")
                }
                .disabled(running)
                .help(lang.t("Run the pipeline one command at a time and see what comes out of each",
                             "Rodar o pipeline um comando de cada vez e ver o que sai de cada um"))
            }
            if running {
                ProgressView().controlSize(.small)
            } else if outcome == nil, stages == nil, let note {
                Text(note)
                    .font(.callout)
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if outcome != nil || stages != nil {
                Button(lang.t("Clear", "Limpar")) {
                    outcome = nil
                    stages = nil
                }
                .buttonStyle(.link)
                .font(.callout)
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
        if example.fails {
            return lang.t("This example fails on purpose.", "Este exemplo falha de propósito.")
        }
        if example.expectedError != nil {
            return lang.t("This example writes an error on purpose.", "Este exemplo dá um erro de propósito.")
        }
        return nil
    }

    private func run(_ app: AppModel) {
        running = true
        stages = nil
        let source = example.source
        let runner = app.runner
        let files = app.course.dataFiles
        let fileName = CodeExample.fileName(app.language)
        Task {
            let result = await runner.run(source, fileName: fileName, files: files)
            outcome = example.localize(result)
            running = false
        }
    }

    private func showStages(_ app: AppModel) {
        guard let trace = example.pipeline else { return }
        running = true
        outcome = nil
        let runner = app.runner
        let files = app.course.dataFiles
        Task {
            stages = await runner.stages(trace, files: files)
            running = false
        }
    }
}

/// Um pipeline etapa por etapa: o comando acrescentado e o que sai do cano depois dele.
struct StagesView: View {
    let stages: [StageResult]
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    /// Linhas mostradas por etapa; o resto vira "e mais N linhas".
    static let preview = 8

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(stages) { stage in
                HStack(alignment: .top, spacing: 10) {
                    VStack(spacing: 0) {
                        Text("\(stage.index + 1)")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .frame(width: 20, height: 20)
                            .background(Theme.brand, in: Circle())
                        if stage.index < stages.count - 1 {
                            Rectangle().fill(Theme.hairline).frame(width: 2).frame(maxHeight: .infinity)
                        }
                    }
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(CodePalette.attributed((stage.index == 0 ? "" : "| ") + stage.command, size: 12 * scale))
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                        output(stage)
                    }
                    .padding(.bottom, 14)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func output(_ stage: StageResult) -> some View {
        if let process = stage.process {
            let lines = Self.lines(process.stdout)
            VStack(alignment: .leading, spacing: 4) {
                if lines.isEmpty {
                    Text(lang.t("(nothing comes out)", "(não sai nada)")).font(.callout).foregroundStyle(Theme.secondary)
                } else {
                    Text(lines.prefix(Self.preview).joined(separator: "\n"))
                        .font(.system(size: 12 * scale, design: .monospaced))
                        .foregroundStyle(Theme.text)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    if lines.count > Self.preview {
                        Text(lang.t("… and \(lines.count - Self.preview) more lines (\(lines.count) in all)",
                                    "… e mais \(lines.count - Self.preview) linhas (\(lines.count) ao todo)"))
                            .font(.callout)
                            .foregroundStyle(Theme.secondary)
                    }
                }
                if !process.stderr.isEmpty {
                    Text(process.stderr.trimmingCharacters(in: .newlines))
                        .font(.system(size: 12 * scale, design: .monospaced))
                        .foregroundStyle(Theme.fail)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel.opacity(0.6), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        } else {
            Text(lang.t("This stage did not run.", "Esta etapa não rodou.")).font(.callout).foregroundStyle(Theme.fail)
        }
    }

    static func lines(_ text: String) -> [String] {
        var lines = text.components(separatedBy: "\n")
        if lines.last == "" { lines.removeLast() }
        return lines
    }
}

/// O resultado de um script: os erros de sintaxe ou, se rodou, o que ele imprimiu.
struct RunOutput: View {
    let outcome: RunOutcome
    let fileName: String
    /// Nos exemplos dos capítulos: sem os avisos do ShellCheck.
    var compact = false
    var onReveal: ((Int) -> Void)?
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let process = outcome.process {
                status(process)
                if !process.stdout.isEmpty { stream(process.stdout) }
                if !process.stderr.isEmpty {
                    ErrorOutput(stderr: process.stderr, diagnostics: outcome.errors, onReveal: onReveal)
                }
                if process.stdout.isEmpty, process.stderr.isEmpty {
                    Text(lang.t("The script printed nothing.", "O script não imprimiu nada.")).font(.callout).foregroundStyle(Theme.secondary)
                }
                if !compact, !outcome.warnings.isEmpty {
                    DiagnosticList(diagnostics: outcome.warnings, file: fileName, onReveal: onReveal)
                }
            } else {
                DiagnosticList(diagnostics: outcome.diagnostics, file: fileName, onReveal: onReveal)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func status(_ process: ProcessResult) -> some View {
        let (text, color, symbol): (String, Color, String) =
            if process.timedOut {
                (lang.t("Stopped after \(ShellRunner.runTimeLimit.components.seconds) s: an endless loop, or a command waiting for input?",
                        "Interrompido depois de \(ShellRunner.runTimeLimit.components.seconds) s: laço sem fim, ou um comando esperando entrada?"), Theme.warn, "hourglass")
            } else if process.truncated { (lang.t("Stopped: printed too much", "Interrompido: imprimiu demais"), Theme.warn, "scissors") }
            else if process.status == 0 { (lang.t("Finished with status 0", "Terminou com código 0"), Theme.pass, "checkmark.circle.fill") }
            else { (lang.t("Finished with status \(process.status)", "Terminou com código \(process.status)"), Theme.warn, "exclamationmark.circle") }
        return HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
            Text(text).foregroundStyle(Theme.text)
            Spacer(minLength: 8)
            Text(lang.t("ran in \(Self.ms(process.duration, lang))", "rodou em \(Self.ms(process.duration, lang))"))
                .foregroundStyle(Theme.secondary)
                .monospacedDigit()
        }
        .font(.callout)
        .lineLimit(1)
    }

    private func stream(_ text: String) -> some View {
        Text(text.hasSuffix("\n") ? String(text.dropLast()) : text)
            .font(.system(size: 12.5 * scale, design: .monospaced))
            .foregroundStyle(Theme.text)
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
