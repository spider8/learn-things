import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum LayersFigures: String, FigureGroup {
    case envelopes = "layer-envelopes"
    case machines = "layers-by-machine"

    var body: some View {
        switch self {
        case .envelopes: EnvelopesFigure()
        case .machines: MachinesFigure()
        }
    }

    /// A hop of the datagram from ana to web: who puts the frame on the wire, for whom, and with what TTL.
    struct Hop {
        let from: String
        let fromMAC: String
        let to: String
        let toMAC: String
        let ttl: Int
    }

    static let hops = [
        Hop(from: "ana", fromMAC: "02:00:00:00:00:02", to: "r1", toMAC: "02:00:00:00:00:01", ttl: 64),
        Hop(from: "r1", fromMAC: "02:00:00:00:00:11", to: "web", toMAC: "02:00:00:00:00:10", ttl: 63),
    ]

    static func data(_ language: AppLanguage) -> String { language.t("Anyone who wants to lear", "Quem quer aprender TCP m") }
}

/// One color per layer, the same in all their figures.
enum LayerInk {
    static let application = TokenPalette.identifier
    static let tcp = TokenPalette.type
    static let ip = TokenPalette.string
    static let ethernet = TokenPalette.keyword
}

/// The frame on the outside, the application bytes innermost; the picker switches the link.
private struct EnvelopesFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var hop = 0

    var body: some View {
        let at = LayersFigures.hops[hop]
        let changed = hop > 0 ? TokenPalette.number : Theme.text
        VStack(spacing: 12) {
            FigurePicker(label: lang.t("Link", "Enlace"), selection: $hop, options: [
                (0, lang.t("On the lan, to r1", "Na lan, até r1")), (1, lang.t("On the wan, to web", "Na wan, até web")),
            ])
            Envelope(name: lang.t("Frame", "Quadro"), layer: "Ethernet", tint: LayerInk.ethernet) {
                ValueChip(name: lang.t("from \(at.from)", "de \(at.from)"), value: at.fromMAC, tint: changed)
                ValueChip(name: lang.t("to \(at.to)", "para \(at.to)"), value: at.toMAC, tint: changed)
                ValueChip(name: lang.t("type", "tipo"), value: "ipv4", tint: Theme.text)
            } inside: {
                Envelope(name: lang.t("Datagram", "Datagrama"), layer: "IP", tint: LayerInk.ip) {
                    ValueChip(name: lang.t("from ana", "de ana"), value: "10.0.0.2", tint: Theme.text)
                    ValueChip(name: lang.t("to web", "para web"), value: "192.168.7.10", tint: Theme.text)
                    ValueChip(name: "TTL", value: "\(at.ttl)", tint: changed)
                } inside: {
                    Envelope(name: lang.t("Segment", "Segmento"), layer: "TCP", tint: LayerInk.tcp) {
                        ValueChip(name: lang.t("from port", "da porta"), value: "50000", tint: Theme.text)
                        ValueChip(name: lang.t("to port", "para a porta"), value: "80", tint: Theme.text)
                        FigureNote(lang.t("seq, ack, window, flags", "seq, ack, janela, flags")).padding(.vertical, 4)
                    } inside: {
                        Envelope(name: "24 bytes", layer: lang.t("application", "aplicação"), tint: LayerInk.application) {
                            FigureTitle("“\(LayersFigures.data(lang))”", mono: true)
                        } inside: { EmptyView() }
                    }
                }
            }
            FigureNote(notes[hop], reserving: notes, lines: .center)
        }
    }

    private var notes: [String] {
        [
            lang.t("ana built all three envelopes. The frame goes only as far as r1; the datagram is addressed to web.",
                   "ana montou os três envelopes. O quadro só vai até r1; o datagrama é para web."),
            lang.t("r1 built a new frame and took 1 from the TTL. Everything else is what ana sent.",
                   "r1 montou um quadro novo e tirou 1 do TTL. Todo o resto é o que ana mandou."),
        ]
    }
}

private struct Envelope<Header: View, Inside: View>: View {
    let name: String
    let layer: String
    let tint: Color
    @ViewBuilder let header: Header
    @ViewBuilder let inside: Inside

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                FigureTitle(name, color: tint)
                FigureNote(layer)
            }
            FlowLayout(spacing: 6) { header }
            inside
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.08), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.6), lineWidth: 1.5))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(name), \(layer)")
    }
}

/// A point on the path of the 24 bytes: which machine and layer they are in, and how many envelopes
/// are around them.
nonisolated struct LayerStop: Hashable {
    enum Layer: Int, CaseIterable { case ethernet, ip, tcp, application }

    let machine: Int
    let layer: Layer
    /// The envelopes that are on: 0 is just the bytes, 3 is the whole frame.
    let wraps: Int
    var ttl: Int?

    static let journey = [
        LayerStop(machine: 0, layer: .application, wraps: 0),
        LayerStop(machine: 0, layer: .tcp, wraps: 1),
        LayerStop(machine: 0, layer: .ip, wraps: 2, ttl: 64),
        LayerStop(machine: 0, layer: .ethernet, wraps: 3, ttl: 64),
        LayerStop(machine: 1, layer: .ethernet, wraps: 3, ttl: 64),
        LayerStop(machine: 1, layer: .ip, wraps: 2, ttl: 63),
        LayerStop(machine: 1, layer: .ethernet, wraps: 3, ttl: 63),
        LayerStop(machine: 2, layer: .ethernet, wraps: 3, ttl: 63),
        LayerStop(machine: 2, layer: .ip, wraps: 2, ttl: 63),
        LayerStop(machine: 2, layer: .tcp, wraps: 1),
        LayerStop(machine: 2, layer: .application, wraps: 0),
    ]

    static func notes(_ lang: AppLanguage) -> [String] {
        [
            lang.t("The application on ana writes 24 bytes to the outbound `ByteStream`.", "A aplicação de ana escreve 24 bytes no `ByteStream` de saída."),
            lang.t("`TCPSender` puts them in a segment: ports, sequence number, flags.", "O `TCPSender` os põe num segmento: portas, número de sequência, flags."),
            lang.t("IP writes both addresses and TTL 64, then decides: web is on another network, so the next hop is the gateway.", "O IP escreve os dois endereços e o TTL 64, e decide: web está em outra rede, então o próximo salto é o gateway."),
            lang.t("`NetworkInterface` wraps it all in a frame for **r1's MAC**.", "A `NetworkInterface` põe tudo num quadro para o **MAC de r1**."),
            lang.t("The frame crosses the lan. r1 sees its own MAC and opens this envelope, and only this one.", "O quadro atravessa a lan. r1 vê o próprio MAC e abre este envelope, só ele."),
            lang.t("`Router` reads the destination IP, takes 1 from the TTL, and picks eth1. The segment stays shut.", "O `Router` lê o IP de destino, tira 1 do TTL e escolhe a eth1. O segmento continua fechado."),
            lang.t("A **new** frame, from eth1 to web's MAC.", "Um quadro **novo**, da eth1 para o MAC de web."),
            lang.t("The frame crosses the wan, and web opens it.", "O quadro atravessa a wan, e web o abre."),
            lang.t("The destination IP is web's own, so the datagram is opened here.", "O IP de destino é o da própria web, então o datagrama é aberto aqui."),
            lang.t("`TCPReceiver` opens the segment, the first one to do so since ana, and puts the bytes in order.", "O `TCPReceiver` abre o segmento, o primeiro a fazer isso desde ana, e põe os bytes em ordem."),
            lang.t("web's application reads the same 24 bytes. It never saw an envelope.", "A aplicação de web lê os mesmos 24 bytes. Ela nunca viu um envelope."),
        ]
    }
}

/// The three machines side by side, one layer per row, and the 24 bytes going down and up through them.
private struct MachinesFigure: View {
    var body: some View {
        FigureSteps(notes: LayerStop.notes(lang), pace: .milliseconds(2200)) { step in
            MachinesDrawing(stop: LayerStop.journey[step])
        }
    }

    @Environment(\.appLanguage) private var lang
}

private struct MachinesDrawing: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    let stop: LayerStop

    private let rows = LayerStop.Layer.allCases.reversed() as [LayerStop.Layer]
    private var row: CGFloat { 98 * scale.figureScale }
    private var title: CGFloat { 22 * scale.figureScale }
    private let gap: CGFloat = 8

    var body: some View {
        GeometryReader { proxy in
            let column = (proxy.size.width - 2 * gap) / 3
            ForEach(0..<3, id: \.self) { machine in
                FigureTitle(["ana", "r1", "web"][machine], mono: true)
                    .position(x: x(machine, column), y: title / 2)
                ForEach(rows, id: \.self) { layer in
                    cell(machine, layer)
                        .frame(width: column, height: row - gap)
                        .position(x: x(machine, column), y: y(layer))
                }
            }
            ForEach(0..<2, id: \.self) { link in
                Theme.secondary
                    .frame(width: gap + 2, height: 2)
                    .position(x: (column + gap) * CGFloat(link + 1) - gap / 2, y: y(.ethernet) + row * 0.27)
            }
            Parcel(wraps: stop.wraps, scale: scale.figureScale)
                .position(x: x(stop.machine, column), y: y(stop.layer) + row * 0.27)
                .animation(still ? nil : .smooth(duration: 0.6), value: stop)
        }
        .frame(height: title + row * CGFloat(rows.count))
        .frame(maxWidth: 620 * scale.figureScale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("the 24 bytes are in \(["ana", "r1", "web"][stop.machine]), layer \(name(stop.layer)), inside \(lang.many(stop.wraps, "envelope", "envelopes", "envelope", "envelopes"))",
                                   "os 24 bytes estão em \(["ana", "r1", "web"][stop.machine]), camada \(name(stop.layer)), dentro de \(lang.many(stop.wraps, "envelope", "envelopes", "envelope", "envelopes"))"))
    }

    private func x(_ machine: Int, _ column: CGFloat) -> CGFloat { CGFloat(machine) * (column + gap) + column / 2 }
    private func y(_ layer: LayerStop.Layer) -> CGFloat { title + row * (CGFloat(rows.firstIndex(of: layer)!) + 0.5) }

    private func name(_ layer: LayerStop.Layer) -> String {
        switch layer {
        case .application: lang.t("application", "aplicação")
        case .tcp: "TCP"
        case .ip: "IP"
        case .ethernet: "Ethernet"
        }
    }

    private func pieces(_ machine: Int, _ layer: LayerStop.Layer) -> String {
        switch layer {
        case .application: "2 × ByteStream"
        case .tcp: "TCPSender\nTCPReceiver\nReassembler"
        case .ip: machine == 1 ? "Router" : lang.t("neighbor or gateway?", "vizinho ou gateway?")
        case .ethernet: machine == 1 ? "NetworkInterface\n× 3" : "NetworkInterface"
        }
    }

    private func cell(_ machine: Int, _ layer: LayerStop.Layer) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous), tint = Parcel.tint(layer)
        let shut = machine == 1 && (layer == .tcp || layer == .application), lit = stop.machine == machine && stop.layer == layer
        return VStack(alignment: .leading, spacing: 1) {
            Text(name(layer)).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(shut ? Theme.secondary : tint)
            Text(shut ? lang.t("does not open", "não abre") : pieces(machine, layer))
                .font(Theme.scaled(10, scale: scale, maxFactor: 1.4, design: shut || (layer == .ip && machine != 1) ? .default : .monospaced))
                .foregroundStyle(Theme.secondary)
                .lineLimit(3)
        }
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(shut ? .clear : tint.opacity(lit ? 0.26 : 0.08), in: shape)
        .overlay(shape.strokeBorder(shut ? Theme.tertiary.opacity(0.5) : tint.opacity(lit ? 1 : 0.35), style: StrokeStyle(lineWidth: lit ? 2 : 1, dash: shut ? [4, 3] : [])))
    }
}

/// The 24 bytes with the envelopes around them at that point.
private struct Parcel: View {
    let wraps: Int
    let scale: CGFloat

    static func tint(_ layer: LayerStop.Layer) -> Color {
        switch layer {
        case .application: LayerInk.application
        case .tcp: LayerInk.tcp
        case .ip: LayerInk.ip
        case .ethernet: LayerInk.ethernet
        }
    }

    var body: some View {
        ZStack {
            ForEach(Array([LayerStop.Layer.ethernet, .ip, .tcp].enumerated()), id: \.offset) { index, layer in
                let level = CGFloat(3 - index), on = Int(level) <= wraps, shape = RoundedRectangle(cornerRadius: 4 + level, style: .continuous)
                shape.fill(Theme.panel)
                    .overlay(shape.fill(Self.tint(layer).opacity(0.3)))
                    .overlay(shape.strokeBorder(Self.tint(layer), lineWidth: 1.5))
                    .frame(width: (36 + level * 13) * scale, height: (16 + level * 6) * scale)
                    .scaleEffect(on ? 1 : 0.6)
                    .opacity(on ? 1 : 0)
            }
            Text(verbatim: "24 B")
                .font(.system(size: 10 * scale, weight: .bold, design: .monospaced))
                .foregroundStyle(Theme.text)
                .frame(width: 36 * scale, height: 16 * scale)
                .background(LayerInk.application.opacity(0.4), in: .rect(cornerRadius: 4))
                .background(Theme.panel, in: .rect(cornerRadius: 4))
        }
    }
}
