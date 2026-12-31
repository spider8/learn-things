import CodeCore
import LearnCore
import LearnUI
import SwiftUI

/// A program with the current line highlighted and, beside it, what it does: memory, the call
/// stack, whatever the figure wants. In a narrow column the side goes below the code.
package struct CodeStage<Side: View>: View {
    let program: String
    let line: Int?
    let fails: Bool
    let side: Side

    /// - line: the current line, counting from 1.
    /// - fails: the line doesn't compile, or stops the program: it is highlighted in red.
    package init(_ program: String, line: Int?, fails: Bool = false, @ViewBuilder side: () -> Side) {
        self.program = program
        self.line = line
        self.fails = fails
        self.side = side()
    }

    package var body: some View {
        BesideOrBelow {
            ViewThatFits(in: .horizontal) {
                CodeLines(program, line: line, fails: fails)
                CodeLines(program, line: line, fails: fails, size: 11)
                OverflowHorizontalScroll { CodeLines(program, line: line, fails: fails, size: 11).padding(.bottom, 10) }
            }
            side
        }
    }
}

/// Two blocks side by side, or one below the other when the width isn't enough. A `ViewThatFits`
/// would build the code's side once per option, and it keeps the drawing of all the steps:
/// increasing the type size froze the app.
private struct BesideOrBelow: Layout {
    struct Cache {
        var natural: [CGFloat]?
        var heights: [CGFloat: [CGSize]] = [:]
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) { cache = Cache() }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let frames = frames(proposal.width, subviews, &cache)
        return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        // The offered width, not the one that fit in it: a rounding would change the arrangement
        // between measuring and placing.
        for (view, frame) in zip(subviews, frames(proposal.width, subviews, &cache)) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: .init(frame.size))
        }
    }

    private func frames(_ width: CGFloat?, _ subviews: Subviews, _ cache: inout Cache) -> [CGRect] {
        let natural = cache.natural ?? subviews.map { $0.sizeThatFits(.unspecified).width }
        cache.natural = natural
        guard natural.count == 2 else { return [] }
        let width = width ?? natural[0] + 28 + natural[1]
        let beside = natural[0] + 28 + natural[1] <= width
        let sizes = cache.heights[width] ?? zip(subviews, [beside ? width - 28 - natural[1] : width, beside ? natural[1] : width]).map {
            $0.sizeThatFits(.init(width: $1, height: nil))
        }
        cache.heights[width] = sizes
        if beside {
            return [CGRect(origin: .zero, size: sizes[0]), CGRect(origin: CGPoint(x: sizes[0].width + 28, y: 0), size: sizes[1])]
        }
        let widest = max(sizes[0].width, sizes[1].width)
        return [CGRect(origin: CGPoint(x: (widest - sizes[0].width) / 2, y: 0), size: sizes[0]),
                CGRect(origin: CGPoint(x: (widest - sizes[1].width) / 2, y: sizes[0].height + 16), size: sizes[1])]
    }

    // Without this, SwiftUI lays everything out again to look for an alignment nobody uses.
    func explicitAlignment(of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGFloat? { nil }
    func explicitAlignment(of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGFloat? { nil }
}

/// A figure's code, colored and numbered, with the current line highlighted. The band moves from
/// one line to another.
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

    /// Colored whole and then split: a multi-line string or comment doesn't lose its color.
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

/// A step of a program: the current line, the memory after it, what has already come out on screen,
/// and the note.
package struct ProgramStep: Sendable {
    package let line: Int?
    package let memory: String
    package let output: String?
    package let fails: Bool
    package let note: String

    /// - memory: in the syntax of the `memoria` fence, with a single step and no title.
    package init(line: Int?, memory: String = "", output: String? = nil, fails: Bool = false, note: String) {
        self.line = line
        self.memory = memory
        self.output = output
        self.fails = fails
        self.note = note
    }
}

/// A program that advances line by line, with the stack, the heap, and the output beside it. What
/// changed from one step to the other is highlighted by itself. Switching programs requires
/// `.id(programa)`.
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

    /// The room of the largest of the steps: nothing below goes up or down when stepping.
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

    /// The variables and blocks that are new or changed.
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

/// What the program has written so far, as in a terminal.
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
