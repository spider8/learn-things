import CodeCore
import LearnCore
import LearnUI
import SwiftUI

/// Um programa com a linha da vez acesa e, ao lado, o que ela faz: a memória, a pilha de chamadas,
/// o que a figura quiser. Na coluna estreita o lado desce para baixo do código.
package struct CodeStage<Side: View>: View {
    let program: String
    let line: Int?
    let fails: Bool
    let side: Side

    /// - line: a linha da vez, a contar de 1.
    /// - fails: a linha não compila, ou para o programa: ela acende em vermelho.
    package init(_ program: String, line: Int?, fails: Bool = false, @ViewBuilder side: () -> Side) {
        self.program = program
        self.line = line
        self.fails = fails
        self.side = side()
    }

    package var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 28) {
                CodeLines(program, line: line, fails: fails)
                side
            }
            VStack(spacing: 16) {
                CodeLines(program, line: line, fails: fails)
                side
            }
            VStack(spacing: 16) {
                CodeLines(program, line: line, fails: fails, size: 11)
                side
            }
            VStack(spacing: 16) {
                OverflowHorizontalScroll { CodeLines(program, line: line, fails: fails, size: 11).padding(.bottom, 10) }
                side
            }
        }
    }
}

/// O código de uma figura, colorido e numerado, com a linha da vez acesa. A faixa anda de uma linha
/// para a outra.
package struct CodeLines: View {
    @Environment(\.codeLanguage) private var language
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureAccent) private var accent
    @Environment(\.figureLine) private var current
    @Namespace private var band
    let program: String
    let line: Int?
    let fails: Bool
    let size: CGFloat

    package init(_ program: String, line: Int?, fails: Bool = false, size: CGFloat = 12.5) {
        self.program = program
        self.line = line
        self.fails = fails
        self.size = size
    }

    package var body: some View {
        let tint = fails ? Theme.fail : current ?? accent
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(Self.lines(of: program, size: size * scale.figureScale, language: language).enumerated()), id: \.offset) { index, text in
                HStack(spacing: 10) {
                    Text(verbatim: "\(index + 1)")
                        .font(Theme.scaled(size - 1.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                        .foregroundStyle(index + 1 == line ? tint : Theme.secondary)
                        .frame(minWidth: 18 * scale.figureScale, alignment: .trailing)
                    Text(text).fixedSize()
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 2.5)
                .padding(.horizontal, 6)
                .background {
                    if index + 1 == line {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(tint.opacity(0.2))
                            .overlay(alignment: .leading) { Capsule().fill(tint).frame(width: 3) }
                            .matchedGeometryEffect(id: "line", in: band)
                    }
                }
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private var spoken: String {
        let lines = program.components(separatedBy: "\n")
        guard let line, lines.indices.contains(line - 1) else { return program }
        return lang.t("Line \(line): ", "Linha \(line): ") + lines[line - 1].trimmingCharacters(in: .whitespaces)
    }

    /// Colorido inteiro e depois partido: um texto ou comentário de várias linhas não perde a cor.
    static func lines(of program: String, size: CGFloat, language: (any CodeLanguage)?) -> [AttributedString] {
        let colored = CodePalette.attributed(program, size: size, language: language)
        var lines: [AttributedString] = []
        var start = colored.startIndex
        while let end = colored[start...].characters.firstIndex(of: "\n") {
            lines.append(AttributedString(colored[start..<end]))
            start = colored.characters.index(after: end)
        }
        return lines + [AttributedString(colored[start...])]
    }
}

/// Um passo de um programa: a linha da vez, a memória depois dela, o que já saiu na tela e a nota.
package struct ProgramStep: Sendable {
    package let line: Int?
    package let memory: String
    package let output: String?
    package let fails: Bool
    package let note: String

    /// - memory: na sintaxe da cerca `memoria`, com um passo só e sem título.
    package init(line: Int?, memory: String = "", output: String? = nil, fails: Bool = false, note: String) {
        self.line = line
        self.memory = memory
        self.output = output
        self.fails = fails
        self.note = note
    }
}

/// Um programa que anda linha a linha, com a pilha, o heap e a saída ao lado. O que mudou de um passo
/// para o outro acende sozinho. Trocar de programa pede `.id(programa)`.
package struct ProgramPlayer: View {
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    let program: String
    let steps: [ProgramStep]
    private let memories: [MemoryDiagram.Step?]

    package init(_ program: String, steps: [ProgramStep]) {
        self.program = program
        self.steps = steps
        memories = steps.map { step in
            guard !step.memory.isEmpty else { return nil }
            do {
                return try MemoryDiagram(step.memory).steps.first
            } catch {
                assertionFailure("\(error)")
                return nil
            }
        }
    }

    package var body: some View {
        FigureSteps(notes: steps.map(\.note)) { step in
            CodeStage(program, line: steps[step].line, fails: steps[step].fails) {
                VStack(alignment: .leading, spacing: 12) {
                    if memories.contains(where: { $0 != nil }) {
                        reserved(memories.indices) { memory($0) } current: { memory(step) }
                    }
                    if steps.contains(where: { $0.output != nil }) {
                        reserved(steps.indices) { FigureOutput(steps[$0].output ?? "") } current: { FigureOutput(steps[step].output ?? "") }
                    }
                }
            }
        }
    }

    /// O lugar do maior dos passos: nada embaixo sobe ou desce quando se anda.
    private func reserved(_ all: Range<Int>, @ViewBuilder _ each: @escaping (Int) -> some View, @ViewBuilder current: () -> some View) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(all, id: \.self) { each($0).hidden().accessibilityHidden(true) }
            current()
        }
    }

    @ViewBuilder private func memory(_ index: Int) -> some View {
        if let memory = memories[index] {
            MemoryStepView(step: memory, size: 16.5 * scale.figureScale, showsHeap: memories.contains { !($0?.heap.isEmpty ?? true) },
                           lit: index > 0 ? Self.changes(from: memories[index - 1], to: memory) : [])
                .fixedSize()
        }
    }

    /// As variáveis e os blocos que são novos ou mudaram.
    static func changes(from old: MemoryDiagram.Step?, to new: MemoryDiagram.Step) -> Set<String> {
        func entries(_ step: MemoryDiagram.Step?) -> [String: AnyHashable] {
            var all: [String: AnyHashable] = [:]
            for frame in step?.frames ?? [] {
                for slot in frame.slots { all["\(frame.name).\(slot.name)"] = slot }
            }
            for block in step?.heap ?? [] { all[block.id] = block }
            return all
        }
        let before = entries(old)
        return Set(entries(new).filter { before[$0.key] != $0.value }.keys)
    }
}

/// O que o programa já escreveu, como num terminal.
package struct FigureOutput: View {
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    let text: String
    let title: String?

    package init(_ text: String, title: String? = nil) {
        self.text = text
        self.title = title
    }

    package var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(title ?? lang.t("Output", "Saída"))
            Text(verbatim: text.isEmpty ? " " : text)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                .foregroundStyle(Theme.text)
                .fixedSize()
                .frame(minWidth: 150, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline))
        }
        .accessibilityElement(children: .combine)
    }
}
