import CodeUI
import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// The stages of `go build` and the semicolons it adds on its own.
enum BuildFigures: String, FigureGroup {
    case pipeline = "build-pipeline"
    case semicolons = "semicolon-insertion"

    var body: some View {
        switch self {
        case .pipeline: BuildPipelineFigure()
        case .semicolons: SemicolonFigure()
        }
    }
}

// MARK: - As etapas

private struct BuildPipelineFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var chosen = BuildPipeline.right

    private var build: BuildPipeline { photographed.map { BuildPipeline.allCases[min($0, 3)] } ?? chosen }

    private var names: [(name: String, detail: String)] {
        [
            (lang.t("Syntax", "Sintaxe"), lang.t("braces, parentheses, the form of each statement", "chaves, parênteses, a forma de cada comando")),
            (lang.t("Names and types", "Nomes e tipos"), lang.t("does each name exist, is it used, do the values fit?", "cada nome existe, é usado, os valores combinam?")),
            (lang.t("Machine code", "Código de máquina"), lang.t("one package at a time, kept in a cache", "um pacote por vez, guardado num cache")),
            (lang.t("Linking", "Ligação"), lang.t("your code, the packages it uses and the runtime", "o seu código, os pacotes que ele usa e o runtime")),
        ]
    }

    private func label(_ build: BuildPipeline) -> String {
        switch build {
        case .right: lang.t("right", "certo")
        case .brace: lang.t("brace below", "chave embaixo")
        case .unused: lang.t("no use", "sem uso")
        case .extraImport: lang.t("extra import", "import a mais")
        }
    }

    var body: some View {
        let build = build
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Program", "Programa"), selection: Binding(get: { build }, set: { chosen = $0 }), options: BuildPipeline.allCases.map { ($0, label($0)) })
            // Room for the largest program: switching from one to another doesn't push the chapter text.
            ZStack(alignment: .top) {
                ForEach(BuildPipeline.allCases, id: \.self) { stages($0).hidden().accessibilityHidden(true) }
                stages(build)
            }
            executable(build)
            FigureNote(note(build), reserving: BuildPipeline.allCases.map(note), lines: .center).frame(maxWidth: 520)
        }
        .glides(build, over: 0.35)
    }

    private func stages(_ build: BuildPipeline) -> some View {
        CodeStage(build.program(lang).code, line: build.line, fails: true) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(0..<4, id: \.self) { index in stage(index, build) }
            }
            .frame(width: 330 * scale.figureScale, alignment: .leading)
        }
    }

    private func stage(_ index: Int, _ build: BuildPipeline) -> some View {
        let passed = index < build.passed, failed = index == build.passed
        let tint = passed ? Theme.pass : failed ? Theme.fail : Theme.tertiary
        let side = 22 * scale.figureScale
        return HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 0) {
                Image(systemName: passed ? "checkmark" : failed ? "xmark" : "\(index + 1).circle").accessibilityRemoveTraits(.isSelected)
                    .font(.system(size: 11 * scale.figureScale, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: side, height: side)
                    .background(tint.opacity(passed || failed ? 0.18 : 0.06), in: Circle())
                    .contentTransition(.opacity)
                if index < 3 {
                    Rectangle().fill(passed ? Theme.pass.opacity(0.5) : Theme.tertiary.opacity(0.3)).frame(width: 2).frame(minHeight: 12)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: names[index].name)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold))
                    .foregroundStyle(passed || failed ? Theme.text : Theme.tertiary)
                Text(verbatim: failed ? build.message ?? "" : names[index].detail)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: failed ? .monospaced : .default))
                    .foregroundStyle(failed ? Theme.fail : passed ? Theme.secondary : Theme.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, 9)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    /// The finished file, with the parts to scale, or its placeholder.
    private func executable(_ build: BuildPipeline) -> some View {
        let parts: [(name: String, bytes: Int, tint: Color)] = [
            (lang.t("your code", "seu código"), BuildPipeline.mine, GoInk.now),
            (lang.t("runtime", "runtime"), BuildPipeline.runtime, GoInk.function),
            (lang.t("fmt and others", "fmt e outros"), BuildPipeline.packages, GoInk.value),
            (lang.t("tables and data", "tabelas e dados"), BuildPipeline.tables, GoInk.type),
            (lang.t("symbols", "símbolos"), BuildPipeline.symbols, GoInk.spare),
        ]
        let ready = build == .right
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: ready ? "doc.fill" : "doc").foregroundStyle(ready ? Theme.text : Theme.tertiary)
                Text(verbatim: "hello").font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                Text(verbatim: ready ? "\(lang.decimal(2.43, 2)) MB" : lang.t("doesn't exist", "não existe"))
                    .foregroundStyle(Theme.secondary)
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            .opacity(ready ? 1 : 0.7)
            GeometryReader { proxy in
                let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                if ready {
                    HStack(spacing: 1) {
                        ForEach(parts, id: \.name) { part in
                            // Your code doesn't reach one pixel: the sliver is the smallest visible mark.
                            Rectangle().fill(part.tint.opacity(0.6)).frame(width: max((proxy.size.width - 8) * CGFloat(part.bytes) / CGFloat(BuildPipeline.total), 3))
                        }
                    }
                    .clipShape(shape)
                    .transition(.opacity)
                } else {
                    shape.strokeBorder(Theme.tertiary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 4])).transition(.opacity)
                }
            }
            .frame(height: 26 * scale.figureScale)
            FlowLayout(spacing: 12) {
                ForEach(parts, id: \.name) { part in
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 2).fill(part.tint.opacity(0.7)).frame(width: 9, height: 9)
                        Text(verbatim: part.name)
                        Text(verbatim: size(part.bytes)).foregroundStyle(Theme.text).fontWeight(.semibold)
                    }
                    .fixedSize()
                }
            }
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
            .foregroundStyle(Theme.secondary)
            .opacity(ready ? 1 : 0)
        }
        .frame(maxWidth: 560 * scale.figureScale)
        .accessibilityElement(children: .combine)
    }

    private func size(_ bytes: Int) -> String { bytes < 1000 ? "\(bytes) B" : "\((bytes + 500) / 1000) KB" }

    private func note(_ build: BuildPipeline) -> String {
        switch build {
        case .right: lang.t("The four stages pass, and the file is ready. Your `main` is 112 bytes of it: the rest is what lets it run on its own.",
                            "As quatro etapas passam, e o arquivo sai. A sua `main` são 112 bytes dele: o resto é o que o deixa rodar sozinho.")
        case .brace: lang.t("It stops at the first stage: the compiler can't even read the program to the end.", "Para na primeira etapa: o compilador nem consegue ler o programa até o fim.")
        case .unused: lang.t("The form is right, but `total` is never used. No machine code is generated.", "A forma está certa, mas `total` nunca é usado. Nenhum código de máquina é gerado.")
        case .extraImport: lang.t("Same stage, another name with no use: this time, a package.", "A mesma etapa, outro nome sem uso: desta vez, um pacote.")
        }
    }
}

// MARK: - The semicolons

private struct SemicolonFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var chosen = SemicolonSketch.brace
    @State private var mended = false

    var body: some View {
        let sketch = photographed.map { SemicolonSketch.allCases[min($0 / 2, 2)] } ?? chosen, fixed = photographed.map { !$0.isMultiple(of: 2) } ?? mended
        let code = sketch.program(fixed: fixed, lang).code
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Snippet", "Trecho"), selection: Binding(get: { sketch }, set: { chosen = $0; mended = false }), options: [
                (.brace, lang.t("brace below", "chave embaixo")), (.elseBelow, lang.t("else below", "else embaixo")), (.comma, lang.t("no comma", "sem vírgula")),
            ])
            ZStack(alignment: .topLeading) {
                ForEach(SemicolonSketch.allCases, id: \.self) { lines($0.program(fixed: false, lang).code, broken: nil).hidden().accessibilityHidden(true) }
                lines(code, broken: fixed ? nil : sketch.broken)
            }
            Button(fixed ? lang.t("Break it again", "Estragar de novo") : lang.t("Fix it", "Consertar")) { mended.toggle() }.figureControls()
            FigureNote(note(sketch, fixed), reserving: SemicolonSketch.allCases.flatMap { [note($0, false), note($0, true)] }, lines: .center).frame(maxWidth: 520)
        }
        .glides(code, over: 0.25)
    }

    private func lines(_ code: String, broken: Int?) -> some View {
        let size = 14 * scale.figureScale
        let triggers = SemicolonSketch.triggers(in: code)
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(code.components(separatedBy: "\n").enumerated()), id: \.offset) { index, line in
                let bad = broken == index + 1, tint = bad ? Theme.fail : Theme.tertiary
                HStack(spacing: 0) {
                    Text(verbatim: "\(index + 1)")
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                        .foregroundStyle(Theme.tertiary)
                        .frame(width: 26 * scale.figureScale, alignment: .leading)
                    let trigger = triggers[index]
                    GoSnippet.text(String(line.dropLast(trigger?.count ?? 0)), size)
                    if let trigger {
                        GoSnippet.text(trigger, size)
                            .background((bad ? Theme.fail : GoInk.now).opacity(bad ? 0.3 : 0.18), in: RoundedRectangle(cornerRadius: 3))
                        Text(verbatim: ";")
                            .font(.system(size: size, weight: .bold, design: .monospaced))
                            .foregroundStyle(tint)
                            .padding(.horizontal, 5)
                            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(tint.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [3, 2])))
                            .padding(.leading, 5)
                    }
                }
                .fixedSize()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(zip(code.components(separatedBy: "\n"), triggers).map { $0 + ($1 == nil ? "" : ";") }.joined(separator: "\n"))
    }

    private func note(_ sketch: SemicolonSketch, _ fixed: Bool) -> String {
        switch (sketch, fixed) {
        case (.brace, false): lang.t("Line 1 ends in `)`, and gets a `;`. The function ends there, and the brace below belongs to nobody.",
                                     "A linha 1 termina em `)`, e ganha um `;`. A função acaba ali, e a chave de baixo não é de ninguém.")
        case (.brace, true): lang.t("Now line 1 ends in `{`, which is not on the list. The `;` is gone.", "Agora a linha 1 termina em `{`, que não está na lista. O `;` sumiu.")
        case (.elseBelow, false): lang.t("Line 3 ends in `}`, and gets a `;`. The `if` ends there, and the `else` is left alone.", "A linha 3 termina em `}`, e ganha um `;`. O `if` acaba ali, e o `else` sobra sozinho.")
        case (.elseBelow, true): lang.t("With the `else` right after it, the `}` is no longer the end of the line.", "Com o `else` logo depois, o `}` deixa de ser o fim da linha.")
        case (.comma, false): lang.t("Line 3 ends in a text, and gets a `;` in the middle of the parentheses.", "A linha 3 termina num texto, e ganha um `;` no meio dos parênteses.")
        case (.comma, true): lang.t("The comma is not on the list: with it at the end, no `;` comes in.", "A vírgula não está na lista: com ela no fim, nenhum `;` entra.")
        }
    }
}
