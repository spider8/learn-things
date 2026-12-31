import LearnCore
import LearnUI
import SwiftUI
import TCPCore

/// What lies between the home network and the server: NAT and the routers on the path.
enum InternetFigures: String, FigureGroup {
    case nat = "nat-table"
    case trace = "traceroute-ttl"

    var body: some View {
        switch self {
        case .nat: NATFigure()
        case .trace: TraceFigure()
        }
    }
}

// MARK: nat-table

private typealias Endpoint = AddressTranslator.Endpoint

/// A datagram going through r1, as it was and as it came out.
private struct Crossing {
    let outward: Bool
    let from: Endpoint
    let to: Endpoint
    /// `nil` if r1 dropped it.
    let after: (from: Endpoint, to: Endpoint)?
    var row: Int?
    var fresh = false
}

private struct NATFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.figureStep) private var photographed
    @State private var router = AddressTranslator(address: "203.0.113.5", firstPort: 61001)
    @State private var last: Crossing?
    /// How many datagrams have gone through. `trips` reaches the same number slowly, and the
    /// difference is the way still to go.
    @State private var count = 0
    @State private var trips = 0.0

    private static let server = Endpoint("198.51.100.10", 80), stranger = Endpoint("192.0.2.77", 4444)
    private static let hosts = [("ana", Endpoint("10.0.0.2", 50000)), ("bia", Endpoint("10.0.0.3", 50000))]

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 14) {
            FlowLayout(spacing: 8) {
                ForEach(Self.hosts, id: \.0) { name, inside in Button(lang.t("\(name) sends", "\(name) manda")) { leave(inside) } }
                Button(lang.t("Server answers", "Servidor responde")) { answer() }.disabled(router.rows.isEmpty)
                Button(lang.t("A stranger tries", "Um estranho tenta")) { knock() }
            }
            .figureControls()
            crossing(s).frame(maxWidth: 520 * s)
            table.frame(maxWidth: 520 * s)
            FigureNote(note(last), reserving: [note(Crossing(outward: false, from: Self.stranger, to: Self.server, after: nil))], lines: .center).frame(maxWidth: 520 * s)
        }
        .onAppear { (0..<(photographed ?? 0)).forEach(rehearse) }
    }

    private func crossing(_ s: CGFloat) -> some View {
        let gate = 40 * s, height = 74 * s
        return VStack(spacing: 4) {
            HStack(spacing: gate) {
                FigureNote(lang.t("inside", "do lado de dentro")).frame(maxWidth: .infinity)
                FigureNote(lang.t("on the internet", "na internet")).frame(maxWidth: .infinity)
            }
            GeometryReader { proxy in
                let width = (proxy.size.width - gate) / 2
                ZStack(alignment: .leading) {
                    ForEach([0, width + gate], id: \.self) { x in
                        RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
                            .strokeBorder(Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                            .frame(width: width)
                            .offset(x: x)
                    }
                    if let last {
                        DatagramCard(from: last.from, to: last.to).frame(width: width).opacity(0.4).offset(x: last.outward ? 0 : width + gate)
                        Traveller(crossing: last, serial: count, trips: trips, width: width, gate: gate)
                    }
                    FigureTitle("r1", mono: true)
                        .frame(width: 30 * s, height: 30 * s)
                        .background(Theme.fill, in: .circle)
                        .background(Theme.panel, in: .circle)
                        .overlay(Circle().strokeBorder(last != nil && last?.after == nil ? Theme.fail : Theme.hairline))
                        .offset(x: width + (gate - 30 * s) / 2)
                }
            }
            .frame(height: height)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private var spoken: String {
        guard let last else { return lang.t("No datagram yet", "Nenhum datagrama ainda") }
        let before = lang.t("Datagram from \(last.from.text) to \(last.to.text)", "Datagrama de \(last.from.text) para \(last.to.text)")
        guard let after = last.after else { return before + lang.t(", dropped by r1", ", descartado por r1") }
        return before + lang.t("; after r1, from \(after.from.text) to \(after.to.text)", "; depois de r1, de \(after.from.text) para \(after.to.text)")
    }

    /// Two rows of reserved room: the table fills without pushing the rest.
    private var table: some View {
        FigureTable(
            header: [lang.t("Inside", "Dentro"), lang.t("Port on r1", "Porta em r1"), lang.t("Talking to", "Falando com")],
            rows: router.rows.map { [$0.inside.text, "\($0.outside.port)", $0.remote.text] } + Array(repeating: ["…", "…", "…"], count: max(2 - router.rows.count, 0)),
            mono: [0, 1, 2], tints: [1: TokenPalette.number], selected: last?.row)
    }

    private func launch(_ crossing: Crossing) {
        last = crossing
        count += 1
        withAnimation(still || photographed != nil ? nil : .smooth(duration: 1.1)) { trips = Double(count) }
    }

    private func leave(_ inside: Endpoint) {
        let known = router.rows.count, outside = router.leave(from: inside, to: Self.server)
        launch(Crossing(outward: true, from: inside, to: Self.server, after: (outside, Self.server), row: router.rows.firstIndex { $0.inside == inside }, fresh: router.rows.count > known))
    }

    /// The server replies to whoever has just spoken; clicking again, to the other conversation.
    private func answer() {
        let index = last?.outward == true ? last?.row ?? 0 : ((last?.row ?? -1) + 1) % router.rows.count, outside = router.rows[index].outside
        guard let inside = router.enter(from: Self.server, to: outside) else { return }
        launch(Crossing(outward: false, from: Self.server, to: outside, after: (Self.server, inside), row: index))
    }

    private func knock() {
        let target = Endpoint(router.address, 61001)
        launch(Crossing(outward: false, from: Self.stranger, to: target, after: router.enter(from: Self.stranger, to: target).map { (Self.stranger, $0) }))
    }

    /// For the screenshot: ana sends, bia sends, the server replies, the stranger tries.
    private func rehearse(_ step: Int) {
        switch step {
        case 0: leave(Self.hosts[0].1)
        case 1: leave(Self.hosts[1].1)
        case 2: answer()
        default: knock()
        }
    }

    private func note(_ crossing: Crossing?) -> String {
        guard let crossing else {
            return lang.t("ana and bia both use port 50000. Send one datagram from each and see what the server sees.", "ana e bia usam as duas a porta 50000. Mande um datagrama de cada uma e veja o que o servidor enxerga.")
        }
        guard crossing.after != nil else {
            return lang.t("The stranger has the right address, and may even guess the port, but no row pairs that port with **it**. r1 has nobody to deliver to, and drops the datagram.",
                          "O estranho acertou o endereço, e pode até acertar a porta, mas nenhuma linha liga essa porta a **ele**. r1 não tem a quem entregar, e descarta o datagrama.")
        }
        if !crossing.outward {
            return lang.t("The answer comes to r1's address. The row says who is behind that port, and r1 puts the inside address back.", "A resposta vem para o endereço de r1. A linha diz quem está atrás daquela porta, e r1 repõe o endereço de dentro.")
        }
        return crossing.fresh
            ? lang.t("First datagram of this conversation. r1 writes a row down and swaps the source, **address and port**, for its own.", "Primeiro datagrama desta conversa. r1 anota uma linha e troca a origem, **endereço e porta**, pela dele.")
            : lang.t("The row is already there, and the conversation keeps the same outside port.", "A linha já existe, e a conversa continua com a mesma porta de fora.")
    }
}

private struct DatagramCard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let from: Endpoint
    let to: Endpoint
    /// The address r1 swapped.
    var swapped: Endpoint?
    var dropped = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 3) {
            line(lang.t("from", "de"), from)
            line(lang.t("to", "para"), to)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(SegmentPalette.color(.data).opacity(0.14), in: shape)
        .background(Theme.panel, in: shape)
        .overlay(shape.strokeBorder(dropped ? Theme.fail : SegmentPalette.color(.data).opacity(0.7), lineWidth: 1.2))
    }

    private func line(_ name: String, _ endpoint: Endpoint) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(Theme.scaled(10, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
            Text(verbatim: endpoint.text)
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(endpoint == swapped ? TokenPalette.number : Theme.text)
                .lineLimit(1)
                .fixedSize()
        }
    }
}

/// The chip on its way. r1 is at the halfway point: from there on it carries the swapped address.
/// The dropped one only touches it.
private struct Traveller: View, @preconcurrency Animatable {
    let crossing: Crossing
    let serial: Int
    var trips: Double
    let width: CGFloat
    let gate: CGFloat

    var animatableData: Double {
        get { trips }
        set { trips = newValue }
    }

    var body: some View {
        let done = min(max(trips - Double(serial - 1), 0), 1), start = crossing.outward ? 0 : width + gate, way: CGFloat = crossing.outward ? 1 : -1
        let packet = done < 0.5 ? nil : crossing.after
        DatagramCard(from: packet?.from ?? crossing.from, to: packet?.to ?? crossing.to, swapped: packet.map { crossing.outward ? $0.from : $0.to }, dropped: crossing.after == nil && done == 1)
            .frame(width: width)
            .offset(x: start + way * (crossing.after == nil ? gate * 0.3 : width + gate) * done)
    }
}

// MARK: traceroute-ttl

private struct TraceFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var ttl = 1

    var body: some View {
        let story = TraceStory(ttl: ttl, lang: lang), end = story.notes.count - 1
        VStack(spacing: 16) {
            FigurePicker(label: "TTL", selection: $ttl, options: RouteProbe.path.indices.dropFirst().map { ($0, "TTL \($0)") })
            FigureSteps(notes: story.notes, pace: .milliseconds(1900)) { step in
                VStack(spacing: 14) {
                    WireDrawing(script: story.script, reached: story.stops[step], unit: 1.4, patience: 90, viewport: 240)
                    found(through: step == end ? ttl : ttl - 1).frame(maxWidth: 380 * scale.figureScale)
                }
            }
            .id(ttl)
        }
    }

    /// What traceroute has printed so far; the missing lines have room reserved.
    private func found(through last: Int) -> some View {
        FigureTable(
            header: ["TTL", lang.t("Who answered", "Quem respondeu"), lang.t("Time", "Tempo")],
            rows: RouteProbe.path.indices.dropFirst().map { row in
                let probe = RouteProbe(ttl: row)
                return ["\(row)"] + (row <= last ? [RouteProbe.path[probe.answerer].ip, Numbers.ms(probe.roundTrip, language: lang)] : ["…", "…"])
            },
            mono: [1], trailing: [2], selected: last == ttl ? ttl - 1 : nil)
    }
}

/// One step per hop on the way there, one for who replies and one for the whole way back.
struct TraceStory {
    let script: WireScript
    private(set) var notes: [String] = []
    private(set) var stops: [Int] = []

    init(ttl: Int, lang: AppLanguage) {
        let probe = RouteProbe(ttl: ttl), path = RouteProbe.path, who = path[probe.answerer]
        let answer = probe.expired ? lang.t("expired", "expirou") : lang.t("arrived", "chegou")
        var script = WireScript(lanes: path.map(\.name))
        for hop in probe.hops {
            let tint = SegmentPalette.color(hop.ttl != nil ? .data : probe.expired ? .rst : .ack)
            script.send(.init(from: hop.from, to: hop.to, label: hop.ttl.map { "TTL \($0)" } ?? answer, tint: tint), sent: hop.sent, arrival: hop.arrival)
        }
        self.script = script

        for hop in probe.hops {
            guard let left = hop.ttl else { break }
            notes.append(hop.from == 0
                ? lang.t("ana sends a datagram to \(path.last!.ip) with TTL **\(ttl)**.", "ana manda um datagrama para \(path.last!.ip) com TTL **\(ttl)**.")
                : lang.t("\(path[hop.from].name) takes 1 off the TTL, \(left) is left, and the datagram goes on.", "\(path[hop.from].name) tira 1 do TTL, sobra \(left), e o datagrama segue."))
            stops.append(script.entries.lastIndex { $0.time <= hop.sent } ?? 0)
        }
        notes.append(probe.expired
            ? lang.t("It reaches \(who.name) with TTL 1. Taking 1 off leaves zero, so \(who.name) drops the datagram and warns ana with an ICMP *Time Exceeded*.",
                     "Ele chega a \(who.name) com TTL 1. Tirando 1 sobra zero, então \(who.name) descarta o datagrama e avisa ana com um ICMP *Time Exceeded*.")
            : lang.t("It reached the destination, which forwards nothing and has no reason to touch the TTL. The answer is another one, and the trace ends here.",
                     "Chegou ao destino, que não encaminha nada nem tem por que mexer no TTL. A resposta é outra, e o rastreio acaba aqui."))
        stops.append(script.entries.lastIndex { $0.time <= probe.hops.first { $0.ttl == nil }!.sent } ?? 0)
        notes.append(lang.t("The answer carries the address of whoever sent it: **\(who.ip)**. ana writes one more line down, with \(probe.roundTrip) ms there and back.",
                            "A resposta traz o endereço de quem a mandou: **\(who.ip)**. ana anota mais uma linha, com \(probe.roundTrip) ms de ida e volta."))
        stops.append(script.entries.count - 1)
    }
}
