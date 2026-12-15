import LearnCore
import LearnUI
import SwiftUI

/// Dois painéis separados por um traço, como `.duo` do guia: lado a lado, ou um embaixo do outro
/// quando o diagrama tem menos de `stackBelow` pontos. `split` é a fração da largura que fica com
/// o da esquerda.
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

/// Duas colunas com a altura da mais alta, ou empilhadas. É um layout só para os dois casos: a
/// janela muda de tamanho e o diagrama não perde o passo em que está.
struct Columns: Layout {
    enum Split {
        case fraction(CGFloat), leading(CGFloat), trailing(CGFloat)
    }

    var split = Split.fraction(0.5)
    var spacing: CGFloat = 14
    var stacked = false
    /// Empilhada, a segunda coluna vem em cima.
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

/// Um traço pontilhado ao longo do lado maior do espaço que recebe.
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
