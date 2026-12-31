import AppKit
import CodeCore
import LearnCore
import LearnUI
import SwiftUI

extension EnvironmentValues {
    /// Code blocks get a Run button. Outside the chapters (hints, compiler explanations) they only
    /// show.
    @Entry var runsExamples = false
}

/// A code block in a text. In chapters, an example in the course's language has Run, the output
/// right below, Stages when it ends in a pipeline, and a shortcut to keep working on it in the
/// Playground.
struct CodeBlock: View {
    let example: CodeExample
    let size: CGFloat
    @Environment(\.runsExamples) private var runsExamples
    @Environment(CourseModel.self) private var app: CourseModel?
    @Environment(\.appLanguage) private var lang
    @Environment(\.codeLanguage) private var codeLanguage
    @State private var running = false
    @State private var outcome: RunOutcome?
    @State private var stages: [StageResult]?
    @State private var confirmingOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CodeScroll(example.display, size: max(size * 0.76, Theme.minimumSize + 1), colored: colored)
            if runsExamples, example.runnable, let app {
                Divider().overlay(Theme.hairline)
                toolbar(app)
                if let stages {
                    Divider().overlay(Theme.hairline)
                    VStack(alignment: .leading, spacing: 10) {
                        if hasEarlierCommands { LabelText(lang.t("Stages of the last command", "Etapas do último comando")) }
                        StagesView(stages: stages, brand: app.spec.brand)
                    }
                    .padding(12)
                } else if let outcome {
                    Divider().overlay(Theme.hairline)
                    RunOutput(outcome: outcome, fileName: app.engine.exampleFile, compact: true)
                        .padding(12)
                }
            }
        }
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Theme.hairline))
        .task(id: app?.stagesAtLaunch) {
            guard runsExamples, let app, app.stagesAtLaunch == example else { return }
            app.stagesAtLaunch = nil
            showStages(app, thenScroll: true)
        }
    }

    private func colored(_ codeSize: CGFloat) -> AttributedString {
        if let codeLanguage, example.mode != .display || codeLanguage.codeTags.contains(example.language) {
            return CodePalette.attributed(example.display, size: codeSize, language: codeLanguage)
        }
        var plain = AttributedString(example.display)
        plain.font = .system(size: codeSize, design: .monospaced)
        plain.foregroundColor = Theme.text
        return plain
    }

    private func toolbar(_ app: CourseModel) -> some View {
        HStack(spacing: 10) {
            Button { run(app) } label: {
                Label(example.mode == .compileFail ? lang.t("Compile", "Compilar") : lang.t("Run", "Executar"), systemImage: "play.fill")
            }
            .disabled(app.runner == nil || running)
            .help(app.missingTool ?? app.spec.runExample(lang))
            if example.pipeline != nil {
                Button { showStages(app) } label: {
                    Label(lang.t("Stages", "Etapas"), systemImage: "line.3.horizontal.decrease")
                }
                .disabled(app.runner == nil || running)
                .help(lang.t("Run the pipeline one command at a time and see what comes out of each",
                             "Rodar o pipeline um comando de cada vez e ver o que sai de cada um"))
            }
            if let missing = app.missingTool {
                Text(missing)
                    .font(.callout)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(lang.t("How to install", "Como instalar")) { app.route = .overview }
                    .buttonStyle(.link)
                    .font(.callout)
                    .fixedSize()
            } else if running {
                ProgressView().controlSize(.small)
            } else if outcome == nil, stages == nil, let note {
                Text(note)
                    .font(.callout)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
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
            Button {
                if app.playground.holdsOnlyAnExample { app.playground.open(example.editable) } else { confirmingOpen = true }
            } label: {
                Label(lang.t("Open in Playground", "Abrir no Rascunho"), systemImage: "square.and.pencil")
            }
            .labelStyle(.iconOnly)
            .help(lang.t("Copy this example to the Playground and change it freely", "Copiar este exemplo para o Rascunho e mexer à vontade"))
            .confirmationDialog(lang.t("Replace the Playground code?", "Trocar o código do Rascunho?"), isPresented: $confirmingOpen) {
                Button(lang.t("Replace", "Trocar"), role: .destructive) { app.playground.open(example.editable) }
            } message: {
                Text(lang.t("Everything you have in the Playground gives way to this example, and Undo doesn't bring it back.",
                            "Tudo o que está no Rascunho dá lugar a este exemplo, e o Desfazer não traz de volta."))
            }
        }
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    /// On screen there are other commands before the pipeline that the stages show.
    private var hasEarlierCommands: Bool {
        guard let start = example.pipeline?.sources.first?.split(separator: "\n").first?.trimmingCharacters(in: .whitespaces),
              let pipeline = example.display.range(of: start, options: .backwards) else { return false }
        return example.display[..<pipeline.lowerBound].split(separator: "\n").contains {
            let line = $0.trimmingCharacters(in: .whitespaces)
            return !line.isEmpty && !line.hasPrefix("#")
        }
    }

    /// What to expect from the example, when it doesn't end well on purpose.
    private var note: String? {
        if example.mode == .compileFail { return lang.t("This example doesn't compile, on purpose.", "Este exemplo não compila de propósito.") }
        if example.panics { return lang.t("This example crashes on purpose.", "Este exemplo quebra ao rodar, de propósito.") }
        if example.fails { return lang.t("This example fails on purpose.", "Este exemplo falha de propósito.") }
        if example.expectedError != nil { return lang.t("This example writes an error on purpose.", "Este exemplo dá um erro de propósito.") }
        if example.warns, let app { return app.spec.warnsNote(lang) }
        return nil
    }

    private func run(_ app: CourseModel) {
        guard let runner = app.runner else { return }
        running = true
        stages = nil
        let example = example
        let course = app.course
        Task {
            outcome = await runner.run(example: example, course: course)
            running = false
        }
    }

    private func showStages(_ app: CourseModel, thenScroll: Bool = false) {
        guard let runner = app.runner, let trace = example.pipeline else { return }
        running = true
        outcome = nil
        let course = app.course
        let example = example
        Task {
            stages = await runner.stages(trace, course: course)
            running = false
            if thenScroll { app.stagesJump = example }
        }
    }
}

/// A pipeline stage by stage: the command added, what it did with the lines, and what comes out of
/// the pipe after it.
struct StagesView: View {
    let stages: [StageResult]
    let brand: Color
    /// What changed from the previous stage to this one. An interrupted output can't be compared.
    private let changes: [StageChange?]
    @Environment(\.appLanguage) private var lang
    @Environment(\.codeLanguage) private var codeLanguage
    @Environment(\.textScale) private var scale

    init(stages: [StageResult], brand: Color) {
        self.stages = stages
        self.brand = brand
        changes = stages.indices.map { at in
            guard at > 0, let before = stages[at - 1].process, let after = stages[at].process, !before.stopped, !after.stopped else { return nil }
            return StageChange(from: before.stdout, to: after.stdout)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(stages) { stage in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(stage.index + 1)")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .frame(width: 20, height: 20)
                        .background(brand, in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(CodePalette.attributed((stage.index == 0 ? "" : "| ") + stage.command, size: 12 * scale, language: codeLanguage))
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                        if let process = stage.process, !process.stopped { summary(process, changes[stage.index]) }
                        output(stage)
                    }
                    .padding(.bottom, 14)
                }
                .background(alignment: .topLeading) {
                    if stage.index < stages.count - 1 {
                        Rectangle().fill(Theme.hairline).frame(width: 2).padding(.leading, 9).padding(.top, 20)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// How many lines went in and out, and the stage's exit status.
    private func summary(_ process: ProcessResult, _ change: StageChange?) -> some View {
        let count = OutputHead(process.stdout, size: .stage).lineCount
        let lines = { (count: Int) in lang.t(count == 1 ? "1 line" : "\(count) lines", count == 1 ? "1 linha" : "\(count) linhas") }
        let words = switch change?.kind {
        case .same: lang.t("\(lines(count)), nothing changed", "\(lines(count)), nada mudou")
        case .reordered: lang.t("the same \(lines(count)), in another order", count == 1 ? "a mesma linha" : "as mesmas \(lines(count)), em outra ordem")
        case .filtered: lang.t("\(count) of \(lines(change?.entered ?? count)) got through", (count == 1 ? "passou 1" : "passaram \(count)") + " de \(lines(change?.entered ?? count))")
        case .rewritten: lang.t("\(lines(change?.entered ?? 0)) in, \(lines(count)) out", "\(change?.entered == 1 ? "entrou" : "entraram") \(lines(change?.entered ?? 0)), \(count == 1 ? "saiu" : "saíram") \(count)")
        case nil: lang.t("\(lines(count)) out", (count == 1 ? "saiu " : "saíram ") + lines(count))
        }
        let status = Text(lang.t("exit status \(process.status)", "código \(process.status)")).foregroundStyle(process.status == 0 ? Theme.secondary : Theme.warn)
        return Text("\(words), \(status)")
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The lines the stage let through, with the ones left behind dimmed among them.
    private func filtered(_ rows: [StageChange.Row]) -> AttributedString {
        var text = AttributedString()
        for (at, row) in rows.enumerated() {
            if at > 0 { text += AttributedString("\n") }
            var line = switch row {
            case .passed(let line), .dropped(let line): AttributedString(line)
            case .gap(let count): AttributedString(lang.t("… \(count) more left out", "… mais \(count) que não passaram"))
            case .more(let count): AttributedString(lang.t("… and \(count) more that got through", "… e mais \(count) que \(count == 1 ? "passou" : "passaram")"))
            }
            switch row {
            case .passed: line.foregroundColor = Theme.text
            case .dropped:
                line.foregroundColor = Theme.tertiary
                line.strikethroughStyle = .single
            case .gap, .more:
                line.foregroundColor = Theme.secondary
                line.font = Theme.scaled(12, scale: scale, maxFactor: 1.45)
            }
            text += line
        }
        return text
    }

    @ViewBuilder private func output(_ stage: StageResult) -> some View {
        if let process = stage.process {
            let head = OutputHead(process.stdout, size: .stage), rows = changes[stage.index]?.rows ?? []
            VStack(alignment: .leading, spacing: 4) {
                if process.stdout.isEmpty {
                    Text(lang.t("(nothing comes out)", "(não sai nada)"))
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                        .foregroundStyle(Theme.secondary)
                } else if !rows.isEmpty {
                    Text(filtered(rows))
                        .font(.system(size: max(12 * scale, Theme.minimumSize), design: .monospaced))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        // Strikethrough isn't read aloud: VoiceOver gets only what passed.
                        .accessibilityLabel(head.text)
                } else {
                    Text(head.text)
                        .font(.system(size: max(12 * scale, Theme.minimumSize), design: .monospaced))
                        .foregroundStyle(Theme.text)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    OutputRest(head: head, size: process.truncated ? .endless : .stage, output: process.stdout)
                }
                if !process.stderr.isEmpty {
                    OutputText(text: process.stderr, color: Theme.fail, size: process.truncated ? .endless : .compared)
                }
                if process.stopped {
                    Label(process.truncated
                        ? lang.t("Stopped after printing \(process.kilobytes) KB, the most the app keeps: it may be a loop that never ends, or a command that only stops when the next stage closes the pipe.",
                                 "Interrompida depois de imprimir \(process.kilobytes) KB, o máximo que o app guarda: pode ser um laço que não termina, ou um comando que só para quando a etapa seguinte fecha o pipe.")
                        : lang.t("Stopped: it ran out of time.", "Interrompida: passou do tempo."),
                        systemImage: process.truncated ? "scissors" : "hourglass")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                        .foregroundStyle(Theme.warn)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel.opacity(0.6), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        } else {
            Text(lang.t("This stage did not run.", "Esta etapa não rodou."))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                .foregroundStyle(Theme.fail)
        }
    }
}

/// A program's result: the compiler errors or, if it compiled, what it printed.
package struct RunOutput: View {
    let outcome: RunOutcome
    let fileName: String
    var files: [String] = []
    /// In chapter examples: on a compile error, only the errors, without the warnings.
    var compact = false
    /// The learner stopped the program: the exit status is that of the signal that terminated it,
    /// and says nothing about the program.
    var stopped = false
    var onReveal: ((Int) -> Void)?
    var onRevealFile: ((String, Int) -> Void)?
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    @Environment(CourseModel.self) private var app

    package init(outcome: RunOutcome, fileName: String, files: [String] = [], compact: Bool = false, stopped: Bool = false,
                 onReveal: ((Int) -> Void)? = nil, onRevealFile: ((String, Int) -> Void)? = nil) {
        self.outcome = outcome
        self.fileName = fileName
        self.files = files
        self.compact = compact
        self.stopped = stopped
        self.onReveal = onReveal
        self.onRevealFile = onRevealFile
    }

    package var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let process = outcome.process {
                status(process)
                if !process.stdout.isEmpty { stream(process) }
                if let panic = outcome.panic {
                    PanicBox(panic: panic, fileName: fileName, files: files, onReveal: onReveal, onRevealFile: onRevealFile)
                } else if !process.stderr.isEmpty {
                    ErrorOutput(process: process, diagnostics: outcome.errors, finding: outcome.finding, onReveal: onReveal)
                }
                if process.stdout.isEmpty, process.stderr.isEmpty {
                    Text(lang.t("The \(app.spec.program(.en)) printed nothing.", "O \(app.spec.program(.pt)) não imprimiu nada."))
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                        .foregroundStyle(Theme.secondary)
                }
                if !outcome.warnings.isEmpty {
                    DiagnosticList(diagnostics: outcome.warnings, file: fileName, files: files, onReveal: onReveal, onRevealFile: onRevealFile)
                }
            } else {
                DiagnosticList(diagnostics: compact ? outcome.errors.ifEmpty(outcome.diagnostics) : outcome.diagnostics,
                               file: fileName, files: files, onReveal: onReveal, onRevealFile: onRevealFile)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func status(_ process: ProcessResult) -> some View {
        let (text, color, symbol): (String, Color, String) =
            if stopped {
                (lang.t("You stopped the \(app.spec.program(.en))", "Você parou o \(app.spec.program(.pt))"), Theme.secondary, "stop.circle")
            } else if process.truncated {
                (lang.t("Stopped after printing \(process.kilobytes) KB, the most the app keeps: it may be a loop that never ends",
                        "Interrompido depois de imprimir \(process.kilobytes) KB, o máximo que o app guarda: pode ser um laço que não termina"), Theme.warn, "scissors")
            } else if process.timedOut {
                (lang.t("Stopped after \(limit) s: ", "Interrompido depois de \(limit) s: ") + app.spec.timeoutHint(lang), Theme.warn, "hourglass")
            } else if outcome.panic?.fatal == true {
                (lang.t("Ended in a fatal error (status \(process.status))", "Terminou em erro fatal (código \(process.status))"), Theme.fail, "exclamationmark.triangle.fill")
            } else if outcome.panic != nil {
                (lang.t("Ended in a panic (status \(process.status))", "Terminou em pânico (código \(process.status))"), Theme.fail, "exclamationmark.triangle.fill")
            } else if process.status == 0 {
                (app.spec.showsZeroStatus ? lang.t("Finished with status 0", "Terminou com código 0") : lang.t("Finished", "Terminou"),
                 Theme.pass, "checkmark.circle.fill")
            } else {
                (lang.t("Finished with status \(process.status)", "Terminou com código \(process.status)"), Theme.warn, "exclamationmark.circle")
            }
        return HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
            // The reason for an interruption is what the learner needs to read: in a narrow window,
            // it moves down.
            Text(text).foregroundStyle(Theme.text).lineLimit(process.stopped ? 3 : 1)
            Spacer(minLength: 8)
            Text(timing(process))
                .foregroundStyle(Theme.secondary)
                .monospacedDigit()
                .lineLimit(1)
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
    }

    private var limit: Int { (app.runner?.runTimeLimit ?? .seconds(5)).seconds }

    private func timing(_ process: ProcessResult) -> String {
        let ran = Self.ms(process.duration, lang)
        guard let compileTime = outcome.compileTime else { return lang.t("ran in \(ran)", "rodou em \(ran)") }
        let compiled = Self.ms(compileTime, lang)
        return lang.t("compiled in \(compiled) · ran in \(ran)", "compilou em \(compiled) · rodou em \(ran)")
    }

    private func stream(_ process: ProcessResult) -> some View {
        OutputText(text: process.stdout, color: Theme.text, size: process.truncated ? .endless : .full)
            .padding(10)
            .background(Theme.panel.opacity(0.6), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
    }

    /// `850 ms`, or `1.2 s` (`1,2 s` in Portuguese).
    static func ms(_ duration: Duration, _ language: AppLanguage) -> String {
        let ms = Int(duration.components.seconds * 1000 + duration.components.attoseconds / 1_000_000_000_000_000)
        guard ms >= 1000 else { return "\(ms) ms" }
        return (Double(ms) / 1000).formatted(.number.precision(.fractionLength(1)).locale(language.locale)) + " s"
    }
}

/// A panic (or a fatal error from the Go runtime): the message, where it was, and, if it is one of
/// the known ones, the short explanation.
struct PanicBox: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.codeLanguage) private var codeLanguage
    @Environment(\.textScale) private var scale
    let panic: RunOutcome.Panic
    let fileName: String
    var files: [String] = []
    var onReveal: ((Int) -> Void)?
    var onRevealFile: ((String, Int) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                LabelText(panic.fatal ? lang.t("fatal error", "erro fatal") : lang.t("panic", "pânico"), color: Theme.fail)
                if let location = panic.location {
                    Text("\(location.file):\(location.line)" + (location.column.map { ":\($0)" } ?? ""))
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.45, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 0)
                if let location = panic.location, let onRevealFile, !files.isEmpty,
                   let matched = files.first(where: { Diagnostic.matches(location.file, file: $0) }) {
                    let label = files.count > 1
                        ? lang.t("Go to \(matched):\(location.line)", "Ir para \(matched):\(location.line)")
                        : lang.t("Go to Line \(location.line)", "Ir para a linha \(location.line)")
                    Button(label) { onRevealFile(matched, location.line) }
                        .buttonStyle(.link)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                } else if let location = panic.location, Diagnostic.matches(location.file, file: fileName), let onReveal {
                    Button(lang.t("Go to Line \(location.line)", "Ir para a linha \(location.line)")) { onReveal(location.line) }
                        .buttonStyle(.link)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                }
            }
            OutputText(text: panic.message, color: Theme.text, size: .full)
            if let entry = codeLanguage?.glossary(forPanic: panic.message, in: lang) {
                GlossaryNote(entry: entry)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: Theme.innerRadius, fill: Theme.fail.opacity(0.08))
    }
}

/// The standard error output of a program that ran, with the way to the lines it points at and the
/// explanation of the known complaints.
struct ErrorOutput: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.codeLanguage) private var codeLanguage
    @Environment(\.textScale) private var scale
    let process: ProcessResult
    let diagnostics: [Diagnostic]
    var finding: RunOutcome.Finding?
    var onReveal: ((Int) -> Void)?

    var body: some View {
        let known = codeLanguage?.glossary(inOutput: OutputHead(process.stderr, size: .compared).text, in: lang) ?? []
        VStack(alignment: .leading, spacing: 8) {
            // What the app read comes before the raw report, which can be pages long.
            if let finding {
                VStack(alignment: .leading, spacing: 8) {
                    OutputText(text: finding.message, color: Theme.text, size: .full)
                    if let line = finding.location?.line, let onReveal {
                        Button(lang.t("Go to Line \(line)", "Ir para a linha \(line)")) { onReveal(line) }
                            .buttonStyle(.link)
                            .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                    }
                    ForEach(known) { GlossaryNote(entry: $0) }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(radius: Theme.innerRadius, fill: Theme.fail.opacity(0.08))
            }
            Block(label: lang.t("standard error", "saída de erro"), text: process.stderr, color: Theme.fail, size: process.truncated ? .endless : .full)
            ForEach(diagnostics.filter { $0.line != nil }) { d in
                if let line = d.line, let onReveal {
                    Button(lang.t("Go to Line \(line): ", "Ir para a linha \(line): ") + d.message) { onReveal(line) }
                        .buttonStyle(.link)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                        .lineLimit(1)
                }
            }
            if finding == nil {
                ForEach(known) { GlossaryNote(entry: $0) }
            }
        }
    }
}

/// A monospaced text with a micro label on top: the input, a file, an output.
struct Block: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let label: String
    /// The file the label talks about.
    var name: String?
    let text: String
    var color: Color = Theme.text
    var size = OutputHead.Size.full

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                LabelText(label).fixedSize()
                if let name { FileName(name).textSelection(.enabled) }
            }
            if text.isEmpty {
                Text(lang.t("(empty)", "(vazio)"))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
            } else {
                OutputText(text: text, color: color, size: size)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: Theme.innerRadius)
    }
}

/// The short explanation of a known message, in the app's language.
struct GlossaryNote: View {
    let entry: GlossaryEntry
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.title).font(.system(size: max(13 * scale, Theme.minimumSize), weight: .semibold)).foregroundStyle(Theme.text)
            MarkdownText(text: entry.text, size: 13)
                .frame(maxWidth: Theme.measure * scale, alignment: .leading)
        }
    }
}

private extension Array {
    func ifEmpty(_ other: [Element]) -> [Element] { isEmpty ? other : self }
}
