import EditorCore
import LearnCore
import LearnUI
import SwiftUI

/// The interactive figures of parts 3 and 4. The course's other ones are in `EditorFigure`.
enum CommandFigure: String, FigureGroup {
    case walkerSteps = "walker-steps", walkerCodes = "walker-codes", wordStops = "word-stops"
    case bracketDepth = "bracket-depth", textObjectLab = "text-object-lab", commandReader = "command-reader"
    case undoStacks = "undo-stacks", undoTree = "undo-tree", dotRepeats = "dot-repeats", safeSave = "safe-save"

    var body: some View {
        switch self {
        case .walkerSteps: WalkerStepsFigure()
        case .walkerCodes: WalkerCodesFigure()
        case .wordStops: WordStopsFigure()
        case .bracketDepth: BracketDepthFigure()
        case .textObjectLab: TextObjectLabFigure()
        case .commandReader: CommandReaderFigure()
        case .undoStacks: UndoStacksFigure()
        case .undoTree: UndoTreeFigure()
        case .dotRepeats: DotRepeatsFigure()
        case .safeSave: SafeSaveFigure()
        }
    }
}

/// A letter of the text in a slot that can be clicked. With no letter, it is the end of the line.
struct LetterCell: View {
    enum Cursor { case none, solid, hollow }

    let char: Character?
    var tint: Color?
    var cursor = Cursor.none
    let width: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: min(width * 0.2, Theme.chipRadius), style: .continuous)
        Text(char.map(visibleGlyph) ?? " ")
            .font(.system(size: max(width * 0.62, Theme.minimumSize), weight: .medium, design: .monospaced))
            .foregroundStyle(cursor == .solid ? Color.white : char == " " ? Theme.secondary : Theme.text)
            .frame(width: width, height: width * 1.3)
            .background {
                if cursor == .solid { shape.fill(CourseID.editor.color) } else { shape.fill((tint ?? .clear).opacity(0.24)) }
            }
            .background(Theme.fill, in: shape)
            .overlay {
                if char == nil {
                    shape.strokeBorder(Theme.tertiary.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                } else if cursor == .hollow {
                    shape.strokeBorder(FigureInk.verb, lineWidth: 2)
                }
            }
            .contentShape(Rectangle())
    }
}

/// A grid of letters at the largest slot width that fits.
struct FittingCells<Content: View>: View {
    @Environment(\.textScale) private var scale
    let widths: [CGFloat]
    @ViewBuilder let content: (CGFloat) -> Content

    var body: some View {
        let s = scale.figureScale
        ViewThatFits(in: .horizontal) {
            ForEach(Array((widths.map { ($0 * s).rounded() } + widths.suffix(1)).enumerated()), id: \.offset) { content($0.element) }
        }
    }
}

/// The little square of a color with its role written.
struct InkLegend: View {
    @Environment(\.textScale) private var scale
    let items: [(Color, String)]

    var body: some View {
        FlowLayout(spacing: 12) {
            ForEach(items, id: \.1) { tint, name in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 3).fill(tint.opacity(0.4)).stroke(tint, lineWidth: 1).frame(width: 11, height: 11)
                    Text(name).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary).fixedSize()
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// A key the learner presses.
struct KeyChoice: View {
    let key: String
    var tint: Color?
    var size: CGFloat = 15
    let action: () -> Void

    var body: some View {
        Button(action: action) { Keycap(key: key, tint: tint, size: size).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .accessibilityLabel(key)
            .accessibilityAddTraits(tint == nil ? [] : .isSelected)
    }
}
