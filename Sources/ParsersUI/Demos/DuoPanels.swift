import LearnCore
import LearnUI
import SwiftUI

/// Two panels separated by a rule, like the guide's `.duo`: side by side, or one below the other
/// when the diagram is under `stackBelow` points. `split` is the fraction of the width the left one
/// gets.
struct DuoPanels<Leading: View, Trailing: View>: View {
    @Environment(\.demoRoom) private var room
    var split: CGFloat = 0.5
    var stackBelow: CGFloat = 480
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        let stacked = room < stackBelow
        Columns(split: .fraction(split), spacing: 0, stacked: stacked) {
            VStack(alignment: .leading, spacing: 10) { leading }
                .padding(stacked ? .bottom : .trailing, 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            VStack(alignment: .leading, spacing: 10) { trailing }
                .padding(stacked ? .top : .leading, 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .overlay(alignment: .topLeading) {
                    DashedRule().frame(width: stacked ? nil : 1, height: stacked ? 1 : nil)
                }
        }
    }
}

/// Two columns with the height of the taller one, or stacked. It's a single layout for both cases:
/// the window resizes and the diagram doesn't lose the step it's on.
struct Columns: Layout {
    enum Split {
        case fraction(CGFloat), leading(CGFloat), trailing(CGFloat)
    }

    var split = Split.fraction(0.5)
    var spacing: CGFloat = 14
    var stacked = false
    /// When stacked, the second column goes on top.
    var trailingFirst = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 600
        let heights = heights(subviews, width: width)
        let height = stacked ? heights.reduce(0, +) + spacing * CGFloat(max(0, heights.count - 1)) : heights.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = widths(bounds.width)
        let heights = heights(subviews, width: bounds.width)
        var origin = bounds.origin
        for i in stacked && trailingFirst ? subviews.indices.reversed() : Array(subviews.indices) {
            let height = stacked ? heights[i] : bounds.height
            subviews[i].place(at: origin, proposal: ProposedViewSize(width: widths[i], height: height))
            if stacked { origin.y += height + spacing } else { origin.x += widths[i] + spacing }
        }
    }

    private func widths(_ width: CGFloat) -> [CGFloat] {
        if stacked { return [width, width] }
        let room = max(0, width - spacing)
        let first = switch split {
        case .fraction(let part): room * part
        case .leading(let fixed): min(fixed, room)
        case .trailing(let fixed): max(0, room - fixed)
        }
        return [first, room - first]
    }

    private func heights(_ subviews: Subviews, width: CGFloat) -> [CGFloat] {
        zip(subviews, widths(width)).map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }
    }
}

/// A dotted rule along the longer side of the space it gets.
struct DashedRule: View {
    var color = Theme.hairline

    var body: some View {
        Line().stroke(color, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { p in
                if rect.width > rect.height {
                    p.move(to: CGPoint(x: rect.minX, y: rect.midY))
                    p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
                } else {
                    p.move(to: CGPoint(x: rect.midX, y: rect.minY))
                    p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
                }
            }
        }
    }
}
