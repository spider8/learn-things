import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 17: which server each key goes to, and what changes when one more joins.
enum C17ShardFigures: String, FigureGroup {
    case shardBalance = "shard-balance"
    case hashRing = "hash-ring"

    var body: some View {
        switch self {
        case .shardBalance: ShardBalanceFigure()
        case .hashRing: HashRingFigure()
        }
    }
}

/// One color per server; the fifth is the one arriving.
private enum ServerInk {
    static let all = [TokenPalette.identifier, TokenPalette.string, TokenPalette.op, TokenPalette.keyword, Theme.warn]
}

/// Each server's share, as upright bars.
private struct ShareBars: View {
    struct Bar { let label: String, value: Double, tint: Color; var extra = 0.0 }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let bars: [Bar]
    /// The value of a full bar.
    var top = 1.0
    /// Where all would be if the split were even.
    var even: Double?
    var height: CGFloat = 60
    var width: CGFloat = 46

    var body: some View {
        let s = scale.figureScale, tall = height * s
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(bars.indices, id: \.self) { i in
                let bar = bars[i]
                VStack(spacing: 4) {
                    ZStack(alignment: .bottom) {
                        Rectangle().fill(bar.tint.opacity(0.08))
                        VStack(spacing: 0) {
                            if bar.extra > 0 { Rectangle().fill(Theme.warn).frame(height: tall * bar.extra / top) }
                            Rectangle().fill(bar.tint.opacity(0.65)).frame(height: max(tall * (bar.value - bar.extra) / top, 1))
                        }
                    }
                    .frame(height: tall)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    Text(lang.percent(bar.value * 100, digits: 1)).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit()).contentTransition(.numericText()).fixedSize()
                    Text(bar.label).font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(bar.tint).fixedSize()
                }
                .frame(width: width * s)
                .accessibilityElement(children: .combine)
            }
        }
        .overlay(alignment: .top) {
            if let even {
                Line().stroke(Theme.text.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 3])).frame(height: 1)
                    .offset(y: tall * (1 - even / top)).accessibilityHidden(true)
            }
        }
    }
}

// MARK: Hash and range

private struct ShardBalanceFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var routing = ShardLoad.Routing.hash
    @State private var workload = ShardLoad.Workload.equal

    var body: some View {
        let load = ShardLoad(routing, workload), total = Double(load.loads.reduce(0, +))
        VStack(spacing: 14) {
            PickerRow {
                NamedPicker(label: lang.t("Routing", "Roteamento"), selection: $routing, options: [(.hash, "hash"), (.range, lang.t("range", "faixa"))])
                NamedPicker(label: lang.t("Rows", "Linhas"), selection: $workload, options: [
                    (.equal, lang.t("one per key", "uma por chave")), (.giant, lang.t("one giant customer", "um cliente gigante")), (.newest, lang.t("December's writes", "escritas de dezembro")),
                ])
            }
            ShareBars(bars: load.loads.indices.map { i in
                .init(label: "shard \(i)", value: Double(load.loads[i]) / total, tint: AccessInk.table, extra: load.giantServer == i ? Double(ShardLoad.giantRows) / total : 0)
            }, even: 0.25, height: 130, width: 74)
            HStack(spacing: 16) {
                Label { Text(lang.t("an even quarter", "um quarto para cada")) } icon: { Line().stroke(Theme.text.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 3])).frame(width: 18, height: 1) }
                if workload == .giant {
                    Label { Text(lang.t("customer 7", "o cliente 7")) } icon: { RoundedRectangle(cornerRadius: 2).fill(Theme.warn).frame(width: 11, height: 11) }
                }
            }
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
            FigureNote(note(routing, workload), reserving: ShardLoad.Routing.allCases.flatMap { r in ShardLoad.Workload.allCases.map { note(r, $0) } })
        }
    }

    private func note(_ routing: ShardLoad.Routing, _ workload: ShardLoad.Workload) -> String {
        switch (routing, workload) {
        case (.hash, .equal):
            lang.t("100,000 sequential keys, one row each. The hash scatters them, and each shard gets about a quarter.",
                   "100 mil chaves em sequência, uma linha cada. O hash as espalha, e cada shard fica com cerca de um quarto.")
        case (.range, .equal):
            lang.t("The same 100,000 keys cut into four ranges of 25,000. The split is exact, and keys that are neighbors stay together.",
                   "As mesmas 100 mil chaves cortadas em quatro faixas de 25 mil. A divisão é exata, e chaves vizinhas continuam juntas.")
        case (.hash, .giant):
            lang.t("10,000 customers, spread evenly. But a customer lives on a single shard, and whoever gets customer 7 carries 38% of the rows. No hash function fixes that.",
                   "10 mil clientes, bem espalhados. Mas um cliente mora num shard só, e quem recebe o 7 carrega 38% das linhas. Nenhuma função de hash resolve isso.")
        case (.range, .giant):
            lang.t("By range, customer 7 falls on shard 0, and the problem is the same: the split is by key, and this key alone is a sixth of the rows.",
                   "Por faixa, o cliente 7 cai no shard 0, e o problema é o mesmo: a divisão é por chave, e esta chave sozinha é um sexto das linhas.")
        case (.hash, .newest):
            lang.t("The 8,485 rows written in December have the highest ids. The hash does not care about order, and the four shards share the writes.",
                   "As 8.485 linhas escritas em dezembro têm os maiores ids. O hash não liga para a ordem, e os quatro shards dividem as escritas.")
        case (.range, .newest):
            lang.t("By range, the highest ids all belong to the last shard. It takes 100% of the writes while the other three only answer reads.",
                   "Por faixa, os maiores ids são todos do último shard. Ele recebe 100% das escritas enquanto os outros três só respondem leituras.")
        }
    }
}

// MARK: The ring

private struct HashRingFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var spots = 4
    @State private var fifth = false

    private static let choices = [1, 4, 64, 256]
    /// The keys drawn: 48 consecutive ones that split like the 5,000 in the numbers.
    fileprivate static let drawn = 1_646..<1_694

    var body: some View {
        let grown = photographed.map { $0 > 0 } ?? fifth
        VStack(spacing: 14) {
            PickerRow {
                NamedPicker(label: "Shards", selection: $fifth, options: [(false, "4"), (true, "5")])
                NamedPicker(label: lang.t("Points per shard on the ring", "Pontos por shard no anel"), selection: $spots, options: Self.choices.map { ($0, "\($0)") })
            }
            SideBySide(minimum: 640, spacing: 16) {
                panel("hash % \(grown ? 5 : 4)", .modulo, grown) { ModuloColumns(servers: grown ? 5 : 4) }
                panel(lang.t("ring", "anel"), .ring(spots), grown) { RingDrawing(servers: grown ? 5 : 4, spots: spots) }
            }
            .animation(.smooth(duration: 0.6), value: grown)
            FigureNote(note(grown, spots), reserving: Self.choices.flatMap { [note(false, $0), note(true, $0)] })
        }
    }

    private func panel(_ title: String, _ routing: Rebalance.Routing, _ grown: Bool, @ViewBuilder drawing: () -> some View) -> some View {
        let result = Rebalance(routing), shares = grown ? result.after : result.before
        // Both sides on the same scale, which is that of the ring's largest arc.
        let ring = Rebalance(.ring(spots)), largest = (grown ? ring.after : ring.before).max()!
        return FigureTile {
            VStack(spacing: 12) {
                Text(title).font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                drawing().frame(height: 220 * scale.figureScale)
                ShareBars(bars: shares.indices.map { .init(label: "\($0)", value: shares[$0], tint: ServerInk.all[$0]) }, top: max(largest, 0.4), width: 44)
                ScoreTile(grown ? lang.percent(result.moved * 100, digits: 1) : "—", lang.t("of the keys moved", "das chaves mudaram"), tint: result.moved > 0.5 ? AccessInk.wasted : AccessInk.kept, lit: grown, minimum: 150)
                    .fixedSize()
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func note(_ grown: Bool, _ spots: Int) -> String {
        guard grown else {
            return switch spots {
            case 1: lang.t("With one point per shard, the arcs come out as luck has it: shard 0 owns 76% of the keys, and shard 2, 1.4%.", "Com um ponto por shard, os arcos saem como a sorte quiser: o shard 0 fica com 76% das chaves, e o 2, com 1,4%.")
            case 4: lang.t("Each key belongs to the first point ahead of it, clockwise. With four points per shard, the arcs still come out uneven.", "Cada chave é do primeiro ponto à frente dela, no sentido do relógio. Com quatro pontos por shard, os arcos ainda saem desiguais.")
            default: lang.t("With \(spots) points per shard, each one owns many small arcs, and the big ones make up for the small ones.", "Com \(spots) pontos por shard, cada um tem muitos arcos pequenos, e os grandes compensam os pequenos.")
            }
        }
        let start = lang.t("Each dot keeps the color of its former shard. With the remainder, almost all of them changed hands. ", "Cada bolinha guarda a cor do shard antigo. Com o resto da divisão, quase todas trocaram de dono. ")
        return start + (spots == 1
            ? lang.t("On the ring, shard 4 took one arc from shard 0, and nobody else was relieved.", "No anel, o shard 4 tomou um arco do shard 0, e mais ninguém foi aliviado.")
            : lang.t("On the ring, only the arcs just before the new points changed, and every key that left went to shard 4.", "No anel, só mudaram os arcos logo antes dos pontos novos, e toda chave que saiu foi para o shard 4."))
    }
}

/// The keys in stacks, one per server. The color is that of the server it had with four.
private struct ModuloColumns: View {
    @Environment(\.textScale) private var scale
    let servers: Int
    @Namespace private var dots

    var body: some View {
        let keys = HashRingFigure.drawn, owners = keys.map { PostgresHash.shard($0, of: servers) }
        let s = scale.figureScale
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(0..<servers, id: \.self) { server in
                let mine = keys.filter { owners[$0 - keys.lowerBound] == server }
                VStack(spacing: 4) {
                    Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                        ForEach(0..<(mine.count + 1) / 2, id: \.self) { row in
                            GridRow {
                                ForEach(mine[(row * 2)..<min(row * 2 + 2, mine.count)], id: \.self) { key in
                                    Circle().fill(ServerInk.all[PostgresHash.shard(key, of: 4)]).frame(width: 15 * s, height: 15 * s).matchedGeometryEffect(id: key, in: dots)
                                }
                            }
                        }
                    }
                    .padding(5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .background(ServerInk.all[server].opacity(0.12), in: RoundedRectangle(cornerRadius: Theme.chipRadius))
                    .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius).strokeBorder(ServerInk.all[server].opacity(0.6)))
                    Text(verbatim: "\(server)").font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold)).foregroundStyle(ServerInk.all[server])
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: 280 * s, maxHeight: .infinity, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

/// The circle of hashes: the arcs in their owner's color, the servers' points and the same keys on
/// the other side.
private struct RingDrawing: View {
    @Environment(\.textScale) private var scale
    let servers: Int
    let spots: Int

    var body: some View {
        let ring = HashRing(servers: servers, spots: spots), former = HashRing(servers: 4, spots: spots)
        let s = scale.figureScale
        GeometryReader { proxy in
            let radius = min(proxy.size.width, proxy.size.height) / 2 - 16 * s, center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            Canvas { context, _ in
                let turns = ring.points.map { HashRing.position($0.hash) }
                for (i, point) in ring.points.enumerated() {
                    let from = i == 0 ? turns[turns.count - 1] - 1 : turns[i - 1]
                    let arc = Path { $0.addArc(center: center, radius: radius, startAngle: angle(from), endAngle: angle(turns[i]), clockwise: false) }
                    context.stroke(arc, with: .color(ServerInk.all[point.server].opacity(0.75)), lineWidth: 13 * s)
                }
                // The point closes the arc that belongs to it.
                if spots <= 4 {
                    for (i, point) in ring.points.enumerated() {
                        let at = spot(turns[i], radius, center), size = 9 * s
                        let box = CGRect(x: at.x - size / 2, y: at.y - size / 2, width: size, height: size)
                        context.fill(Path(ellipseIn: box.insetBy(dx: -2, dy: -2)), with: .color(Theme.panel))
                        context.fill(Path(ellipseIn: box), with: .color(ServerInk.all[point.server]))
                    }
                }
                for key in HashRingFigure.drawn {
                    let hash = PostgresHash.text("\(key)"), at = spot(HashRing.position(hash), radius - 17 * s, center), size = 8 * s
                    context.fill(Path(ellipseIn: CGRect(x: at.x - size / 2, y: at.y - size / 2, width: size, height: size)), with: .color(ServerInk.all[former.owner(of: hash)]))
                }
            }
            Image(systemName: "arrow.clockwise").font(Theme.scaled(20, scale: scale, maxFactor: 1.4, weight: .medium)).foregroundStyle(Theme.tertiary).position(center)
        }
        .accessibilityHidden(true)
    }

    private func angle(_ turn: Double) -> Angle { .degrees(turn * 360 - 90) }

    private func spot(_ turn: Double, _ radius: CGFloat, _ center: CGPoint) -> CGPoint {
        let a = angle(turn).radians
        return CGPoint(x: center.x + radius * cos(a), y: center.y + radius * sin(a))
    }
}
