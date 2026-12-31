import LearnCore
import LearnUI
import SwiftUI

/// The height of a line with three Times sizes in it, in WebKit's math. The test compares it with the engine.
struct LineAnatomy {
    enum Height: CaseIterable { case normal, tight, loose, fixed, crushed }

    struct Piece {
        let text: String
        let size: Double
        let x: Double
        let width: Double
        /// How far the font goes up and down.
        let ascent: Double, descent: Double
        /// How far the piece reaches in the line, with half the leading on each side.
        let above: Double, below: Double
    }

    var height = Height.normal
    /// The size of the middle word.
    var middle = 32.0
    let texts: [String]
    /// The widths of the three words in a 1 px square, the first without the space.
    let widths: [Double]

    init(_ lang: AppLanguage, height: Height = .normal, middle: Double = 32) {
        self.height = height
        self.middle = middle
        texts = lang == .pt ? ["Pequeno", "Grande", "miúdo"] : ["Small", "Large", "tiny"]
        let measured: [Double] = lang == .pt ? [55.1015625, 94.171875, 28.1123046875] : [37.3359375, 74.046875, 17.1123046875]
        widths = [measured[0] / 16, measured[1] / 32, measured[2] / 11]
    }

    var css: String {
        switch height {
        case .normal: "normal"
        case .tight: "1.2"
        case .loose: "1.5"
        case .fixed: "20px"
        case .crushed: "10px"
        }
    }

    private func piece(_ text: String, _ size: Double, x: Double, width: Double) -> Piece {
        // Times takes 1536 + 512 of the 2048 units, and WebKit adds 15% of the height to the ascent.
        let descent = size / 4, ascent = size * 0.75 + (size * 0.15 + 0.5).rounded(.down)
        let line = switch height {
        case .normal: (ascent + 0.5).rounded(.down) + (descent + 0.5).rounded(.down)
        case .tight: (size * 1.2 * 64).rounded(.down) / 64
        case .loose: size * 1.5
        case .fixed: 20.0
        case .crushed: 10.0
        }
        let half = (line - ascent - descent) / 2
        return Piece(text: text, size: size, x: x, width: width, ascent: ascent, descent: descent, above: ascent + half, below: descent + half)
    }

    /// The block's own font, 16 px, which counts even without text.
    var strut: Piece { piece("", 16, x: 0, width: 0) }

    var pieces: [Piece] {
        let sizes = [16, middle, 11]
        var x = 0.0
        return texts.indices.map { index in
            defer { x += widths[index] * sizes[index] + 4 }
            return piece(texts[index], sizes[index], x: x, width: widths[index] * sizes[index])
        }
    }

    private var all: [Piece] { [strut] + pieces }
    var above: Double { all.map(\.above).max()! }
    var below: Double { all.map(\.below).max()! }
    var total: Double { above + below }
    /// The reach below as the sum shows it: with two decimal places, the two rounded terms would
    /// exceed the total.
    var shownBelow: Double {
        func cents(_ value: Double) -> Double { (value * 100).rounded() }
        return (cents(total) - cents(above)) / 100
    }
    /// Who gave each reach: 0 is the strut.
    var topmost: Int { all.firstIndex { $0.above == above }! }
    var lowest: Int { all.firstIndex { $0.below == below }! }
}

struct LineAnatomyFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var height = LineAnatomy.Height.normal
    @State private var middle = 32.0

    var body: some View {
        let line = LineAnatomy(lang, height: height, middle: middle)
        VStack(spacing: 14) {
            FigurePicker(label: "line-height", selection: $height, options: LineAnatomy.Height.allCases.map { ($0, LineAnatomy(lang, height: $0).css) })
            PageKnob(label: line.texts[1], value: $middle, range: 8...40, text: "\(Int(middle))px")
            FigureWidth { width in drawing(line, width: width) }
                .animation(still ? nil : .smooth(duration: 0.35), value: height)
            PageSum(terms: [(lang.pixels(line.above), Theme.text), (lang.t(" above + ", " acima + "), nil), (lang.pixels(line.shownBelow), Theme.text),
                            (lang.t(" below = ", " abaixo = "), nil), (lang.pixels(line.total), Theme.text)])
            FigureNote(note(line), reserving: LineAnatomy.Height.allCases.flatMap { h in [8, 32].map { note(LineAnatomy(lang, height: h, middle: $0)) } }, lines: .center)
                .frame(maxWidth: 560)
            FlowLayout(spacing: 14) {
                key(lang.t("the font: ascent and descent", "a fonte: ascendente e descendente")) { Rectangle().fill(LineInk.font.opacity(0.35)) }
                key(lang.t("what it takes on the line, by its line-height", "o que ela ocupa na linha, pelo line-height")) { Rectangle().strokeBorder(LineInk.leading, lineWidth: 1.5) }
                key(lang.t("the baseline", "a linha de base")) { Rectangle().fill(LineInk.baseline).frame(height: 2) }
            }
        }
    }

    private func key(_ text: String, @ViewBuilder mark: () -> some View) -> some View {
        HStack(spacing: 6) {
            mark().frame(width: 16, height: 12)
            PageLabel(text)
        }
    }

    private func drawing(_ line: LineAnatomy, width: CGFloat) -> some View {
        let s = scale.figureScale
        let strut = 34 * s, side = 52 * s
        let widest = LineAnatomy(lang, middle: 40).pieces.last.map { $0.x + $0.width } ?? 0
        let k = min((width - strut - side) / widest, 3)
        // The largest reach the sliders give: 43 above and 17 below.
        let base = 43 * k + 4, tall = base + 17 * k + 4
        let top = base - CGFloat(line.above) * k, end = line.pieces.last.map { strut + CGFloat($0.x + $0.width) * k } ?? 0
        return PageBoard(end + side, tall) {
            RoundedRectangle(cornerRadius: 2).fill(Theme.text.opacity(0.05)).pinned(CGRect(x: 0, y: top, width: end + 6, height: CGFloat(line.total) * k))
            band(line.strut, x: 4, width: strut - 12, k: k, base: base, top: line.topmost == 0, bottom: line.lowest == 0)
            PageLabel("strut", color: LineInk.leading, size: 10, strong: true).pinned(4 + (strut - 12) / 2, base - CGFloat(max(line.strut.above, line.strut.ascent)) * k - 2, .bottom)
            ForEach(line.pieces.indices, id: \.self) { index in
                let piece = line.pieces[index]
                let x = strut + CGFloat(piece.x) * k
                band(piece, x: x, width: CGFloat(piece.width) * k, k: k, base: base, top: line.topmost == index + 1, bottom: line.lowest == index + 1)
                PageText(text: piece.text, size: piece.size * k, color: Theme.text).pinned(x, base, baseline: true)
            }
            Rectangle().fill(LineInk.baseline).pinned(CGRect(x: 0, y: base, width: end + 6, height: 1.5))
            PageSpan(axis: .vertical).stroke(Theme.text, lineWidth: 1.3).pinned(CGRect(x: end + 10, y: top, width: 8, height: CGFloat(line.total) * k))
            PageLabel(lang.pixels(line.total), color: Theme.text, size: 13, strong: true).pinned(end + 22, top + CGFloat(line.total) * k / 2, .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("A line \(lang.pixels(line.total)) pixels tall, with the baseline \(lang.pixels(line.above)) from its top",
                                   "Uma linha de \(lang.pixels(line.total)) pixels de altura, com a linha de base a \(lang.pixels(line.above)) do topo"))
    }

    /// The solid font and, on top, the outline of what the piece occupies in the line: larger than
    /// it with leading, smaller when the leading is negative. The side that decides the line height
    /// is thick.
    @ViewBuilder private func band(_ piece: LineAnatomy.Piece, x: CGFloat, width: CGFloat, k: CGFloat, base: CGFloat, top: Bool, bottom: Bool) -> some View {
        let box = CGRect(x: x, y: base - CGFloat(piece.above) * k, width: width, height: CGFloat(piece.above + piece.below) * k)
        Rectangle().fill(LineInk.font.opacity(0.22)).pinned(CGRect(x: x, y: base - CGFloat(piece.ascent) * k, width: width, height: CGFloat(piece.ascent + piece.descent) * k))
        Rectangle().strokeBorder(LineInk.leading.opacity(0.75), lineWidth: 1).pinned(box)
        Rectangle().fill(LineInk.leading).opacity(top ? 1 : 0).pinned(CGRect(x: box.minX, y: box.minY - 1.5, width: width, height: 3.5))
        Rectangle().fill(LineInk.leading).opacity(bottom ? 1 : 0).pinned(CGRect(x: box.minX, y: box.maxY - 2, width: width, height: 3.5))
    }

    private func note(_ line: LineAnatomy) -> String {
        let names = ["strut"] + line.texts
        let above = names[line.topmost], below = names[line.lowest]
        let who = above == below
            ? lang.t("“\(above)” reaches highest and lowest, and sets the whole line.", "“\(above)” vai mais alto e mais fundo, e decide a linha inteira.")
            : lang.t("“\(above)” reaches highest, and “\(below)” lowest.", "“\(above)” vai mais alto, e “\(below)”, mais fundo.")
        switch line.height {
        case .fixed where line.total != 20:
            return who + lang.t(" Every piece takes 20, but they do not line up: the line is taller than 20.", " Cada pedaço ocupa 20, mas eles não se alinham: a linha passa de 20.")
        case .crushed:
            return who + lang.t(" The leading is negative: the letters spill out of the line.", " A entrelinha é negativa: as letras saem da linha.")
        default: return who
        }
    }
}
