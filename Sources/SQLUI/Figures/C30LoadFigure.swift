import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The pool as a row of connections: how many are busy, and with what.
struct PoolLoadFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var size = 33
    @State private var stop = 2
    @State private var inside = true

    var body: some View {
        let load = PoolLoad(size: size, arrivals: PoolLoad.arrivals[stop], inside: inside)
        VStack(spacing: 14) {
            PickerRow {
                NamedPicker(label: lang.t("Pool", "Pool"), selection: $size, options: PoolLoad.sizes.map { ($0, "\($0)") })
                NamedPicker(label: lang.t("200 ms HTTP call", "Chamada HTTP de 200 ms"), selection: $inside, options: [
                    (true, lang.t("inside the transaction", "dentro da transação")), (false, lang.t("outside", "fora")),
                ])
            }
            StopSlider(name: lang.t("Requests per second", "Requisições por segundo"), value: lang.number(load.arrivals), stop: $stop, count: PoolLoad.arrivals.count)
            VStack(spacing: 10) {
                connections(load)
                FlowLayout(spacing: 12) {
                    FigureKey(swatch: .fill(Theme.pass.opacity(0.75)), text: lang.t("using the database", "usando o banco"))
                    FigureKey(swatch: .stripes(Theme.warn), text: lang.t("open, waiting for HTTP", "aberta, esperando o HTTP"))
                    FigureKey(swatch: .outline(Theme.tertiary), text: lang.t("idle", "parada"))
                }
            }
            .animation(still ? nil : .smooth(duration: 0.3), value: [load.busy, load.working])
            ScoreRow {
                ScoreTile(lang.number(load.capacity), lang.t("per second, at most", "por segundo, no máximo"), tint: TokenPalette.identifier)
                ScoreTile(load.backlog == 0 ? "0" : "+\(lang.number(load.backlog))", lang.t("in the queue, each second", "na fila, a cada segundo"), tint: load.backlog == 0 ? Theme.pass : Theme.fail)
            }
            FigureNote(note(load), color: Theme.text, reserving: every, lines: .center).frame(maxWidth: 560)
        }
    }

    private func connections(_ load: PoolLoad) -> some View {
        let side = 14 * scale.figureScale
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(side), spacing: 4), count: 17), spacing: 4) {
            ForEach(0..<100, id: \.self) { i in
                let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
                Group {
                    if i < load.working { shape.fill(Theme.pass.opacity(0.75)) }
                    else if i < load.busy { Stripes(tint: Theme.warn, spacing: 4).clipShape(shape) }
                    else { shape.strokeBorder(Theme.tertiary) }
                }
                .frame(height: side)
                .opacity(i < load.size ? 1 : 0)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("\(load.size) connections", "\(load.size) conexões"))
        .accessibilityValue(lang.t("\(load.working) using the database, \(load.busy - load.working) waiting for HTTP", "\(load.working) usando o banco, \(load.busy - load.working) esperando o HTTP"))
    }

    private var every: [String] {
        PoolLoad.sizes.flatMap { size in PoolLoad.arrivals.flatMap { n in [true, false].map { note(PoolLoad(size: size, arrivals: n, inside: $0)) } } }
    }

    private func note(_ load: PoolLoad) -> String {
        let need = load.needed, whole = need == need.rounded(), said = whole ? lang.number(Int(need)) : lang.fraction(need), drawn = load.busy
        let account = lang.number(load.arrivals) + (load.inside ? lang.t(" per second × 0.2 s = ", " por segundo × 0,2 s = ") : lang.t(" per second × 0.005 s = ", " por segundo × 0,005 s = ")) + said
        // The calculation is an average, and the drawing only has whole squares.
        let sum = account + (need < 1 ? lang.t(": on average, less than one busy connection (the drawing shows \(drawn)).", ": em média, menos de uma conexão ocupada (o desenho mostra \(drawn)).")
            : whole ? lang.t(" connections busy at once, on average.", " conexões ocupadas ao mesmo tempo, em média.")
            : lang.t(" connections busy at once, on average (the drawing shows \(drawn)).", " conexões ocupadas ao mesmo tempo, em média (o desenho mostra \(drawn))."))
        if load.backlog == 0 {
            return sum + (load.inside ? lang.t(" They fit, but almost all of them are just waiting.", " Cabem, mas quase todas só esperam.") : lang.t(" The pool has room to spare.", " Sobra pool."))
        }
        return sum + (load.inside ? lang.t(" There are \(load.size). The database is nearly idle, and **the queue grows because of the call**.", " Há \(load.size). O banco está quase parado, e **a fila cresce por causa da chamada**.")
            : lang.t(" There are \(load.size): here a larger pool does help, up to about 33.", " Há \(load.size): aqui um pool maior ajuda, até umas 33."))
    }
}
