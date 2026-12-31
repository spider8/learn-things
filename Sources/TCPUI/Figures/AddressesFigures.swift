import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

enum AddressesFigures: String, FigureGroup {
    case interfaces = "pocket-interfaces"
    case arp = "arp-before-syn"
    case routes = "longest-prefix"

    var body: some View {
        switch self {
        case .interfaces: InterfacesFigure()
        case .arp: ARPFigure()
        case .routes: RoutesFigure()
        }
    }
}

// What the figures show of the pocket network. AddressesFigureTests checks it against the engine.
nonisolated extension AddressesFigures {
    struct Interface: Hashable {
        let node: String
        let name: String
        let ip: String
        let mac: String
        let link: String
    }

    static let network = [
        Interface(node: "ana", name: "eth0", ip: "10.0.0.2", mac: "02:00:00:00:00:02", link: "lan"),
        Interface(node: "bia", name: "eth0", ip: "10.0.0.3", mac: "02:00:00:00:00:03", link: "lan"),
        Interface(node: "r1", name: "eth0", ip: "10.0.0.1", mac: "02:00:00:00:00:01", link: "lan"),
        Interface(node: "r1", name: "eth1", ip: "192.168.7.1", mac: "02:00:00:00:00:11", link: "wan"),
        Interface(node: "r1", name: "eth2", ip: "172.16.0.1", mac: "02:00:00:00:00:21", link: "isp"),
        Interface(node: "web", name: "eth0", ip: "192.168.7.10", mac: "02:00:00:00:00:10", link: "wan"),
    ]

    struct Route: Hashable {
        let prefix: String
        /// In bits, from the start of the address.
        let length: Int
        let interface: String
        let nextHop: String?

        var name: String { "\(prefix)/\(length)" }

        /// The first fixed bit that differs from the destination, counting from 1; `nil` if the
        /// route matches.
        func mismatch(_ destination: UInt32) -> Int? { IPv4.mismatch(destination, IPv4.number(prefix), length: length) }
    }

    static let routingTable = [
        Route(prefix: "0.0.0.0", length: 0, interface: "eth2", nextHop: "172.16.0.2"),
        Route(prefix: "192.168.0.0", length: 16, interface: "eth2", nextHop: "172.16.0.2"),
        Route(prefix: "10.0.0.0", length: 24, interface: "eth0", nextHop: nil),
        Route(prefix: "192.168.7.0", length: 24, interface: "eth1", nextHop: nil),
    ]
    /// Routes r1 doesn't have: they serve to show a prefix that ends in the middle of an octet.
    static let experiments = [
        Route(prefix: "172.16.0.0", length: 12, interface: "eth2", nextHop: "172.16.0.2"),
        Route(prefix: "192.168.0.0", length: 20, interface: "eth2", nextHop: "172.16.0.2"),
    ]
    static let destinations = ["192.168.7.10", "10.0.0.3", "8.8.8.8", "172.31.255.254", "172.32.0.1"]

    static func winner(for destination: UInt32, among routes: [Route] = routingTable) -> Route? {
        routes.filter { $0.mismatch(destination) == nil }.max { $0.length < $1.length }
    }
}

/// r1 with one interface on each network, and who is at the other end of each wire.
private struct InterfacesFigure: View {
    @Environment(\.textScale) private var scale

    var body: some View {
        ViewThatFits(in: .horizontal) {
            NetworkDrawing(scale: scale.figureScale * 1.12, wire: 110)
            NetworkDrawing(scale: scale.figureScale, wire: 34)
            NetworkDrawing(scale: 1, wire: 34)
        }
    }
}

private struct NetworkDrawing: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureAccent) private var accent
    let scale: CGFloat
    let wire: CGFloat

    private let router = AddressesFigures.network.filter { $0.node == "r1" }
    private var card: CGFloat { 148 * scale }
    private let margin: CGFloat = 8

    var body: some View {
        VStack(alignment: .trailing, spacing: 14) {
            Text("r1")
                .font(.system(size: 13 * scale, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.text)
                .frame(width: card)
            ForEach(router, id: \.self) { interface in
                HStack(spacing: 0) {
                    neighbors(on: interface.link)
                    cable(interface.link)
                    address(interface, title: interface.name)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(margin)
        .background(alignment: .trailing) {
            let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
            shape.fill(accent.opacity(0.1))
                .overlay(shape.strokeBorder(accent.opacity(0.5)))
                .frame(width: card + 2 * margin)
        }
        .fixedSize()
    }

    private func hosts(on link: String) -> [AddressesFigures.Interface] {
        AddressesFigures.network.filter { $0.link == link && $0.node != "r1" }
    }

    private func neighbors(on link: String) -> some View {
        let hosts = hosts(on: link)
        return VStack(spacing: 8) {
            ForEach(hosts, id: \.self) { address($0, title: "\($0.node) · \($0.name)") }
            if hosts.isEmpty {
                Text(lang.t("ISP: nobody answers", "provedor: ninguém responde"))
                    .font(.system(size: 11 * scale))
                    .foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.center)
                    .padding(6)
                    .frame(width: card)
                    .frame(maxHeight: .infinity)
                    .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                        .strokeBorder(Theme.tertiary, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
            }
        }
    }

    private func cable(_ link: String) -> some View {
        Cable(ends: max(hosts(on: link).count, 1))
            .stroke(Theme.tertiary, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
            .frame(width: wire + margin)
            .overlay {
                // On top of the stretch between the trunk and r1's box.
                Text(link)
                    .font(.system(size: 11 * scale, weight: .semibold, design: .monospaced))
                    .foregroundStyle(accent)
                    .fixedSize()
                    .offset(x: ((wire + margin) * Cable.trunk - margin) / 2, y: -10 * scale)
            }
    }

    private func address(_ interface: AddressesFigures.Interface, title: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 12 * scale, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.text)
            Grid(alignment: .leading, horizontalSpacing: 4, verticalSpacing: 1) {
                line("IP", interface.ip)
                line("MAC", interface.mac)
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 6)
        .frame(width: card, alignment: .leading)
        .background(Theme.fill, in: shape)
        .background(Theme.panel, in: shape)
        .overlay(shape.strokeBorder(Theme.hairline))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(interface.node) \(interface.name), \(interface.link), IP \(interface.ip), MAC \(interface.mac)")
    }

    private func line(_ name: String, _ value: String) -> some View {
        GridRow {
            Text(name).font(.system(size: 10 * scale)).foregroundStyle(Theme.secondary)
            Text(value).font(.system(size: 10.5 * scale, design: .monospaced)).foregroundStyle(Theme.text)
        }
        .lineLimit(1)
        .fixedSize()
    }
}

/// A network's wire: the left ends join and continue to r1's interface.
private struct Cable: Shape {
    /// Where, along the width, the ends join.
    static let trunk: CGFloat = 0.22
    let ends: Int

    func path(in rect: CGRect) -> Path {
        let trunk = rect.minX + rect.width * Self.trunk
        return Path { path in
            for end in 0..<ends {
                let y = rect.minY + rect.height * (CGFloat(end) + 0.5) / CGFloat(ends)
                path.move(to: CGPoint(x: rect.minX, y: y))
                path.addLine(to: CGPoint(x: trunk, y: y))
                path.addLine(to: CGPoint(x: trunk, y: rect.midY))
            }
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}

/// r1's table compared, bit by bit, with the chosen destination.
private struct RoutesFigure: View {
    private typealias Route = AddressesFigures.Route

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var destination = IPv4.number(AddressesFigures.destinations[0])
    @State private var enabled = Set(AddressesFigures.routingTable)

    var body: some View {
        let winner = AddressesFigures.winner(for: destination, among: Array(enabled)), s = scale.figureScale
        VStack(spacing: 16) {
            FigureGuess(
                question: lang.t("Suppose r1 loses the 192.168.7.0/24 route. Where does a datagram for 192.168.7.10 go?", "Suponha que r1 perca a rota 192.168.7.0/24. Para onde vai um datagrama para 192.168.7.10?"),
                options: ["eth1", "eth2", lang.t("it is dropped", "é descartado")], answer: 1,
                why: lang.t("Out eth2, to the ISP. The /16 still matches, with 16 fixed bits, and beats the /0. Nothing warns r1 that this is the wrong way. Turn the /24 off below and check.",
                            "Pela eth2, para o provedor. A /16 ainda casa, com 16 bits fixos, e vence a /0. Nada avisa r1 de que esse é o caminho errado. Desligue a /24 aqui embaixo e confira."))
            FigurePicker(label: lang.t("Destination", "Destino"), selection: $destination,
                         options: AddressesFigures.destinations.map { (IPv4.number($0), $0) })
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        FigureTitle(lang.t("destination", "destino"), color: Theme.secondary)
                        FigureTitle(IPv4.text(destination), color: TokenPalette.identifier, mono: true)
                        FigureNote(lang.t("click a bit to flip it", "clique num bit para trocá-lo"))
                    }
                    BitRow { bit in
                        Button { destination ^= 1 << (31 - bit) } label: { cell(value(destination, bit), TokenPalette.identifier, .full) }
                            .buttonStyle(.plain)
                            .accessibilityLabel(lang.t("bit \(bit + 1): \(value(destination, bit))", "bit \(bit + 1): \(value(destination, bit))"))
                    }
                }
                ForEach(AddressesFigures.routingTable + AddressesFigures.experiments, id: \.self) { route in row(route, winner) }
            }
            .frame(maxWidth: 560 * s)
            FigureNote(note(winner), reserving: reserved, lines: .center).frame(maxWidth: 560 * s)
        }
    }

    private func row(_ route: Route, _ winner: Route?) -> some View {
        let on = enabled.contains(route), miss = route.mismatch(destination), prefix = IPv4.number(route.prefix)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Toggle(isOn: Binding(get: { on }, set: { if $0 { enabled.insert(route) } else { enabled.remove(route) } })) {
                    FigureTitle(route.name, color: on ? Theme.text : Theme.secondary, mono: true)
                }
                .toggleStyle(.checkbox)
                .figureControls()
                FigureNote(lang.t("out \(route.interface)", "sai pela \(route.interface)"))
                Spacer(minLength: 0)
                if !on {
                    FigureNote(lang.t("off", "desligada"))
                } else if let miss {
                    Pill(text: lang.t("differs at bit \(miss)", "difere no bit \(miss)"), color: Theme.fail, symbol: "xmark")
                } else if route == winner {
                    Pill(text: lang.t("wins", "vence"), color: Theme.pass, symbol: "checkmark")
                } else {
                    Pill(text: lang.t("matches", "casa"), color: Theme.secondary, symbol: "equal")
                }
            }
            BitRow { bit in
                if bit >= route.length {
                    cell("", Theme.tertiary, .free)
                } else if let miss, bit + 1 >= miss {
                    cell(value(prefix, bit), bit + 1 == miss ? Theme.fail : Theme.tertiary, bit + 1 == miss ? .full : .skipped)
                } else {
                    cell(value(prefix, bit), Theme.pass, .full)
                }
            }
            .opacity(on ? 1 : 0.4)
            .accessibilityHidden(true)
        }
    }

    private func value(_ number: UInt32, _ bit: Int) -> String { number >> (31 - bit) & 1 == 1 ? "1" : "0" }

    private enum Look { case full, skipped, free }

    /// One bit. A free one stays empty; what the comparison never looked at is faded.
    private func cell(_ text: String, _ tint: Color, _ look: Look) -> some View {
        let shape = RoundedRectangle(cornerRadius: 2.5, style: .continuous)
        return Text(text)
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(look == .full ? tint : Theme.secondary)
            .fixedSize()
            .frame(maxWidth: .infinity)
            .frame(height: 18 * scale.figureScale)
            .background(tint.opacity(look == .full ? 0.2 : 0), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(look == .free ? 0.45 : 0.6), style: StrokeStyle(lineWidth: 0.8, dash: look == .free ? [2, 2] : [])))
            .contentShape(.rect)
    }

    private func note(_ winner: Route?) -> String {
        guard let winner else { return lang.t("No route matches. r1 drops the datagram.", "Nenhuma rota casa. r1 descarta o datagrama.") }
        let lengths = Set(enabled.filter { $0.mismatch(destination) == nil }.map(\.length)).sorted().map { "/\($0)" }
        let choice = lengths.count == 1
            ? lang.t("Only \(lengths[0]) matches.", "Só a \(lengths[0]) casa.")
            : lang.t("\(lengths.formatted(.list(type: .and).locale(lang.locale))) match, and **/\(winner.length)** has the most fixed bits.",
                     "Casam \(lengths.formatted(.list(type: .and).locale(lang.locale))), e a **/\(winner.length)** tem mais bits fixos.")
        return choice + " " + lang.t("It leaves via \(winner.interface), and the next hop is `\(winner.nextHop ?? IPv4.text(destination))`.",
                                     "Sai pela \(winner.interface), e o próximo salto é `\(winner.nextHop ?? IPv4.text(destination))`.")
    }

    private var reserved: [String] {
        [lang.t("/0, /16, /20, and /24 match, and **/24** has the most fixed bits. It leaves via eth1, and the next hop is `192.168.7.10`.",
                "Casam /0, /16, /20 e /24, e a **/24** tem mais bits fixos. Sai pela eth1, e o próximo salto é `192.168.7.10`.")]
    }
}

/// Thirty-two cells in four groups of eight.
private struct BitRow<Cell: View>: View {
    @ViewBuilder let cell: (Int) -> Cell

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<4, id: \.self) { octet in
                HStack(spacing: 1) { ForEach(0..<8, id: \.self) { cell(octet * 8 + $0) } }
            }
        }
    }
}
