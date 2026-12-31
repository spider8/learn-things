import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum StyleFigures: String, FigureGroup {
    case cascadeWinner = "cascade-winner"
    case valueStages = "value-stages"
    case inheritedLineHeight = "inherited-line-height"

    var body: some View {
        switch self {
        case .cascadeWinner: CascadeWinnerFigure()
        case .valueStages: ValueStagesFigure()
        case .inheritedLineHeight: InheritedLineHeightFigure()
        }
    }
}

/// A `div` with 10px type and a 32px heading inside it.
enum InheritedLineHeight {
    static let heading: CGFloat = 32
    /// The pixels of each line of the heading with `line-height: 150%` and with `1.5` on the `div`.
    static let fromPercent: CGFloat = 15
    static let fromNumber: CGFloat = 48
}

private struct InheritedLineHeightFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        TileGrid(minimum: 290) {
            tile("line-height: 150%", div: "150% × 10 = 15px", heading: "15px", line: InheritedLineHeight.fromPercent, tint: Theme.fail,
                 note: lang.t("The `h1` inherits the 15px: its lines overlap.", "O `h1` herda os 15px: as linhas dele se sobrepõem."))
            tile("line-height: 1.5", div: "1.5", heading: "1.5 × 32 = 48px", line: InheritedLineHeight.fromNumber, tint: Theme.pass,
                 note: lang.t("The `h1` inherits the 1.5 and multiplies its own font.", "O `h1` herda o 1.5 e multiplica a própria fonte."))
        }
    }

    private func tile(_ declaration: String, div: String, heading: String, line: CGFloat, tint: Color, note: String) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 12) {
                FigureTitle(declaration, mono: true)
                HStack(spacing: 6) {
                    ValueChip(name: "div", value: div)
                    FigureArrow()
                    ValueChip(name: "h1", value: heading, tint: tint)
                }
                .fixedSize()
                FigureNote(note)
                HeadingLines(height: line, tint: tint)
            }
        }
    }
}

/// The heading on two lines, each in the band of the height that `line-height` gave it.
private struct HeadingLines: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let height: CGFloat
    let tint: Color

    var body: some View {
        let s = scale.figureScale
        let lines = [lang.t("A heading", "Um título"), lang.t("in two lines", "em duas linhas")]
        // The glyph that spills over the top band and the bottom one is still inside the box.
        let spill = max((InheritedLineHeight.heading * 1.25 - height) / 2, 0) * s
        VStack(alignment: .leading, spacing: 0) {
            ForEach(lines.indices, id: \.self) { i in
                HStack(spacing: 8) {
                    Text(lines[i])
                        .font(.system(size: InheritedLineHeight.heading * s, weight: .bold))
                        .foregroundStyle(Theme.text)
                        .fixedSize()
                    Spacer(minLength: 0)
                    Text("\(Int(height))px")
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                        .foregroundStyle(tint)
                        .fixedSize()
                }
                .padding(.horizontal, 8)
                .frame(height: height * s)
                .background(tint.opacity(i == 0 ? 0.24 : 0.12))
            }
        }
        .padding(.vertical, spill)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("A 32px heading in two lines, each \(Int(height))px tall", "Um título de 32px em duas linhas, cada uma com \(Int(height))px de altura"))
    }
}
