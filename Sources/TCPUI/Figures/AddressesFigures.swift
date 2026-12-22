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

// O que as figuras mostram da rede de bolso. O AddressesFigureTests confere com o motor.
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

    /// Um quadro posto no fio, do nó que manda ao que responde ou recebe.
    struct Sent: Hashable {
        enum Content: Hashable {
            case request(ip: String)
            case reply(ip: String, mac: String)
            case syn(ttl: Int)
        }

        let time: Int
        let from: String
        let to: String
        let link: String
        let content: Content
    }

    static let handshake = [
        Sent(time: 0, from: "ana", to: "r1", link: "lan", content: .request(ip: "10.0.0.1")),
        Sent(time: 1, from: "r1", to: "ana", link: "lan", content: .reply(ip: "10.0.0.1", mac: "02:00:00:00:00:01")),
        Sent(time: 2, from: "ana", to: "r1", link: "lan", content: .syn(ttl: 64)),
        Sent(time: 3, from: "r1", to: "web", link: "wan", content: .request(ip: "192.168.7.10")),
        Sent(time: 23, from: "web", to: "r1", link: "wan", content: .reply(ip: "192.168.7.10", mac: "02:00:00:00:00:10")),
        Sent(time: 43, from: "r1", to: "web", link: "wan", content: .syn(ttl: 63)),
    ]
    static let synArrival = 63

    struct Route: Hashable {
        let prefix: String
        /// Em bits; as rotas da rede de bolso param sempre no fim de um octeto.
        let length: Int
        let interface: String
        let nextHop: String?

        var name: String { "\(prefix)/\(length)" }
        var fixedOctets: Int { length / 8 }

        func matches(_ destination: String) -> Bool {
            octets(destination).prefix(fixedOctets) == octets(prefix).prefix(fixedOctets)
        }
    }

    static let routingTable = [
        Route(prefix: "0.0.0.0", length: 0, interface: "eth2", nextHop: "172.16.0.2"),
        Route(prefix: "192.168.0.0", length: 16, interface: "eth2", nextHop: "172.16.0.2"),
        Route(prefix: "10.0.0.0", length: 24, interface: "eth0", nextHop: nil),
        Route(prefix: "192.168.7.0", length: 24, interface: "eth1", nextHop: nil),
    ]
    static let destinations = ["192.168.7.10", "10.0.0.3", "8.8.8.8"]

    static func winner(for destination: String) -> Route? {
        routingTable.filter { $0.matches(destination) }.max { $0.length < $1.length }
    }

    fileprivate static func octets(_ ip: String) -> [String] { ip.split(separator: ".").map(String.init) }
}

/// r1 com uma interface em cada rede, e quem está na outra ponta de cada fio.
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
                // Em cima do trecho entre o tronco e a caixa de r1.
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

/// O fio de uma rede: as pontas da esquerda se juntam e seguem até a interface de r1.
private struct Cable: Shape {
    /// Onde, na largura, as pontas se juntam.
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

/// O começo do Handshake: em cada enlace, uma pergunta e uma resposta ARP antes do SYN.
private struct ARPFigure: View {
    @Environment(\.appLanguage) private var lang
    private let lanes = ["ana", "r1", "web"]

    var body: some View {
        LaneDiagram(lanes: lanes, events: AddressesFigures.handshake.enumerated().map(event) + [
            .note(AddressesFigures.handshake.count, time: "\(AddressesFigures.synArrival) ms", at: 2,
                  lang.t("SYN arrived", "o SYN chegou"), tint: SegmentPalette.color(.syn)),
        ])
    }

    private func event(_ id: Int, _ sent: AddressesFigures.Sent) -> LaneEvent {
        let title: String, detail: String, tag: FrameTag
        switch sent.content {
        case .request(let ip):
            title = lang.t("ARP: who has \(ip)?", "ARP: quem tem \(ip)?")
            detail = lang.t("to everyone on the \(sent.link)", "para todos na \(sent.link)")
                + (sent.from == "ana" ? lang.t(", reply to 10.0.0.2", ", responda a 10.0.0.2") : "")
            tag = .arp
        case .reply(let ip, let mac):
            title = lang.t("ARP: \(ip) is at", "ARP: \(ip) está em")
            detail = "`\(mac)`"
            tag = .arp
        case .syn(let ttl):
            title = ttl == 64 ? "SYN, TTL 64" : lang.t("same SYN, TTL \(ttl)", "o mesmo SYN, TTL \(ttl)")
            detail = lang.t("IPv4 to 192.168.7.10", "IPv4 para 192.168.7.10")
            tag = .syn
        }
        return .message(id, time: "\(sent.time) ms", from: lanes.firstIndex(of: sent.from)!, to: lanes.firstIndex(of: sent.to)!,
                        title, detail: detail, tint: SegmentPalette.color(tag))
    }
}

/// A tabela de r1 comparada, octeto a octeto, com o destino escolhido.
private struct RoutesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var destination = AddressesFigures.destinations[0]

    private typealias Route = AddressesFigures.Route
    private enum Verdict: CaseIterable { case wins, matches, fails }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Destination", "Destino"), selection: $destination,
                         options: AddressesFigures.destinations.map { ($0, $0) })
            ViewThatFits(in: .horizontal) { wide; narrow }
            // Como o `reserving` da nota, mas com a frase mais curta também no centro.
            ZStack(alignment: .top) {
                ForEach(AddressesFigures.destinations, id: \.self) { FigureNote(note($0), lines: .center).hidden() }
                FigureNote(note(destination), lines: .center)
            }
            .frame(maxWidth: 600 * scale.figureScale)
        }
    }

    private var wide: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
            GridRow {
                LabelText(lang.t("Route", "Rota"))
                LabelText(lang.t("Fixed octets", "Octetos fixos"))
                LabelText(lang.t("Out", "Saída"))
                LabelText(lang.t("Next hop", "Próximo salto"))
                Color.clear.frame(width: 1, height: 1)
            }
            GridRow {
                FigureTitle(lang.t("destination", "destino"), color: Theme.secondary)
                destinationCells
            }
            ForEach(AddressesFigures.routingTable, id: \.self) { route in
                GridRow {
                    FigureTitle(route.name, mono: true).fixedSize()
                    cells(route)
                    FigureTitle(route.interface, mono: true).fixedSize()
                    hop(route)
                    pill(route)
                }
            }
        }
    }

    private var narrow: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                FigureTitle(lang.t("destination", "destino"), color: Theme.secondary)
                destinationCells
            }
            ForEach(AddressesFigures.routingTable, id: \.self) { route in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 10) {
                        FigureTitle(route.name, mono: true)
                        pill(route)
                    }
                    cells(route)
                    FigureNote(route.nextHop.map { lang.t("out \(route.interface), next hop `\($0)`", "sai pela \(route.interface), próximo salto `\($0)`") }
                        ?? lang.t("out \(route.interface), direct", "sai pela \(route.interface), direto"))
                }
            }
        }
    }

    private var destinationCells: some View {
        HStack(spacing: 3) {
            ForEach(Array(AddressesFigures.octets(destination).enumerated()), id: \.offset) { cell($1, tint: TokenPalette.identifier) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(destination)
    }

    private func cells(_ route: Route) -> some View {
        let wanted = AddressesFigures.octets(destination)
        return HStack(spacing: 3) {
            ForEach(Array(AddressesFigures.octets(route.prefix).enumerated()), id: \.offset) { index, octet in
                if index < route.fixedOctets {
                    cell(octet, tint: octet == wanted[index] ? Theme.pass : Theme.fail)
                } else {
                    cell("∗", tint: nil)
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// Um octeto; sem cor, vale qualquer número.
    private func cell(_ text: String, tint: Color?) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Text(text)
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
            .foregroundStyle(tint == nil ? Theme.secondary : Theme.text)
            // O asterisco assenta abaixo do meio da linha.
            .offset(y: tint == nil ? -2.5 * scale.figureScale : 0)
            .frame(width: 38 * scale.figureScale, height: 27 * scale.figureScale)
            .background((tint ?? .clear).opacity(0.2), in: shape)
            .overlay(shape.strokeBorder((tint ?? Theme.tertiary).opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: tint == nil ? [3, 3] : [])))
    }

    private func hop(_ route: Route) -> some View {
        FigureNote(route.nextHop.map { "`\($0)`" } ?? lang.t("direct", "direto"), color: Theme.text).fixedSize()
    }

    /// Os três textos ocupam o mesmo lugar, para o desenho não mudar de largura com o destino.
    private func pill(_ route: Route) -> some View {
        ZStack(alignment: .leading) {
            ForEach(Verdict.allCases, id: \.self) { label($0).hidden() }
            label(verdict(route))
        }
    }

    private func label(_ verdict: Verdict) -> some View {
        switch verdict {
        case .wins: Pill(text: lang.t("wins", "vence"), color: Theme.pass, symbol: "checkmark")
        case .matches: Pill(text: lang.t("matches", "casa"), color: Theme.secondary, symbol: "equal")
        case .fails: Pill(text: lang.t("no match", "não casa"), color: Theme.fail, symbol: "xmark")
        }
    }

    private func verdict(_ route: Route) -> Verdict {
        if route == AddressesFigures.winner(for: destination) { return .wins }
        return route.matches(destination) ? .matches : .fails
    }

    private func note(_ destination: String) -> String {
        guard let winner = AddressesFigures.winner(for: destination) else { return "" }
        let lengths = AddressesFigures.routingTable.filter { $0.matches(destination) }.map(\.length).sorted().map { "/\($0)" }
        let hop = winner.nextHop ?? destination
        let choice = lengths.count == 1
            ? lang.t("Only \(lengths[0]) matches.", "Só a \(lengths[0]) casa.")
            : lang.t("\(lengths.formatted(.list(type: .and).locale(lang.locale))) match, and **/\(winner.length)** is the longest.",
                     "Casam \(lengths.formatted(.list(type: .and).locale(lang.locale))), e a **/\(winner.length)** é a mais longa.")
        return choice + " " + lang.t("It leaves via \(winner.interface), and the next hop is `\(hop)`.",
                                     "Sai pela \(winner.interface), e o próximo salto é `\(hop)`.")
    }
}
