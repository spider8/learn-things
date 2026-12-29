import LearnUI
import SwiftUI

// Páginas de 8 KB em tamanho pequeno, para figuras que mostram uma tabela inteira.

/// O que ocupa uma faixa de uma página, de baixo para cima.
enum PageInk { case live, dead, image }

/// Uma página como um azulejo com o número embaixo.
struct PageTile: View {
    @Environment(\.textScale) private var scale
    let number: Int
    /// Faixas em frações da altura, a partir do fundo.
    var bands: [(ink: PageInk, share: Double)] = [(.live, 1)]
    var tint = TokenPalette.identifier
    var lit = false
    var size = CGSize(width: 34, height: 40)

    var body: some View {
        let s = scale.figureScale, shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        VStack(spacing: 3) {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                ForEach(bands.indices.reversed(), id: \.self) { i in
                    ink(bands[i].ink).frame(height: size.height * s * bands[i].share)
                }
            }
            .frame(width: size.width * s, height: size.height * s)
            .background(Theme.fill)
            .clipShape(shape)
            .overlay(shape.strokeBorder(tint.opacity(lit ? 1 : 0.45), lineWidth: lit ? 1.8 : 1))
            Text("\(number)")
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: lit ? .bold : .regular, design: .monospaced))
                .foregroundStyle(lit ? tint : Theme.secondary)
        }
    }

    @ViewBuilder private func ink(_ ink: PageInk) -> some View {
        switch ink {
        case .live: tint.opacity(0.35)
        case .dead: Stripes(tint: Theme.tertiary)
        case .image: tint.opacity(0.75)
        }
    }
}

/// Um arquivo inteiro: uma célula por página, na ordem do arquivo. As que o sistema recebeu de volta ficam pontilhadas.
struct PageField: View {
    @Environment(\.textScale) private var scale
    struct Cell: Equatable {
        var live: Double
        var dead: Double = 0
    }

    let cells: [Cell]
    /// Quantas páginas o arquivo já teve.
    var once = 0
    var columns = 23
    var tint = TokenPalette.identifier

    static let live = 0.7
    private static let cell = CGSize(width: 10, height: 12)
    private static let gap: CGFloat = 2

    var body: some View {
        let s = scale.figureScale, total = max(once, cells.count), rows = (total + columns - 1) / columns
        let step = CGSize(width: (Self.cell.width + Self.gap) * s, height: (Self.cell.height + Self.gap) * s)
        Canvas { context, _ in
            for i in 0..<total {
                let rect = CGRect(x: CGFloat(i % columns) * step.width + 0.5, y: CGFloat(i / columns) * step.height + 0.5,
                                  width: Self.cell.width * s - 1, height: Self.cell.height * s - 1)
                let shape = Path(roundedRect: rect, cornerRadius: 2 * s)
                guard i < cells.count else {
                    context.stroke(shape, with: .color(Theme.tertiary.opacity(0.35)), style: StrokeStyle(lineWidth: 1, dash: [1.5, 2]))
                    continue
                }
                var inside = context
                inside.clip(to: shape)
                let dead = rect.height * cells[i].dead, live = rect.height * cells[i].live
                inside.fill(Path(CGRect(x: rect.minX, y: rect.maxY - live, width: rect.width, height: live)), with: .color(tint.opacity(Self.live)))
                inside.fill(Path(CGRect(x: rect.minX, y: rect.maxY - live - dead, width: rect.width, height: dead)), with: .color(Theme.tertiary.opacity(0.45)))
                context.stroke(shape, with: .color(cells[i].live + cells[i].dead == 0 ? tint.opacity(0.7) : .clear), lineWidth: 1)
            }
        }
        .frame(width: CGFloat(columns) * step.width, height: CGFloat(rows) * step.height)
        .accessibilityHidden(true)
    }
}

/// A legenda de uma cor ou de um tracejado do desenho.
struct FigureKey: View {
    @Environment(\.textScale) private var scale
    enum Swatch { case fill(Color), outline(Color), dashed(Color), stripes(Color) }
    let swatch: Swatch
    let text: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        HStack(spacing: 5) {
            Group {
                switch swatch {
                case .fill(let color): shape.fill(color)
                case .outline(let color): shape.strokeBorder(color)
                case .dashed(let color): shape.strokeBorder(color, style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                case .stripes(let color): Stripes(tint: color, spacing: 4).clipShape(shape)
                }
            }
            .frame(width: 11 * scale.figureScale, height: 11 * scale.figureScale)
            FigureNote(text).fixedSize()
        }
        .accessibilityElement(children: .combine)
    }
}
