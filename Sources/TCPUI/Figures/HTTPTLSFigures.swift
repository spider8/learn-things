import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

/// The figures of "HTTPS: TLS under HTTP".
enum HTTPTLSFigures: String, FigureGroup {
    case exchange = "dh-exchange"
    case handshake = "tls-handshake"

    var body: some View {
        switch self {
        case .exchange: ExchangeFigure()
        case .handshake: HandshakeFigure()
        }
    }
}

// MARK: Agreeing on a key in public

/// The learner picks the secrets; what goes through the middle is all r1 has.
private struct ExchangeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var pair = KeyAgreement()

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                HTTPSlider(label: lang.t("ana's secret", "segredo de ana"), value: $pair.ana, range: 1...22, text: "\(pair.ana)", widest: "22")
                HTTPSlider(label: lang.t("web's secret", "segredo de web"), value: $pair.web, range: 1...22, text: "\(pair.web)", widest: "22")
            }
            TileGrid(minimum: 190) {
                side("ana", secret: pair.ana, sends: pair.anaPublic, gets: pair.webPublic, key: pair.anaKey)
                listener
                side("web", secret: pair.web, sends: pair.webPublic, gets: pair.anaPublic, key: pair.webKey)
            }
            FigureNote(lang.t("ana and web get the same key without ever sending it. r1 has to try the exponents one by one: here it took \(pair.guesses). With 256-bit numbers, there is no time for that.",
                              "ana e web chegam à mesma chave sem nunca mandá-la. r1 tem de testar os expoentes um a um: aqui \(pair.guesses == 1 ? "bastou" : "bastaram") \(pair.guesses). Com números de 256 bits, não há tempo para isso."),
                       lines: .center)
                .frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.25), value: pair)
    }

    private func side(_ name: String, secret: Int, sends: Int, gets: Int, key: Int) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 8) {
                FigureTitle(name, mono: true)
                sum(lang.t("sends", "manda"), "5", secret, sends, tint: Theme.warn)
                sum(lang.t("computes", "calcula"), "\(gets)", secret, key, tint: Theme.pass)
                HStack(spacing: 6) {
                    Image(systemName: "key.fill").foregroundStyle(Theme.pass).font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    FigureNote(lang.t("key: **\(key)**", "chave: **\(key)**"), color: Theme.text)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func sum(_ name: String, _ base: String, _ exponent: Int, _ result: Int, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            FigureNote(name)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(verbatim: base)
                Text(verbatim: "\(exponent)")
                    .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                    .baselineOffset(6)
                    .foregroundStyle(TokenPalette.keyword)
                Text(verbatim: " mod 23 = ")
                Text(verbatim: "\(result)").fontWeight(.bold).foregroundStyle(tint)
            }
            .font(Theme.scaled(13.5, scale: scale, maxFactor: 1.4, design: .monospaced))
            .foregroundStyle(Theme.text)
            .fixedSize()
        }
    }

    private var listener: some View {
        FigureTile(tint: Theme.warn) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    FigureTitle("r1", mono: true)
                    Image(systemName: "eye.fill").foregroundStyle(Theme.warn).font(Theme.scaled(12, scale: scale, maxFactor: 1.4)).accessibilityHidden(true)
                }
                FigureNote(lang.t("saw go by:", "viu passar:"))
                FlowLayout(spacing: 5) {
                    ValueChip(name: "g", value: "5", tint: Theme.warn)
                    ValueChip(name: "p", value: "23", tint: Theme.warn)
                    ValueChip(name: "ana", value: "\(pair.anaPublic)", tint: Theme.warn)
                    ValueChip(name: "web", value: "\(pair.webPublic)", tint: Theme.warn)
                }
                FigureNote(lang.t("key: **?**", "chave: **?**"), color: Theme.text)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: The handshake

/// The messages up to the first byte of the response, also seen by whoever is in the middle.
private struct HandshakeFigure: View {
    private struct Setup: Hashable { let start: SecureStart, impostor: Bool }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var start = SecureStart.tls13
    @State private var impostor = false

    var body: some View {
        let flights = impostor ? start.impostor : start.flights
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Protocol", "Protocolo"), selection: $start, options: [
                (.plain, "HTTP"), (.tls12, "TLS 1.2"), (.tls13, "TLS 1.3"), (.quic, "QUIC"), (.quicZeroRTT, "QUIC 0-RTT"),
            ])
            Toggle(lang.t("r1 answers in web's place", "r1 responde no lugar de web"), isOn: $impostor)
                .toggleStyle(.namedSwitch)
                .figureControls()
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
            FigureSteps(notes: flights.indices.map { note(flights, $0) }, start: flights.count - 1, pace: .milliseconds(2000)) { step in
                VStack(spacing: 12) {
                    SlantedLanes(flights: flights, reached: step, impostor: impostor)
                    result(flights, step)
                }
            }
            .id(Setup(start: start, impostor: impostor))
        }
    }

    private func result(_ flights: [SecureStart.Flight], _ step: Int) -> some View {
        let done = step == flights.count - 1
        return FlowLayout(spacing: 6) {
            if impostor {
                let fooled = start == .plain
                ValueChip(name: "ana", value: !done ? "…" : fooled ? lang.t("believes r1", "acredita em r1") : lang.t("refuses and hangs up", "recusa e desliga"),
                          tint: !done ? Theme.secondary : fooled ? Theme.fail : Theme.pass)
            } else {
                ValueChip(name: lang.t("round trips", "idas e voltas"), value: done ? "\(start.roundTrips)" : "…", tint: TokenPalette.identifier)
                ValueChip(name: lang.t("first byte", "primeiro byte"), value: done ? "\(start.firstByte(rtt: 42)) ms" : "…", tint: TokenPalette.identifier)
            }
        }
    }

    private func note(_ flights: [SecureStart.Flight], _ index: Int) -> String {
        let names = Set(flights[index].messages.map(\.name))
        if names == ["SYN"] || names == ["SYN, ACK"] {
            return names == ["SYN"]
                ? lang.t("TCP first: ana asks for a connection.", "Primeiro o TCP: ana pede uma conexão.")
                : impostor ? lang.t("r1 answers, saying it is web. TCP has no way of checking. In this drawing r1 sits halfway, 10.5 ms from ana.", "r1 responde dizendo que é web. O TCP não tem como conferir. Neste desenho r1 fica no meio do caminho, a 10,5 ms de ana.")
                : lang.t("The connection is open: one round trip, and nothing about HTTP yet.", "A conexão está aberta: uma ida e volta, e nada de HTTP ainda.")
        }
        if impostor { return impostorNote(flights, index) }
        if names.contains("200 OK") {
            if start == .plain { return lang.t("The page goes by in the clear. r1 read it all, and could have changed any byte.", "A página passa às claras. r1 leu tudo, e podia ter trocado qualquer byte.") }
            if start == .quicZeroRTT { return lang.t("The answer comes in the first flight back: one round trip in all.", "A resposta vem já no primeiro voo de volta: uma ida e volta ao todo.") }
            return lang.t("The page, encrypted. r1 knows that web sent something, and how big it was.", "A página, cifrada. r1 sabe que web mandou algo, e de que tamanho.")
        }
        if names.contains("ClientHello") {
            return start == .quicZeroRTT
                ? lang.t("ana has been here before and kept a key: the request goes in the first packet. Whoever copies this packet can send it again, so it must be a request that is safe to repeat.",
                         "ana já esteve aqui e guardou uma chave: o pedido vai no primeiro pacote. Quem copiar esse pacote pode mandá-lo de novo, então só serve um pedido que se possa repetir.")
                : start == .tls12
                ? lang.t("ana says which versions and ciphers she speaks, and the name of the site. r1 reads all of it.", "ana diz que versões e cifras conhece, e o nome do site. r1 lê tudo.")
                : lang.t("ana says which ciphers she speaks and the name of the site, and already sends her half of the key. r1 reads all of it.",
                         "ana diz que cifras conhece e o nome do site, e já manda a metade dela da chave. r1 lê tudo.")
        }
        if names.contains("ServerHello") {
            return start == .tls12
                ? lang.t("web picks the cipher and sends its certificate and its half of the key. In TLS 1.2 all this goes in the clear.",
                         "web escolhe a cifra e manda o certificado e a metade dela da chave. No TLS 1.2, tudo isso vai às claras.")
                : lang.t("web sends its half in `ServerHello`. From there on both have the key: the certificate is already encrypted, and r1 sees only sizes.",
                         "web manda a metade dela no `ServerHello`. Daí em diante as duas têm a chave: o certificado já vai cifrado, e r1 só vê tamanhos.")
        }
        if names.contains("GET /") {
            return start == .plain
                ? lang.t("The request goes with the last ACK. r1 reads the path, the cookies, everything.", "O pedido vai com o último ACK. r1 lê o caminho, os cookies, tudo.")
                : start == .tls12
                ? lang.t("ana's `Finished` left with her half of the key. Now only the request goes, encrypted.", "O `Finished` de ana já foi com a metade dela da chave. Agora vai só o pedido, cifrado.")
                : lang.t("ana checked the certificate, says `Finished`, and the request goes along, encrypted.", "ana conferiu o certificado, diz `Finished`, e o pedido vai junto, cifrado.")
        }
        return flights[index].from == .ana
            ? lang.t("Now ana sends her half of the key. In TLS 1.2, this costs one more round trip.", "Agora ana manda a metade dela da chave. No TLS 1.2, isso custa mais uma ida e volta.")
            : lang.t("web confirms. Only now can ana send the request.", "web confirma. Só agora ana pode mandar o pedido.")
    }

    private func impostorNote(_ flights: [SecureStart.Flight], _ index: Int) -> String {
        let names = Set(flights[index].messages.map(\.name))
        if names.contains("200 OK") {
            return lang.t("ana gets a page and shows it. Nothing in HTTP says who wrote it.", "ana recebe uma página e a mostra. Nada no HTTP diz quem a escreveu.")
        }
        if names.contains("ClientHello"), names.contains("GET /") {
            return lang.t("The early request goes along, under the key from the last visit. r1 does not have it: it only sees the size.",
                          "O pedido adiantado vai junto, com a chave da última visita. r1 não a tem: só vê o tamanho.")
        }
        if names.contains("GET /") { return lang.t("ana sends the request, cookies and all, to r1.", "ana manda o pedido, com os cookies, para r1.") }
        if names.contains("ClientHello") { return lang.t("ana starts TLS with whoever answered.", "ana começa o TLS com quem respondeu.") }
        if names.contains("ServerHello") {
            return lang.t("r1 can agree on a key with ana, and then it reads everything: encryption does not help here. What it lacks is a certificate for web signed by someone ana trusts.",
                          "r1 consegue combinar uma chave com ana, e aí lê tudo: a cifra não ajuda aqui. O que falta a ele é um certificado de web assinado por alguém em quem ana confie.")
        }
        if start == .quicZeroRTT {
            return lang.t("ana refuses the certificate and closes. r1 is left with a request it cannot open.", "ana recusa o certificado e fecha. r1 fica com um pedido que não consegue abrir.")
        }
        return lang.t("ana refuses the certificate and closes. The request, with the cookies, was never sent.",
                      "ana recusa o certificado e fecha. O pedido, com os cookies, nunca saiu.")
    }
}

/// Three lanes with time going down. Each flight has its messages on top and the arrow below, which
/// moves down while it crosses.
private struct SlantedLanes: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let flights: [SecureStart.Flight]
    let reached: Int
    let impostor: Bool

    var body: some View {
        let s = scale.figureScale, times = 52 * s
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                lane("ana", dim: false)
                lane("r1", dim: false, symbol: impostor ? "theatermasks.fill" : "eye.fill")
                lane("web", dim: impostor)
            }
            .padding(.leading, times)
            VStack(spacing: 0) {
                ForEach(Array(flights.enumerated()), id: \.offset) { i, flight in
                    let happened = i <= reached
                    HStack(alignment: .bottom, spacing: 0) {
                        Text(verbatim: "\(Self.milliseconds(flight.arrives)) ms")
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                            .foregroundStyle(Theme.secondary)
                            .frame(width: times, alignment: .leading)
                            .opacity(happened ? 1 : 0)
                            .offset(y: 5 * s)
                        VStack(spacing: 3) {
                            messages(flight).opacity(happened ? 1 : 0)
                            SlantedArrow(from: flight.from.rawValue, to: flight.to.rawValue)
                                .trim(from: 0, to: happened ? 1 : 0)
                                .stroke(flight.messages.allSatisfy(\.sealed) ? Theme.pass : Theme.warn, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                                .frame(height: 20 * s)
                        }
                        .padding(.top, 8 * s)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spoken(flight))
                    .accessibilityHidden(!happened)
                }
            }
            .padding(.bottom, 8 * s)
            .background { LaneLines().padding(.leading, times) }
            FlowLayout(spacing: 14) {
                HStack(spacing: 5) { mark("eye.fill", Theme.warn); FigureNote(lang.t("r1 can read it", "r1 consegue ler")) }.fixedSize()
                if flights.contains(where: { $0.messages.contains(where: \.sealed) }) {
                    HStack(spacing: 5) { mark("lock.fill", Theme.pass); FigureNote(lang.t("encrypted: only the size shows", "cifrada: só se vê o tamanho")) }.fixedSize()
                }
            }
            .padding(.top, 10 * s)
        }
        .frame(maxWidth: 600)
    }

    /// With a 42 ms RTT, a quarter of it is 10.5.
    static func milliseconds(_ quarters: Int) -> String {
        let halves = quarters * 21
        return halves.isMultiple(of: 2) ? "\(halves / 2)" : "\(halves / 2 + 1)"
    }

    private func lane(_ name: String, dim: Bool, symbol: String? = nil) -> some View {
        HStack(spacing: 5) {
            FigureTitle(name, mono: true)
            if let symbol { mark(symbol, impostor ? Theme.fail : Theme.warn) }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline))
        .opacity(dim ? 0.4 : 1)
        .frame(maxWidth: .infinity)
    }

    private func mark(_ symbol: String, _ tint: Color) -> some View {
        Image(systemName: symbol)
            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .semibold))
            .foregroundStyle(tint)
            .accessibilityHidden(true)
    }

    private func messages(_ flight: SecureStart.Flight) -> some View {
        CenteredFlow(spacing: 5) {
            ForEach(flight.messages, id: \.self) { message in
                let tint = message.sealed ? Theme.pass : Theme.warn
                HStack(spacing: 4) {
                    mark(message.sealed ? "lock.fill" : "eye.fill", tint)
                    Text(verbatim: message.name)
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
                        .foregroundStyle(Theme.text)
                }
                .fixedSize()
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .inkBox(tint)
                .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func spoken(_ flight: SecureStart.Flight) -> String {
        let names = ["ana", "r1", "web"]
        let list = flight.messages.map { $0.sealed ? lang.t("\($0.name), encrypted", "\($0.name), cifrada") : $0.name }
        return "\(names[flight.from.rawValue]) → \(names[flight.to.rawValue]): \(list.joined(separator: ", "))"
    }
}

/// The three lanes, in the middle of each third.
private struct LaneLines: View {
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { _ in Rectangle().fill(Theme.hairline).frame(width: 1.5).frame(maxWidth: .infinity) }
        }
        .accessibilityHidden(true)
    }
}

private struct SlantedArrow: Shape {
    let from: Int
    let to: Int

    func path(in rect: CGRect) -> Path {
        let lane = rect.width / 3
        let way: CGFloat = to > from ? 1 : -1
        let start = CGPoint(x: lane * (CGFloat(from) + 0.5) + 3 * way, y: rect.minY + 2)
        let end = CGPoint(x: lane * (CGFloat(to) + 0.5) - 3 * way, y: rect.maxY - 3)
        let angle = atan2(end.y - start.y, end.x - start.x)
        return Path { path in
            path.move(to: start)
            path.addLine(to: end)
            for turn in [CGFloat.pi * 0.85, -CGFloat.pi * 0.85] {
                path.move(to: end)
                path.addLine(to: CGPoint(x: end.x + 8 * cos(angle + turn), y: end.y + 8 * sin(angle + turn)))
            }
        }
    }
}

/// Like `FlowLayout`, with each row centered.
struct CenteredFlow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: rows.map(\.width).max() ?? 0, height: rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, width: bounds.width) {
            var x = bounds.midX - row.width / 2
            for index in row.items {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: .init(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private func rows(_ subviews: Subviews, width: CGFloat) -> [(items: Range<Int>, width: CGFloat, height: CGFloat)] {
        var rows: [(Range<Int>, CGFloat, CGFloat)] = [], start = 0, used: CGFloat = 0, height: CGFloat = 0
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            if index > start, used + spacing + size.width > width + 0.5 {
                rows.append((start..<index, used, height))
                (start, used, height) = (index, 0, 0)
            }
            used += (index > start ? spacing : 0) + size.width
            height = max(height, size.height)
        }
        if start < subviews.count { rows.append((start..<subviews.count, used, height)) }
        return rows
    }
}
