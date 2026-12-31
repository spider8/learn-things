import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum DepthFigures: String, FigureGroup {
    case depthScanline = "depth-scanline"
    case depthPrecision = "depth-precision"

    var body: some View {
        switch self {
        case .depthScanline: DepthScanlineFigure()
        case .depthPrecision: DepthPrecisionFigure()
        }
    }
}

// MARK: A row of eight pixels

/// A front-facing wall and a slanted edge on a row of eight pixels, with one stored number per pixel.
struct DepthLine: Equatable {
    var wall = 160.0
    var wallFirst = true
    /// `true` interpolates 1/depth; `false`, the depth in a straight line.
    var reciprocal = true

    static let focal = 200.0
    static let near = [-50.0, 100], far = [200.0, 400]
    /// The middle of each pixel, from the center of the screen.
    static let pixels = (0..<8).map { -87.5 + 25 * Double($0) }

    enum Face { case wall, edge }

    struct Arrival {
        let pixel: Int
        let face: Face
        let depth: Double
        let wins: Bool
        let before: Double?
    }

    func depth(_ face: Face, _ pixel: Int) -> Double {
        guard face == .edge else { return wall }
        let s = (Self.pixels[pixel] + 100) / 200, a = Self.near[1], b = Self.far[1]
        return reciprocal ? 1 / ((1 - s) / a + s / b) : a + (b - a) * s
    }

    /// The sixteen arrivals, in painting order: the eight pixels of one face and then the eight of the other.
    var arrivals: [Arrival] {
        var kept = [Double?](repeating: nil, count: 8)
        return (wallFirst ? [Face.wall, .edge] : [.edge, .wall]).flatMap { face in
            (0..<8).map { pixel in
                let depth = depth(face, pixel), before = kept[pixel], wins = before.map { depth < $0 } ?? true
                if wins { kept[pixel] = depth }
                return Arrival(pixel: pixel, face: face, depth: depth, wins: wins, before: before)
            }
        }
    }

    /// Who stayed in each pixel after `count` arrivals.
    func kept(after count: Int) -> [Arrival?] {
        arrivals.prefix(count).reduce(into: [Arrival?](repeating: nil, count: 8)) { if $1.wins { $0[$1.pixel] = $1 } }
    }
}

extension DepthLine.Face {
    func name(_ lang: AppLanguage) -> String { self == .wall ? lang.t("wall", "parede") : lang.t("edge", "aresta") }
}

extension DepthLine {
    func note(_ step: Int, _ lang: AppLanguage) -> String {
        guard step > 0 else { return lang.t("Nothing has arrived yet: every pixel starts at infinity.", "Ainda não chegou nada: todo pixel começa em infinito.") }
        if step == 16 {
            let edges = kept(after: 16).compactMap { $0 }.filter { $0.face == .edge }.count
            if reciprocal {
                return lang.t("The edge wins \(edges) of the 8 pixels. Swap the order: the last row stays the same.", "A aresta ganha \(edges) dos 8 pixels. Troque a ordem: a última fileira fica igual.")
            }
            return lang.t("The edge wins \(edges == 0 ? "none" : "only \(edges)") of the 8 pixels.", edges == 0 ? "A aresta não ganha nenhum dos 8 pixels." : "A aresta ganha só \(edges) dos 8 pixels.")
                + lang.t(" With the depth in a straight line, the dots leave the edge, and the meeting with the wall moves.",
                         " Com a profundidade em linha reta, os pontos saem da aresta, e o encontro com a parede muda de lugar.")
        }
        let it = arrivals[step - 1], depth = lang.number(it.depth, 1), before = it.before.map { lang.number($0, 1) } ?? "∞"
        return "Pixel \(it.pixel + 1), \(it.face.name(lang)): " + (it.wins
            ? lang.t("\(depth) is less than \(before). It is kept, and the color changes.", "\(depth) é menor que \(before). Fica guardado, e a cor muda.")
            : lang.t("\(depth) is not less than \(before). Nothing changes.", "\(depth) não é menor que \(before). Nada muda."))
    }
}

private struct DepthScanlineFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureAccent) private var accent
    @Environment(\.figureStep) private var photographed
    @State private var line = DepthLine()
    @State private var step = 12

    private var shown: Int { min(photographed ?? step, 16) }

    var body: some View {
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { order; interpolation }
                VStack(spacing: 8) { order; interpolation }
            }
            FigureScene(424, 330, label: spoken, draw: draw)
            FigureNote(line.note(shown, lang), reserving: [line.note(0, lang), DepthLine().note(12, lang), DepthLine(reciprocal: false).note(14, lang), line.note(16, lang), DepthLine(reciprocal: false).note(16, lang)], lines: .center).frame(maxWidth: 560)
            FigurePlayer(step: Binding(get: { shown }, set: { step = $0 }), count: 17, pace: .milliseconds(700))
            FigureSlider(label: lang.t("Wall at", "Parede em"), value: $line.wall, range: 110...330, step: 10, text: lang.number(line.wall))
        }
    }

    private var order: some View {
        FigurePicker(label: lang.t("Painting order", "Ordem de pintura"), selection: $line.wallFirst, options: [
            (true, lang.t("wall first", "parede primeiro")), (false, lang.t("edge first", "aresta primeiro")),
        ])
    }

    private var interpolation: some View {
        FigurePicker(label: lang.t("What is interpolated", "O que se interpola"), selection: $line.reciprocal, options: [
            (true, lang.t("1 / depth", "1 / profundidade")), (false, lang.t("depth", "profundidade")),
        ])
    }

    private func ink(_ face: DepthLine.Face) -> Color { face == .wall ? TokenPalette.number : accent }
    private func name(_ face: DepthLine.Face) -> String { face.name(lang) }

    private var spoken: String {
        let row = line.kept(after: shown).map { $0.map { name($0.face) + " " + lang.number($0.depth, 1) } ?? lang.t("empty", "vazio") }.joined(separator: ", ")
        return lang.t("The eight pixels after \(lang.many(shown, "arrival", "arrivals", "chegada", "chegadas")): \(row).", "Os oito pixels depois de \(lang.many(shown, "arrival", "arrivals", "chegada", "chegadas")): \(row).")
    }

    private func draw(_ pen: FigurePen) {
        // The eight columns continue the rays: at depth 400 each ray lands on the boundary between
        // two pixels.
        let left = 70.0, cell = 43.0, center = left + 4 * cell, top = 14.0, tall = 178.0
        func at(_ x: Double, _ depth: Double) -> CGPoint { CGPoint(x: center + x / 200 * 4 * cell, y: top + depth / 400 * tall) }
        let arrivals = line.arrivals, now = shown > 0 ? arrivals[shown - 1] : nil, kept = line.kept(after: shown)
        if let now {
            let u = DepthLine.pixels[now.pixel]
            pen.fill([at(0, 0), at((u - 12.5) * 2, 400), at((u + 12.5) * 2, 400)], ink(now.face).opacity(0.18))
        }
        for i in 0...8 { pen.line([at(0, 0), at(Double(i - 4) * 50, 400)], Theme.tertiary.opacity(0.5), width: 0.8) }
        pen.line([at(-line.wall / 2, line.wall), at(line.wall / 2, line.wall)], ink(.wall), width: 3.5)
        pen.text(name(.wall), CGPoint(x: at(-line.wall / 2, line.wall).x - 6, y: at(0, line.wall).y), ink(.wall), anchor: .trailing, strong: true)
        pen.line([at(DepthLine.near[0], DepthLine.near[1]), at(DepthLine.far[0], DepthLine.far[1])], ink(.edge), width: 3.5)
        pen.text(name(.edge), CGPoint(x: at(75, 250).x + 10, y: at(75, 250).y - 8), ink(.edge), anchor: .leading, strong: true)
        pen.dot(at(0, 0), Theme.text, radius: 5)
        pen.text(lang.t("eye", "olho"), CGPoint(x: center + 12, y: top - 5), Theme.text, anchor: .leading, strong: true)
        for arrival in arrivals.prefix(shown) where arrival.face == .edge || arrival.pixel == now?.pixel {
            let spot = at(DepthLine.pixels[arrival.pixel] / DepthLine.focal * arrival.depth, arrival.depth)
            pen.dot(spot, arrival.pixel == now?.pixel && arrival.face == now?.face ? Theme.text : ink(arrival.face), radius: arrival.pixel == now?.pixel && arrival.face == now?.face ? 5.5 : 3.5)
        }
        // The three rows.
        let rows = [(lang.t("arrives", "chega"), 206.0), (lang.t("kept", "guardado"), 246.0), (lang.t("color", "cor"), 286.0)]
        for (title, y) in rows { pen.text(title, CGPoint(x: left - 8, y: y + 17), Theme.secondary, anchor: .trailing) }
        for i in 0..<8 {
            func box(_ y: Double, _ fill: Color, _ edge: Color, _ text: String, _ ink: Color, strong: Bool = false) {
                let x = left + Double(i) * cell + 1.5, w = cell - 3, h = 34.0
                let corners = [CGPoint(x: x, y: y), CGPoint(x: x + w, y: y), CGPoint(x: x + w, y: y + h), CGPoint(x: x, y: y + h)]
                pen.fill(corners, fill)
                pen.line(corners, edge, width: 1, closed: true)
                pen.text(text, CGPoint(x: x + w / 2, y: y + h / 2), ink, strong: strong)
            }
            let arrives = now?.pixel == i ? now : nil, stays = kept[i]
            box(206, arrives.map { ink($0.face).opacity(0.22) } ?? .clear, arrives == nil ? Theme.hairline : ink(arrives!.face), arrives.map { lang.number($0.depth, 1) } ?? "", Theme.text, strong: true)
            let fresh = arrives?.wins == true
            box(246, Theme.text.opacity(fresh ? 0.14 : 0.04), fresh ? Theme.text : Theme.hairline, stays.map { lang.number($0.depth, 1) } ?? "∞", stays == nil ? Theme.secondary : Theme.text, strong: fresh)
            box(286, stays.map { ink($0.face).opacity(0.42) } ?? .clear, stays.map { ink($0.face) } ?? Theme.hairline, stays.map { String(name($0.face).prefix(1)).uppercased() } ?? "", Theme.text, strong: true)
        }
    }
}

// MARK: How much fits in each number

/// The number the card stores for a depth, with the far plane at 1000.
enum StoredDepth {
    static let far = 1000.0

    static func value(_ z: Double, near: Double) -> Double { (1 / near - 1 / z) / (1 / near - 1 / far) }

    static func depth(_ value: Double, near: Double) -> Double { 1 / (1 / near - value * (1 / near - 1 / far)) }

    /// The `bits`-bit integer that stays in the pixel.
    static func integer(_ z: Double, near: Double, bits: Int) -> Int { Int((value(z, near: near) * Double((1 << bits) - 1)).rounded()) }

    /// The smallest distance that changes the integer, near depth `z`.
    static func gap(at z: Double, near: Double, bits: Int) -> Double { z * z * (1 / near - 1 / far) / Double((1 << bits) - 1) }

    /// With at least two significant digits: with four fixed places, "muda a cada 0,000004" came
    /// out as "a cada 0".
    static func written(_ gap: Double, _ lang: AppLanguage) -> String { lang.number(gap, gap < 1 ? max(4, 1 - Int(log10(gap).rounded(.down))) : 1) }
}

private struct DepthPrecisionFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var nearIndex = 6.0
    @State private var depth = 500.0
    @State private var gapIndex = 3.0
    @State private var bits = 24
    private static let nears = [0.1, 0.2, 0.5, 1, 2, 5, 10, 20, 50], gaps = [0.001, 0.002, 0.005, 0.01, 0.02, 0.05, 0.1, 0.2, 0.5, 1, 2, 5, 10]

    private var near: Double { Self.nears[Int(nearIndex)] }
    private var gap: Double { Self.gaps[Int(gapIndex)] }

    var body: some View {
        let stored = [depth, depth + gap].map { StoredDepth.integer($0, near: near, bits: bits) }, apart = stored[0] != stored[1]
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Bits per pixel", "Bits por pixel"), selection: $bits, options: [(16, "16 bits"), (24, "24 bits")])
            FigureScene(424, 196, label: lang.t(
                "Sixteen equal steps of the stored number, from depth \(lang.number(near)) to 1,000. Half of the values end at depth \(lang.number(StoredDepth.depth(0.5, near: near), 1)).",
                "Dezesseis intervalos iguais do número guardado, da profundidade \(lang.number(near)) a 1.000. Metade dos valores acaba na profundidade \(lang.number(StoredDepth.depth(0.5, near: near), 1))."), draw: draw)
            Grid(horizontalSpacing: 14, verticalSpacing: 6) {
                ForEach(0..<2, id: \.self) { i in
                    GridRow {
                        Text(lang.t(["front plate", "back plate"][i], ["placa da frente", "placa de trás"][i])).foregroundStyle(Theme.secondary).gridColumnAlignment(.leading)
                        ZStack(alignment: .trailing) { Text("900,001").hidden(); Text(lang.number(depth + Double(i) * gap, 3)) }.foregroundStyle(Theme.text)
                        FigureArrow()
                        ZStack(alignment: .trailing) { Text("16.777.215").hidden(); Text(stored[i].formatted(.number.locale(lang.locale))).fontWeight(.bold) }.foregroundStyle(apart ? Theme.pass : Theme.fail)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, design: .monospaced))
            .fixedSize()
            FigureNote(note(apart), color: apart ? Theme.pass : Theme.fail, reserving: [note(true), note(false)], lines: .center).frame(maxWidth: 560)
            VStack(spacing: 6) {
                FigureSlider(label: lang.t("Near plane", "Próximo"), value: $nearIndex, range: 0...Double(Self.nears.count - 1), step: 1, text: lang.number(near))
                FigureSlider(label: lang.t("Plates at", "Placas em"), value: $depth, range: 60...900, step: 20, text: lang.number(depth))
                FigureSlider(label: lang.t("Gap", "Folga"), value: $gapIndex, range: 0...Double(Self.gaps.count - 1), step: 1, text: lang.number(gap))
            }
        }
    }

    private func note(_ apart: Bool) -> String {
        let step = StoredDepth.gap(at: depth, near: near, bits: bits), least = StoredDepth.written(step, lang)
        return apart
            ? lang.t("Two different numbers: the plates come apart. At this depth the number changes every \(least).", "Dois números diferentes: as placas se separam. Nesta profundidade o número muda a cada \(least).")
            : lang.t("The same number for both: the plates flicker. At this depth the number only changes every \(least).", "O mesmo número para as duas: elas piscam. Nesta profundidade o número só muda a cada \(least).")
    }

    private func draw(_ pen: FigurePen) {
        let left = 16.0, width = 392.0, up = 44.0, down = 148.0
        func top(_ z: Double) -> CGPoint { CGPoint(x: left + width * z / 1000, y: up) }
        func bottom(_ value: Double) -> CGPoint { CGPoint(x: left + width * value, y: down) }
        let half = StoredDepth.depth(0.5, near: near)
        pen.fill([top(near), top(half), bottom(0.5), bottom(0)], accent.opacity(0.22))
        for i in 0...16 {
            let value = Double(i) / 16
            pen.line([top(StoredDepth.depth(value, near: near)), bottom(value)], i <= 8 ? accent : Theme.secondary, width: i % 8 == 0 ? 1.6 : 0.9)
        }
        pen.line([top(0), top(1000)], Theme.text, width: 1.5)
        pen.line([bottom(0), bottom(1)], Theme.text, width: 1.5)
        for z in [0.0, 250, 500, 750, 1000] {
            pen.line([CGPoint(x: top(z).x, y: up - 5), CGPoint(x: top(z).x, y: up)], Theme.text, width: 1)
            pen.text(lang.number(z), CGPoint(x: top(z).x, y: up - 13), Theme.secondary)
        }
        for value in [0, 0.25, 0.5, 0.75, 1] {
            pen.line([bottom(value), CGPoint(x: bottom(value).x, y: down + 5)], Theme.text, width: 1)
            pen.text(lang.number(value), CGPoint(x: bottom(value).x, y: down + 14), Theme.secondary)
        }
        pen.text(lang.t("depth", "profundidade"), CGPoint(x: left + width, y: 8), Theme.text, anchor: .trailing, strong: true)
        pen.text(lang.t("half of the values: up to \(lang.number(half, 1))", "metade dos valores: até \(lang.number(half, 1))"), CGPoint(x: left, y: 8), accent, anchor: .leading, strong: true)
        pen.text(lang.t("stored number", "número guardado"), CGPoint(x: left + width, y: down + 34), Theme.text, anchor: .trailing, strong: true)
        let mark = TokenPalette.number, value = StoredDepth.value(depth, near: near)
        pen.line([top(depth), bottom(value)], mark, width: 2.5)
        pen.dot(top(depth), mark, radius: 5)
        pen.dot(bottom(value), mark, radius: 5)
        pen.text(lang.t("the plates: \(lang.number(value, 5))", "as placas: \(lang.number(value, 5))"), CGPoint(x: left, y: down + 34), mark, anchor: .leading, strong: true)
    }
}
