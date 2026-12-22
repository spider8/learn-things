import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum LayersFigures: String, FigureGroup {
    case envelopes = "layer-envelopes"
    case machines = "layers-by-machine"
    case handshake = "handshake-segments"
    case wrap = "seqno-wrap"

    var body: some View {
        switch self {
        case .envelopes: EnvelopesFigure()
        case .machines: MachinesFigure()
        case .handshake: HandshakeFigure()
        case .wrap: WrapFigure()
        }
    }

    /// Um salto do datagrama de ana até web: quem põe o quadro no fio, para quem, e com que TTL.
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

    /// Um segmento do cenário Handshake, em números relativos.
    struct Segment {
        let fromAna: Bool
        let flags: String
        let seq: Int
        var ack: Int?
        var window: Int?
        var bytes: Int?
        let color: Color
    }

    static let segments = [
        Segment(fromAna: true, flags: "SYN", seq: 0, color: SegmentPalette.color(.syn)),
        Segment(fromAna: false, flags: "SYN+ACK", seq: 0, ack: 1, window: 32000, color: SegmentPalette.color(.syn)),
        Segment(fromAna: true, flags: "ACK+FIN", seq: 1, ack: 1, bytes: 24, color: SegmentPalette.color(.data)),
        Segment(fromAna: false, flags: "ACK", seq: 1, ack: 26, window: 31976, color: SegmentPalette.color(.ack)),
        Segment(fromAna: false, flags: "ACK+FIN", seq: 1, ack: 26, color: SegmentPalette.color(.fin)),
        Segment(fromAna: true, flags: "ACK", seq: 26, ack: 2, color: SegmentPalette.color(.ack)),
    ]

    static let anaISN: UInt32 = 4_294_966_796

    static func wire(_ absolute: Int) -> UInt32 { anaISN &+ UInt32(truncatingIfNeeded: absolute) }
}

/// Uma cor por camada, a mesma nas duas figuras.
private enum LayerInk {
    static let application = TokenPalette.identifier
    static let tcp = TokenPalette.type
    static let ip = TokenPalette.string
    static let ethernet = TokenPalette.keyword
}

/// O quadro por fora, os bytes da aplicação no fundo; o seletor troca o enlace.
private struct EnvelopesFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var hop = 0

    var body: some View {
        let at = LayersFigures.hops[hop]
        let changed = hop > 0 ? TokenPalette.number : Theme.text
        VStack(alignment: .leading, spacing: 12) {
            FigurePicker(label: lang.t("Link", "Enlace"), selection: $hop, options: [
                (0, lang.t("On the lan, ana → r1", "Na lan, ana → r1")), (1, lang.t("On the wan, r1 → web", "Na wan, r1 → web")),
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
                        ValueChip(name: lang.t("ports", "portas"), value: "50000 → 80", tint: Theme.text)
                        FigureNote(lang.t("seq, ack, window, flags", "seq, ack, janela, flags")).padding(.vertical, 4)
                    } inside: {
                        Envelope(name: "24 bytes", layer: lang.t("application", "aplicação"), tint: LayerInk.application) {
                            FigureTitle("“\(LayersFigures.data(lang))”", mono: true)
                        } inside: { EmptyView() }
                    }
                }
            }
            FigureNote(notes[hop], reserving: notes)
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

/// As três máquinas lado a lado, uma camada por linha, com os fios entre as `NetworkInterface`;
/// quando não cabem, uma sobre a outra na ordem do caminho.
private struct MachinesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        ViewThatFits(in: .horizontal) {
            across.fixedSize(horizontal: false, vertical: true)
            down
        }
        .frame(maxWidth: .infinity)
    }

    private var across: some View {
        Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 8) {
            GridRow {
                gap
                machine("ana")
                gap
                machine("r1")
                gap
                machine("web")
            }
            GridRow {
                layer(applicationName)
                applicationPieces
                gap
                gap
                gap
                applicationPieces
            }
            GridRow {
                layer("TCP")
                tcpPieces
                gap
                absent(lang.t("doesn't open the segment", "não abre o segmento"))
                gap
                tcpPieces
            }
            GridRow {
                layer("IP")
                absent(lang.t("no Router", "sem Router"))
                gap
                router
                gap
                absent(lang.t("no Router", "sem Router"))
            }
            GridRow {
                layer("Ethernet")
                interface
                wire("lan")
                routerInterfaces
                wire("wan")
                interface
            }
        }
    }

    private var down: some View {
        VStack(spacing: 0) {
            host("ana") {
                labeled(applicationName) { applicationPieces }
                labeled("TCP") { tcpPieces }
                labeled("Ethernet") { interface }
            }
            drop("lan")
            host("r1") {
                labeled("IP") { router }
                labeled("Ethernet") { routerInterfaces }
            }
            drop("wan")
            host("web") {
                labeled("Ethernet") { interface }
                labeled("TCP") { tcpPieces }
                labeled(applicationName) { applicationPieces }
            }
        }
    }

    private var applicationName: String { lang.t("Application", "Aplicação") }

    private var applicationPieces: some View {
        pieces([lang.t("application", "aplicação"), "2 × ByteStream"], LayerInk.application)
    }
    private var tcpPieces: some View { pieces(["TCPSender", "TCPReceiver", "Reassembler"], LayerInk.tcp) }
    private var router: some View { pieces(["Router"], LayerInk.ip) }
    private var interface: some View { pieces(["NetworkInterface"], LayerInk.ethernet) }
    private var routerInterfaces: some View { pieces(["3 × NetworkInterface"], LayerInk.ethernet) }

    private func pieces(_ names: [String], _ tint: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(names, id: \.self) { name in
                Text(name)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .fixedSize()
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(tint.opacity(0.14), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.55)))
        .accessibilityElement(children: .combine)
    }

    private func absent(_ text: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return FigureNote(text)
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .overlay(shape.strokeBorder(Theme.tertiary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
    }

    private var gap: some View { Color.clear.frame(width: 1, height: 1) }

    private func layer(_ name: String) -> some View {
        ZStack(alignment: .trailing) {
            // A mesma largura nas três máquinas, também quando cada uma é uma grade à parte.
            ForEach([applicationName, "Ethernet"], id: \.self) { FigureNote($0).hidden() }
            FigureNote(name)
        }
        .fixedSize()
        .padding(.trailing, 12)
    }

    private func machine(_ name: String) -> some View {
        let symbol = switch name {
        case "r1": "arrow.triangle.branch"
        case "web": "server.rack"
        default: "desktopcomputer"
        }
        return HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(Theme.secondary)
                .accessibilityHidden(true)
            FigureTitle(name)
        }
    }

    private func wire(_ name: String) -> some View {
        let height = 18 * scale.figureScale
        return VStack(spacing: 0) {
            FigureNote(name).fixedSize().frame(height: height)
            Theme.secondary.frame(height: 2)
            Color.clear.frame(height: height)
        }
        .frame(width: 44 * scale.figureScale)
    }

    private func drop(_ name: String) -> some View {
        HStack(spacing: 8) {
            Theme.secondary.frame(width: 2, height: 26 * scale.figureScale)
            FigureNote(name)
        }
        .padding(.leading, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func host(_ name: String, @ViewBuilder layers: () -> some View) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 8) {
                machine(name)
                Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 6) { layers() }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func labeled(_ name: String, @ViewBuilder content: () -> some View) -> some View {
        GridRow {
            layer(name)
            content()
        }
    }
}

private struct HandshakeFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        LaneDiagram(lanes: ["ana", "web"], events: LayersFigures.segments.enumerated().map { index, segment in
            .message(index, from: segment.fromAna ? 0 : 1, to: segment.fromAna ? 1 : 0, segment.flags, detail: detail(segment), tint: segment.color)
        })
    }

    private func detail(_ segment: LayersFigures.Segment) -> String {
        [
            "seq \(segment.seq)",
            segment.ack.map { "ack \($0)" },
            segment.window.map { lang.t("window \($0)", "janela \($0)") },
            segment.bytes.map { "\($0) bytes" },
        ].compactMap { $0 }.joined(separator: " · ")
    }
}

/// Os números de 32 bits num anel, com o começo de ana pouco antes do zero, e a tabela dos mesmos pontos.
private struct WrapFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var width: CGFloat = 0

    var body: some View {
        let ring = SequenceRing.natural.width * scale.figureScale
        VStack(spacing: 0) {
            Color.clear.frame(height: 0).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            if width >= ring + 380 * scale.figureScale {
                HStack(spacing: 20) {
                    SequenceRing().frame(width: ring)
                    table
                }
            } else {
                VStack(spacing: 16) {
                    SequenceRing()
                    table
                }
            }
        }
    }

    private var table: some View {
        FigureTable(
            header: [lang.t("Absolute", "Absoluto"), lang.t("Wire seqno", "Seqno no fio"), lang.t("What it is", "O que é")],
            rows: [
                row(0, "SYN"),
                row(1, lang.t("first data byte", "primeiro byte de dados")),
                row(499, lang.t("last before the wrap", "último antes da volta")),
                row(500, lang.t("back to zero", "de volta ao zero")),
                row(1001, lang.t("second segment starts", "começa o 2º segmento")),
                row(2001, lang.t("third segment starts", "começa o 3º segmento")),
            ],
            mono: [0, 1], trailing: [0, 1]
        )
    }

    private func row(_ absolute: Int, _ note: String) -> [String] {
        ["\(absolute)", "\(LayersFigures.wire(absolute))", note]
    }
}

private struct SequenceRing: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    static let natural = CGSize(width: 326, height: 210)

    /// O ângulo separa os pontos para que se leiam: em escala, os seis cairiam no mesmo lugar.
    private let points: [(absolute: Int, degrees: Double)] = [(0, -80), (1, -56), (499, -20), (500, 20), (1001, 56), (2001, 90)]

    var body: some View {
        FitDiagram(natural: Self.natural, upTo: scale.figureScale) { zoom in
            let radius = 78 * zoom
            let center = CGPoint(x: Self.natural.width / 2 * zoom, y: 112 * zoom)
            ZStack {
                arc(from: 90, to: 280, radius, center).stroke(Theme.tertiary, style: StrokeStyle(lineWidth: 2, dash: [3, 5]))
                arc(from: -80, to: 0, radius, center).stroke(TokenPalette.number, lineWidth: 5 * zoom)
                arc(from: 0, to: 90, radius, center).stroke(accent, lineWidth: 5 * zoom)
                Theme.text.frame(width: 2, height: 20 * zoom).position(place(0, radius, center))
                VStack(spacing: 2) {
                    Text("2³²").font(.system(size: 22 * zoom, weight: .bold))
                    Text(lang.t("numbers in\none lap", "números em\numa volta"))
                        .font(.system(size: 12 * zoom))
                        .foregroundStyle(Theme.secondary)
                        .multilineTextAlignment(.center)
                    Image(systemName: "arrow.clockwise").font(.system(size: 13 * zoom, weight: .semibold)).foregroundStyle(Theme.secondary)
                }
                .position(center)
                ForEach(points, id: \.absolute) { point in
                    let before = point.degrees < 0
                    let dot = place(point.degrees, radius, center)
                    Circle().fill(before ? TokenPalette.number : accent)
                        .stroke(Theme.panel, lineWidth: 2)
                        .frame(width: 13 * zoom, height: 13 * zoom)
                        .position(dot)
                    Text(verbatim: "\(LayersFigures.wire(point.absolute))")
                        .font(.system(size: 11.5 * zoom, weight: .semibold, design: .monospaced))
                        .foregroundStyle(before ? TokenPalette.number : accent)
                        .frame(width: 80 * zoom, alignment: before ? .trailing : .leading)
                        .position(x: dot.x + (before ? -50 : 50) * zoom, y: dot.y - (abs(point.degrees) < 40 ? 6 : 0) * zoom)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t(
            "A ring of 2³² numbers. The seqno climbs from \(LayersFigures.wire(0)) to \(LayersFigures.wire(499)), crosses the top to 0, and goes on to 501 and 1501.",
            "Um anel de 2³² números. O seqno sobe de \(LayersFigures.wire(0)) a \(LayersFigures.wire(499)), passa pelo alto para o 0 e segue até 501 e 1501."
        ))
    }

    /// Zero grau é o alto do anel, e o ângulo cresce no sentido do relógio.
    private func place(_ degrees: Double, _ radius: CGFloat, _ center: CGPoint) -> CGPoint {
        let angle = (degrees - 90) * .pi / 180
        return CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
    }

    private func arc(from: Double, to: Double, _ radius: CGFloat, _ center: CGPoint) -> Path {
        Path { $0.addArc(center: center, radius: radius, startAngle: .degrees(from - 90), endAngle: .degrees(to - 90), clockwise: false) }
    }
}
