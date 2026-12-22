import LearnCore
import LearnUI
import SwiftUI
import TCPCore

/// The stage: pocket network nodes, links, and frames in flight at the current step.
struct TopologyView: View {
    @Environment(NetworkLab.self) private var lab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        stage
            .overlay {
                if lab.loading { ProgressView(lang.t("Running simulation…", "Rodando a simulação…")) }
            }
    }

    private var stage: some View {
        GeometryReader { geo in
            let layout = StageLayout(size: geo.size, textScale: scale)
            let topology = lab.simulation?.topology
            let labels = layout.wireLabels(topology)
            ZStack(alignment: .topLeading) {
                Wires(layout: layout, labels: labels)
                Internet(address: topology?.routes.first { $0.length == 0 }?.nextHop, zoom: layout.zoom)
                    .position(layout.internet)
                ForEach(StageLayout.nodeNames, id: \.self) { name in
                    let node = topology?.node(name)
                    NodeCard(
                        name: name,
                        node: node,
                        status: status(of: name, node: node),
                        active: lab.event?.node == name,
                        cardSize: layout.cardSize,
                        zoom: layout.zoom
                    )
                    .position(layout.point(name))
                }
                ForEach(placed(layout, labels: labels)) { item in
                    let frames = item.cluster.packets.map(\.flight.frame)
                    let picked = lab.pickedFrame.flatMap(frames.firstIndex)
                    PacketChip(packet: item.cluster.packets[0], frame: item.frame, text: item.text, count: frames.count,
                               picked: picked != nil, fontSize: layout.chipSize) {
                        // Each click on a cluster shows the next frame in it.
                        lab.pickedFrame = frames[picked.map { ($0 + 1) % frames.count } ?? 0]
                    }
                    .position(item.point)
                    .transition(.opacity.combined(with: .scale(scale: 0.6)))
                }
            }
            .opacity(lab.loading ? 0.4 : 1)
            .animation(reduceMotion ? nil : .easeInOut(duration: lab.stepAnimationDuration), value: lab.step)
        }
    }

    /// Subtitle under the node address: router role, or current TCP connection states.
    private func status(of name: String, node: Topology.Node?) -> String? {
        if let node, node.kind == "router" {
            return lang.t("router · \(node.ifaces.count) interfaces", "roteador · \(node.ifaces.count) interfaces")
        }
        let states = lab.connections.filter { $0.node == name }.map(\.state)
        return states.isEmpty ? nil : states.joined(separator: " · ")
    }

    private struct Placed: Identifiable {
        let cluster: Playback.Cluster
        let frame: Frame?
        let text: String
        let point: CGPoint
        var id: Int { cluster.id }
    }

    private func placed(_ layout: StageLayout, labels: [StageLayout.WireLabel]) -> [Placed] {
        var taken = layout.obstacles(labels: labels)
        var copies: [(frame: Int, at: CGPoint)] = []
        return lab.packets.compactMap { cluster in
            let packet = cluster.packets[cluster.packets.count / 2]
            let id = packet.flight.frame
            let origin = layout.position(of: packet.flight, at: packet.progress)
            if copies.contains(where: { $0.frame == id && hypot($0.at.x - origin.x, $0.at.y - origin.y) < 1 }) {
                return nil
            }
            copies.append((id, origin))
            let frame = lab.simulation?.frames[id]
            let text = cluster.kind.map { "\($0) ×\(cluster.packets.count)" } ?? frame?.label ?? "?"
            let size = FrameChip.size(text: text, lost: packet.vanishing, fontSize: layout.chipSize)
            let spot = layout.freeSpot(for: size, near: origin, avoiding: taken)
            taken.append(spot)
            return Placed(cluster: cluster, frame: frame, text: text, point: CGPoint(x: spot.midX, y: spot.midY))
        }
    }
}

/// Layout coordinates on the stage, adapting geometry to available width while keeping all labels readable.
struct StageLayout {
    static let nodeNames = ["ana", "bia", "r1", "web"]
    private static let chipBase: CGFloat = 10.5
    private static let wireBase: CGFloat = 10.5

    struct WireLabel: Identifiable {
        let link: String
        let text: String
        let point: CGPoint
        var id: String { link }
    }

    let size: CGSize
    let textScale: CGFloat

    /// In a stage closer to a square, web moves up: the cards no longer share a row and can be
    /// wider.
    private var tall: Bool { size.height > size.width * 0.62 }

    /// Cards, labels, and packets grow with the stage.
    var zoom: CGFloat {
        let drawing = tall ? CGSize(width: 640, height: 420) : CGSize(width: 790, height: 250)
        return min(max(min(size.width / drawing.width, size.height / drawing.height), 1), 1.8)
    }
    var chipSize: CGFloat { Self.chipBase * zoom * min(max(textScale, 1), 1.2) }
    var wireLabelSize: CGFloat { Self.wireBase * zoom * min(max(textScale, 1), 1.2) }
    var internetSize: CGSize { CGSize(width: 176 * zoom, height: 50 * zoom) }

    /// Adaptive node card size: full width when room allows, compact on narrow windows without shrinking fonts.
    var cardSize: CGSize {
        let width = min(164 * zoom, max(116, floor((size.width - 72) / 3)))
        let height: CGFloat = size.height < 210 ? 58 : 66 * zoom
        return CGSize(width: width, height: height)
    }

    func point(_ node: String) -> CGPoint {
        switch node {
        case "ana": CGPoint(x: leftColumn, y: 0.22 * size.height)
        case "bia": CGPoint(x: leftColumn, y: 0.74 * size.height)
        case "r1": CGPoint(x: 0.50 * size.width, y: 0.48 * size.height)
        case "web": CGPoint(x: min(0.87 * size.width, size.width - cardSize.width / 2 - Self.edge), y: (tall ? 0.24 : 0.42) * size.height)
        default: internet
        }
    }

    private static let edge: CGFloat = 12
    private var leftColumn: CGFloat { max(0.12 * size.width, cardSize.width / 2 + Self.edge) }

    var hub: CGPoint {
        let leftEdge = leftColumn + cardSize.width / 2
        let midEdge = point("r1").x - cardSize.width / 2
        return CGPoint(x: (leftEdge + midEdge) / 2, y: 0.48 * size.height)
    }

    var internet: CGPoint {
        CGPoint(
            x: min(0.74 * size.width, size.width - internetSize.width / 2 - Self.edge),
            y: min(0.80 * size.height, size.height - internetSize.height / 2 - 8)
        )
    }

    func wireLabels(_ topology: Topology?) -> [WireLabel] {
        ["lan", "wan", "isp"].map { link in
            let latency = topology?.links.first { $0.name == link }?.latency
            let text = latency.map { "\(link) · \($0) ms" } ?? link
            let width = Self.textWidth(text, size: wireLabelSize)
            return WireLabel(link: link, text: text, point: labelPoint(link, width: width))
        }
    }

    /// Next to its wire, clear of the line; where the cards leave no gap for it, beside them.
    private func labelPoint(_ link: String, width: CGFloat) -> CGPoint {
        let r1 = point("r1"), web = point("web"), ana = point("ana"), bia = point("bia")
        let card = cardSize, line = wireLabelSize * 1.4
        switch link {
        case "lan":
            let start = hub.x + 2
            let fits = start + width <= r1.x - card.width / 2 - 2
            return fits ? CGPoint(x: start + width / 2, y: hub.y + line) : CGPoint(x: ana.x, y: (ana.y + bia.y) / 2)
        case "wan" where tall:
            return beside(from: edge(from: r1, toward: web, margin: 0), to: edge(from: web, toward: r1, margin: 0), width: width)
        case "wan":
            let gap = web.x - r1.x - card.width
            let middle = CGPoint(x: (r1.x + web.x) / 2, y: (r1.y + web.y) / 2)
            return CGPoint(x: middle.x, y: gap >= width + 8 ? middle.y - line : web.y - card.height / 2 - line * 0.7)
        default:
            return beside(from: edge(from: r1, toward: cloud, margin: 0), to: internetEnd, width: width)
        }
    }

    /// To the right of a slanted wire's middle, as far as the line needs to clear the text.
    private func beside(from: CGPoint, to: CGPoint, width: CGFloat) -> CGPoint {
        let slope = abs(to.y - from.y) / max(to.x - from.x, 1)
        let clear = max(8, wireLabelSize * 0.85 / max(slope, 0.05))
        return CGPoint(x: (from.x + to.x) / 2 + clear + width / 2, y: (from.y + to.y) / 2)
    }

    /// The cloud on top of the ISP's text, where its wire arrives.
    private var cloud: CGPoint { CGPoint(x: internet.x, y: internet.y - 17 * zoom) }

    var internetEnd: CGPoint {
        let r1 = point("r1")
        let length = max(hypot(cloud.x - r1.x, cloud.y - r1.y), 1)
        let short = 16 * zoom / length
        return CGPoint(x: cloud.x + (r1.x - cloud.x) * short, y: cloud.y + (r1.y - cloud.y) * short)
    }

    func obstacles(labels: [WireLabel]) -> [CGRect] {
        let cards = Self.nodeNames.map { CGRect(center: point($0), size: cardSize) }
        let texts = labels.map { label in
            CGRect(center: label.point, size: CGSize(width: Self.textWidth(label.text, size: wireLabelSize) + 4, height: wireLabelSize * 1.35))
        }
        return cards + [CGRect(center: internet, size: internetSize)] + texts
    }

    func freeSpot(for chip: CGSize, near origin: CGPoint, avoiding taken: [CGRect]) -> CGRect {
        let bounds = CGRect(origin: .zero, size: size).insetBy(dx: 4, dy: 4)
        let start = CGRect(center: origin, size: chip)
        for nudge in Self.nudges {
            let spot = start.offsetBy(dx: nudge.dx * zoom, dy: nudge.dy * zoom)
            if bounds.contains(spot), !taken.contains(where: { $0.insetBy(dx: -2, dy: -2).intersects(spot) }) {
                return spot
            }
        }
        return start
    }

    private static let nudges: [CGVector] = {
        let all = stride(from: -120, through: 120, by: 6).flatMap { dx in
            stride(from: -72, through: 72, by: 4).map { dy in CGVector(dx: dx, dy: dy) }
        }
        return all.sorted { hypot($0.dx, $0.dy) < hypot($1.dx, $1.dy) }
    }()

    static func textWidth(_ text: String, size: CGFloat) -> CGFloat {
        CGFloat(text.count) * size * 0.6
    }

    func path(of flight: Playback.Flight) -> [CGPoint] {
        let start = point(flight.from)
        let end = flight.to.map(point) ?? cloud
        let middle = flight.link == "lan" ? [hub] : []
        var points = [start] + middle + [end]
        points[0] = edge(from: points[0], toward: points[1], margin: 10)
        if flight.to != nil {
            points[points.count - 1] = edge(from: points[points.count - 1], toward: points[points.count - 2], margin: 10)
        }
        return points
    }

    private func edge(from center: CGPoint, toward target: CGPoint, margin: CGFloat) -> CGPoint {
        let dx = target.x - center.x, dy = target.y - center.y
        let hw = cardSize.width / 2 + margin, hh = cardSize.height / 2 + margin
        let t = min(dx == 0 ? .infinity : hw / abs(dx), dy == 0 ? .infinity : hh / abs(dy), 1)
        return CGPoint(x: center.x + dx * t, y: center.y + dy * t)
    }

    func position(of flight: Playback.Flight, at progress: Double) -> CGPoint {
        let points = path(of: flight)
        let lengths = zip(points, points.dropFirst()).map { hypot($1.x - $0.x, $1.y - $0.y) }
        var remaining = lengths.reduce(0, +) * progress
        for (i, length) in lengths.enumerated() {
            if remaining <= length || i == lengths.count - 1 {
                let f = length > 0 ? min(remaining / length, 1) : 0
                let a = points[i], b = points[i + 1]
                return CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
            }
            remaining -= length
        }
        return points.first ?? .zero
    }
}

private extension CGRect {
    init(center: CGPoint, size: CGSize) {
        self.init(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
    }
}

private extension Stage {
    static let hostTint = Color(hex: 0x86AEFF)
    static let routerTint = Color(hex: 0x58D3C4)
    static let serverTint = Color(hex: 0xF2B15C)
}

extension SegmentPalette {
    static func color(for frame: Frame) -> Color {
        frame.tcp?.retransmit == true ? retransmit : color(frame.tag)
    }

    static let ink = Color(hex: 0x0C1020)
}

struct FrameChip: View {
    let text: String
    let color: Color
    var lost = false
    var fontSize: CGFloat = 10.5

    private static let spacing: CGFloat = 4

    var body: some View {
        HStack(spacing: Self.spacing) {
            if lost { Image(systemName: "xmark").font(.system(size: Theme.minimumSize, weight: .heavy)) }
            Text(text).font(.system(size: fontSize, weight: .bold, design: .monospaced))
        }
        .foregroundStyle(SegmentPalette.ink)
        .padding(.horizontal, fontSize * 0.66)
        .frame(height: fontSize * 1.9)
        .background(color, in: .capsule)
        .environment(\.colorScheme, .dark)
    }

    static func size(text: String, lost: Bool, fontSize: CGFloat = 10.5) -> CGSize {
        let icon = lost ? Theme.minimumSize + spacing + 2 : 0
        let width = StageLayout.textWidth(text, size: fontSize) + fontSize * 1.32 + icon + 4
        return CGSize(width: width, height: fontSize * 1.9)
    }
}

private struct Wires: View {
    let layout: StageLayout
    let labels: [StageLayout.WireLabel]

    var body: some View {
        ZStack {
            Path { p in
                p.move(to: layout.point("ana"))
                p.addLine(to: layout.hub)
                p.addLine(to: layout.point("r1"))
                p.move(to: layout.point("bia"))
                p.addLine(to: layout.hub)
                p.move(to: layout.point("r1"))
                p.addLine(to: layout.point("web"))
            }
            .stroke(Stage.wire, lineWidth: 2)

            Path { p in
                p.move(to: layout.point("r1"))
                p.addLine(to: layout.internetEnd)
            }
            .stroke(Stage.wire, style: StrokeStyle(lineWidth: 2, dash: [5, 5]))

            Circle().fill(Stage.nodeBorder).frame(width: 9 * layout.zoom, height: 9 * layout.zoom).position(layout.hub)

            ForEach(labels) { label in
                Text(label.text)
                    .font(.system(size: layout.wireLabelSize, weight: .medium, design: .monospaced))
                    .foregroundStyle(Stage.address)
                    .fixedSize()
                    .position(label.point)
            }
        }
    }
}

private struct NodeCard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let name: String
    let node: Topology.Node?
    let status: String?
    let active: Bool
    let cardSize: CGSize
    let zoom: CGFloat

    /// The router has two addresses: one per line where the card is too narrow for both.
    private var splitAddress: Bool {
        node?.kind == "router" && cardSize.width - 20 * zoom < StageLayout.textWidth(address, size: 10.5 * zoom * min(max(scale, 1), 1.15))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3 * zoom) {
            HStack(spacing: 6 * zoom) {
                Image(systemName: symbol)
                    .font(Theme.scaled(12 * zoom, scale: scale, maxFactor: 1.2, weight: .semibold))
                    .foregroundStyle(tint)
                Text(name)
                    .font(Theme.scaled(13 * zoom, scale: scale, maxFactor: 1.25, weight: .bold))
            }
            Text(splitAddress ? address.replacingOccurrences(of: " · ", with: "\n") : address)
                .font(Theme.scaled(10.5 * zoom, scale: scale, maxFactor: 1.15, design: .monospaced))
                .foregroundStyle(Stage.address)
                .lineLimit(splitAddress ? 2 : 1)
            if !splitAddress {
                Text(status ?? "—")
                    .font(Theme.scaled(10.5 * zoom, scale: scale, maxFactor: 1.15, weight: .medium))
                    .foregroundStyle(Stage.muted)
                    .lineLimit(1)
            }
        }
        .foregroundStyle(Stage.text)
        .padding(.horizontal, 10 * zoom)
        .frame(width: cardSize.width, height: cardSize.height, alignment: .leading)
        .background(Stage.node, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
                .strokeBorder(active ? Theme.link : Stage.nodeBorder, lineWidth: active ? 2.5 : 1.25)
        )
        .shadow(color: active ? Theme.link.opacity(0.35) : .clear, radius: 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var parts = [name]
        if !address.isEmpty { parts.append(address) }
        if let status { parts.append(status) }
        if active { parts.append(lang.t("active on this step", "age neste passo")) }
        return parts.joined(separator: ", ")
    }

    private var symbol: String {
        switch name {
        case "r1": "arrow.triangle.branch"
        case "web": "server.rack"
        default: "desktopcomputer"
        }
    }

    private var tint: Color {
        switch name {
        case "r1": Stage.routerTint
        case "web": Stage.serverTint
        default: Stage.hostTint
        }
    }

    private var address: String {
        guard let node else { return "" }
        return node.kind == "router" ? node.ifaces.map(\.ip).prefix(2).joined(separator: " · ") : node.ifaces.first?.ip ?? ""
    }
}

private struct Internet: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let address: String?
    let zoom: CGFloat

    var body: some View {
        VStack(spacing: 3 * zoom) {
            Image(systemName: "cloud").font(.system(size: 17 * zoom)).foregroundStyle(Stage.address)
            Text(lang.t("isp", "provedor"))
                .font(Theme.scaled(11 * zoom, scale: scale, maxFactor: 1.2, weight: .semibold))
                .foregroundStyle(Stage.text)
            Text([address, lang.t("no one answers", "ninguém responde")].compactMap { $0 }.joined(separator: " · "))
                .font(Theme.scaled(10 * zoom, scale: scale, maxFactor: 1.15, design: .monospaced))
                .foregroundStyle(Stage.address)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

private struct PacketChip: View {
    @Environment(\.appLanguage) private var lang
    let packet: Playback.Packet
    let frame: Frame?
    let text: String
    let count: Int
    let picked: Bool
    let fontSize: CGFloat
    let pick: () -> Void

    var body: some View {
        Button(action: pick) {
            FrameChip(text: text, color: color, lost: packet.vanishing, fontSize: fontSize)
                .overlay(Capsule().strokeBorder(.white.opacity(picked ? 0.9 : 0), lineWidth: 2))
                .fixedSize()
        }
        .buttonStyle(.plain)
        .help(packet.vanishing
              ? lang.t("Lost on link \(packet.flight.link)", "Perdido no enlace \(packet.flight.link)")
              : count > 1
                ? lang.t("\(count) frames: each click shows the next one in the inspector", "\(count) quadros: cada clique mostra o próximo no painel")
                : lang.t("Show in inspector", "Mostrar no painel"))
        .accessibilityLabel(accessibilityText)
        .accessibilityHint(lang.t("Shows the frame in the inspector", "Mostra o quadro no painel"))
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    private var color: Color {
        if packet.vanishing { return SegmentPalette.lost }
        return frame.map(SegmentPalette.color(for:)) ?? Theme.secondary
    }

    private var accessibilityText: String {
        let target = packet.flight.to ?? lang.t("the ISP", "o provedor")
        var parts = [
            frame == nil ? lang.t("Frame", "Quadro") : text,
            lang.t("from \(packet.flight.from) to \(target)", "de \(packet.flight.from) para \(target)"),
        ]
        if frame?.tcp?.retransmit == true { parts.append(lang.t("retransmission", "retransmissão")) }
        if packet.vanishing {
            parts.append(lang.t("lost on link \(packet.flight.link)", "perdido no enlace \(packet.flight.link)"))
        }
        return parts.joined(separator: ", ")
    }
}
