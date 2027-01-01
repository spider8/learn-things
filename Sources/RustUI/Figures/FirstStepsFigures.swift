import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// The figures of "Hello, compiler".
enum FirstStepsFigures: String, FigureGroup {
    case pipeline = "compile-pipeline"
    case anatomy = "error-anatomy"

    var body: some View {
        switch self {
        case .pipeline: PipelineFigure()
        case .anatomy: AnatomyFigure()
        }
    }
}

// MARK: - The stages of compilation

/// A program with three errors, fixed one by one, and what rustc says about each version. The test
/// compiles all four.
nonisolated enum PipelineSteps {
    struct Version {
        let source: String
        /// The line of the current error.
        let line: Int?
        /// How far the program gets: the index of the stage that rejects it, or 6 if it reaches the end.
        let stage: Int
        /// The first line of the message, or what the program prints.
        let answer: String
    }

    static func word(_ lang: AppLanguage) -> String { lang.t("hi", "oi") }

    static func versions(_ lang: AppLanguage) -> [Version] {
        let word = word(lang)
        func program(value: String, copy: String = "s", close: String = ")") -> String {
            """
            fn main() {
                let s = String::from("\(word)");
                let t = \(copy);
                let n: i32 = \(value);
                println!("{s} {n}"\(close);
                println!("{t}");
            }
            """
        }
        return [
            Version(source: program(value: #""7""#, close: ""), line: 5, stage: 0, answer: "error: mismatched closing delimiter: `}`"),
            Version(source: program(value: #""7""#), line: 4, stage: 2, answer: "error[E0308]: mismatched types"),
            Version(source: program(value: "7"), line: 5, stage: 3, answer: "error[E0382]: borrow of moved value: `s`"),
            Version(source: program(value: "7", copy: "s.clone()"), line: nil, stage: 6, answer: "\(word) 7\n\(word)\n"),
        ]
    }
}

private struct PipelineFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var version = 0
    /// Which stage the light has reached in this compilation.
    @State private var reached = 0

    private var versions: [PipelineSteps.Version] { PipelineSteps.versions(lang) }
    private var current: PipelineSteps.Version { versions[version] }

    var body: some View {
        VStack(spacing: 16) {
            CodeLines(current.source, line: current.line, fails: true)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 0) { ForEach(stages.indices, id: \.self) { column($0) } }
                VStack(alignment: .leading, spacing: 0) { ForEach(stages.indices, id: \.self) { row($0) } }
            }
            .moves(reached, .easeOut(duration: 0.25))
            RustcSays(outcome(version), reserving: versions.indices.map(outcome))
                .opacity(reached == current.stage ? 1 : 0)
            FigureNote(notes[version], reserving: notes, lines: .center).frame(maxWidth: 560)
            HStack(spacing: 10) {
                Button(lang.t("Fix this error and compile", "Consertar este erro e compilar")) { version += 1 }
                    .buttonStyle(.borderedProminent)
                    .disabled(version == versions.count - 1)
                Button(lang.t("Start over", "Recomeçar")) { version = 0 }.disabled(version == 0)
            }
            .figureControls()
        }
        .task(id: version) { await travel() }
    }

    /// The light moves from stage to stage up to the one that rejects the program.
    private func travel() async {
        guard reached != current.stage else { return }
        guard !still else { reached = current.stage; return }
        reached = 0
        while reached < current.stage {
            try? await Task.sleep(for: .milliseconds(260))
            if Task.isCancelled { return }
            reached += 1
        }
    }

    private func outcome(_ version: Int) -> RustcSays.Outcome {
        let it = versions[version]
        return it.stage < stages.count ? .fails(it.answer) : .compiles(lang.t("The executable is ready. It prints `hi 7` and `hi`.", "O executável ficou pronto. Ele imprime `oi 7` e `oi`."))
    }

    private var stages: [(name: String, looks: String)] {
        [
            (lang.t("syntax", "sintaxe"), lang.t("reads the text", "lê o texto")),
            (lang.t("names", "nomes"), lang.t("macros, `use`", "macros, `use`")),
            (lang.t("types", "tipos"), lang.t("every expression", "cada expressão")),
            (lang.t("ownership", "posse"), lang.t("moves, borrows", "moves, empréstimos")),
            (lang.t("machine code", "código"), lang.t("LLVM optimizes", "o LLVM otimiza")),
            (lang.t("linking", "ligação"), lang.t("one file", "um arquivo só")),
        ]
    }

    private var notes: [String] {
        [
            lang.t("Three mistakes, one message. With a parenthesis missing, `rustc` cannot even tell where each statement ends, and stops at the first stage.",
                   "Três erros, uma mensagem. Com um parêntese faltando, o `rustc` nem sabe onde cada instrução acaba, e para na primeira etapa."),
            lang.t("Now the text makes sense, and the types get checked: `\"7\"` is text, not an `i32`. There is still a mistake that nobody has mentioned.",
                   "Agora o texto faz sentido, e os tipos são conferidos: `\"7\"` é texto, não um `i32`. Ainda há um erro que ninguém citou."),
            lang.t("Ownership is only checked once every type is right. It is an old mistake that shows up now, not one your fix created.",
                   "A posse só é conferida quando todos os tipos estão certos. É um erro antigo que aparece agora, e não um que o seu conserto criou."),
            lang.t("Nothing was refused. From here on `rustc` writes machine code and puts it together with the standard library in one file.",
                   "Nada foi recusado. Daqui em diante o `rustc` escreve o código de máquina e o junta à biblioteca padrão num arquivo só."),
        ]
    }

    // MARK: One stage

    private func mark(_ index: Int) -> (symbol: String, tint: Color) {
        if index == reached, index == current.stage { return ("xmark.circle.fill", Theme.fail) }
        return index < reached ? ("checkmark.circle.fill", Theme.pass) : ("circle.dashed", Theme.tertiary)
    }

    private func dot(_ index: Int) -> some View {
        let mark = mark(index)
        return Image(systemName: mark.symbol).accessibilityRemoveTraits(.isSelected)
            .font(Theme.scaled(20, scale: scale, maxFactor: 1.4, weight: .medium))
            .foregroundStyle(mark.tint)
            .contentTransition(.opacity)
            .frame(width: 28 * scale.figureScale, height: 28 * scale.figureScale)
    }

    private func line(after index: Int) -> some View { Rectangle().fill(index < reached ? Theme.pass : Theme.progressTrack) }

    private func words(_ index: Int, lines: HorizontalAlignment) -> some View {
        VStack(alignment: lines, spacing: 1) {
            FigureTitle(stages[index].name, color: index <= reached ? Theme.text : Theme.secondary)
            FigureNote(stages[index].looks, lines: lines == .center ? .center : .leading)
        }
    }

    private func column(_ index: Int) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 2) {
                line(after: index - 1).frame(height: 2).opacity(index == 0 ? 0 : 1)
                dot(index)
                line(after: index).frame(height: 2).opacity(index == stages.count - 1 ? 0 : 1)
            }
            words(index, lines: .center)
        }
        .frame(width: 112 * scale.figureScale)
        .accessibilityElement(children: .combine)
    }

    private func row(_ index: Int) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 2) {
                dot(index)
                if index < stages.count - 1 { line(after: index).frame(width: 2, height: 14) }
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                FigureTitle(stages[index].name, color: index <= reached ? Theme.text : Theme.secondary)
                FigureNote(stages[index].looks)
            }
            .padding(.top, 5)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The parts of a message

/// The rustc message for `prinltn!`, split by what each passage says. The test checks it against rustc's.
nonisolated enum AnatomySteps {
    static func source(_ lang: AppLanguage) -> String {
        "fn main() {\n    prinltn!(\"\(lang.t("Hello!", "Olá!"))\");\n}\n"
    }

    /// The four parts, in order: what, where, the snippet, the fix. The note about where the
    /// similar macro was defined is left out.
    static func parts(_ lang: AppLanguage) -> [String] {
        let text = lang.t("Hello!", "Olá!")
        return [
            "error: cannot find macro `prinltn` in this scope",
            " --> main.rs:2:5",
            "  |\n2 |     prinltn!(\"\(text)\");\n  |     ^^^^^^^\n  |",
            "help: a macro with a similar name exists\n  |\n2 -     prinltn!(\"\(text)\");\n2 +     println!(\"\(text)\");\n  |",
        ]
    }
}

private struct AnatomyFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var chosen = 0

    var body: some View {
        let parts = AnatomySteps.parts(lang)
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                message(parts, size: 12)
                message(parts, size: 10.5)
                ScrollView(.horizontal) { message(parts, size: 10.5) }.scrollIndicators(.never)
            }
            FigureNote(notes[chosen], color: Theme.text, reserving: notes, lines: .center).frame(maxWidth: 540)
        }
        .moves(chosen, .smooth(duration: 0.2))
    }

    private func message(_ parts: [String], size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(parts.indices, id: \.self) { part(parts[$0], at: $0, size: size) }
        }
        .fixedSize()
    }

    private func part(_ text: String, at index: Int, size: CGFloat) -> some View {
        let lit = index == chosen
        return Button { chosen = index } label: {
            Text(verbatim: text)
                .font(Theme.scaled(size, scale: scale, maxFactor: 1.4, design: .monospaced))
                .foregroundStyle(lit ? Theme.text : Theme.secondary)
                .padding(.leading, 24 * scale.figureScale)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .topLeading) {
                    Text(verbatim: "\(index + 1)")
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .bold))
                        .foregroundStyle(tints[index])
                        .frame(width: 18 * scale.figureScale, height: 18 * scale.figureScale)
                        .background(tints[index].opacity(lit ? 0.3 : 0.12), in: .circle)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(tints[index].opacity(lit ? 0.14 : 0), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(text)
        .accessibilityHint(MarkdownText.plain(notes[index]))
        .accessibilityAddTraits(lit ? .isSelected : [])
    }

    private var tints: [Color] { [Theme.fail, TokenPalette.identifier, Theme.warn, Theme.pass] }

    private var notes: [String] {
        [
            lang.t("**What went wrong**, in one sentence: there is no macro with that name here. When there is a code, such as `E0382`, it comes in this line.",
                   "**O que deu errado**, numa frase: não existe uma macro com esse nome aqui. Quando há um código, como `E0382`, ele vem nesta linha."),
            lang.t("**Where**: file, line and column. Line 2, column 5 is the `p` of `prinltn`.",
                   "**Onde**: arquivo, linha e coluna. A linha 2, coluna 5, é o `p` de `prinltn`."),
            lang.t("**The code**, with the place underlined. In longer messages, each underline has a label that says what that part is doing there.",
                   "**O trecho**, com o lugar sublinhado. Nas mensagens maiores, cada sublinhado tem um rótulo que diz o papel daquela parte."),
            lang.t("**A suggestion**: the compiler found a name that looks like yours and shows the line with `-` taken out and the one with `+` put in.",
                   "**Um conserto**: o compilador achou um nome parecido e mostra a linha que sai, com `-`, e a que entra, com `+`."),
        ]
    }
}
