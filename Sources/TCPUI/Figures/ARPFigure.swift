import LearnCore
import LearnUI
import SwiftUI
import TCPCore

/// O caminho de um datagrama entre ana e a outra ponta, com o que cada interface sabe e guarda.
nonisolated struct Delivery {
    enum Case: CaseIterable, Hashable {
        case first, second, nobody

        func name(_ lang: AppLanguage) -> String {
            switch self {
            case .first: lang.t("First SYN", "Primeiro SYN")
            case .second: lang.t("Next segment", "Segmento seguinte")
            case .nobody: lang.t("Nobody answers", "Ninguém responde")
            }
        }
    }

    enum Content: Hashable {
        case request(ip: String)
        case reply(ip: String, mac: String)
        case datagram(String)
    }

    /// Um quadro num enlace. As máquinas são 0 (ana), 1 (r1) e 2 (web, ou ninguém).
    struct Frame: Hashable {
        let sent: Int
        /// `nil` se não há ninguém para receber.
        let arrival: Int?
        let from: Int
        let to: Int
        let content: Content
    }

    /// O que as interfaces de cada máquina têm depois deste instante.
    struct Moment: Hashable {
        let time: Int
        /// Os IPs de quem já se sabe o MAC.
        let known: [[String]]
        /// Quantos datagramas esperam na fila.
        let waiting: [Int]
    }

    static let macs = ["10.0.0.1": "02:00:00:00:00:01", "10.0.0.2": "02:00:00:00:00:02", "192.168.7.1": "02:00:00:00:00:11", "192.168.7.10": "02:00:00:00:00:10"]

    let frames: [Frame]
    let moments: [Moment]

    static func of(_ chosen: Case) -> Delivery {
        switch chosen {
        case .first: Delivery(
            frames: [
                Frame(sent: 0, arrival: 1, from: 0, to: 1, content: .request(ip: "10.0.0.1")),
                Frame(sent: 1, arrival: 2, from: 1, to: 0, content: .reply(ip: "10.0.0.1", mac: macs["10.0.0.1"]!)),
                Frame(sent: 2, arrival: 3, from: 0, to: 1, content: .datagram("SYN")),
                Frame(sent: 3, arrival: 23, from: 1, to: 2, content: .request(ip: "192.168.7.10")),
                Frame(sent: 23, arrival: 43, from: 2, to: 1, content: .reply(ip: "192.168.7.10", mac: macs["192.168.7.10"]!)),
                Frame(sent: 43, arrival: 63, from: 1, to: 2, content: .datagram("SYN")),
            ],
            moments: [
                Moment(time: 0, known: [[], [], []], waiting: [1, 0, 0]),
                Moment(time: 1, known: [[], ["10.0.0.2"], []], waiting: [1, 0, 0]),
                Moment(time: 2, known: [["10.0.0.1"], ["10.0.0.2"], []], waiting: [0, 0, 0]),
                Moment(time: 3, known: [["10.0.0.1"], ["10.0.0.2"], []], waiting: [0, 1, 0]),
                Moment(time: 23, known: [["10.0.0.1"], ["10.0.0.2"], ["192.168.7.1"]], waiting: [0, 1, 0]),
                Moment(time: 43, known: [["10.0.0.1"], ["10.0.0.2", "192.168.7.10"], ["192.168.7.1"]], waiting: [0, 0, 0]),
                Moment(time: 63, known: [["10.0.0.1"], ["10.0.0.2", "192.168.7.10"], ["192.168.7.1"]], waiting: [0, 0, 0]),
            ])
        case .second: Delivery(
            frames: [
                Frame(sent: 84, arrival: 85, from: 0, to: 1, content: .datagram("24 B + FIN")),
                Frame(sent: 85, arrival: 105, from: 1, to: 2, content: .datagram("24 B + FIN")),
            ],
            moments: [84, 85, 105].map { Moment(time: $0, known: [["10.0.0.1"], ["10.0.0.2", "192.168.7.10"], ["192.168.7.1"]], waiting: [0, 0, 0]) })
        case .nobody: Delivery(
            frames: [
                Frame(sent: 50, arrival: 51, from: 0, to: 1, content: .request(ip: "10.0.0.1")),
                Frame(sent: 51, arrival: 52, from: 1, to: 0, content: .reply(ip: "10.0.0.1", mac: macs["10.0.0.1"]!)),
                Frame(sent: 52, arrival: 53, from: 0, to: 1, content: .datagram("SYN")),
                Frame(sent: 53, arrival: nil, from: 1, to: 2, content: .request(ip: "172.16.0.2")),
                Frame(sent: 1050, arrival: 1051, from: 0, to: 1, content: .datagram("SYN")),
                Frame(sent: 3050, arrival: 3051, from: 0, to: 1, content: .datagram("SYN")),
            ],
            moments: [
                Moment(time: 50, known: [[], [], []], waiting: [1, 0, 0]),
                Moment(time: 51, known: [[], ["10.0.0.2"], []], waiting: [1, 0, 0]),
                Moment(time: 52, known: [["10.0.0.1"], ["10.0.0.2"], []], waiting: [0, 0, 0]),
                Moment(time: 53, known: [["10.0.0.1"], ["10.0.0.2"], []], waiting: [0, 1, 0]),
                Moment(time: 1051, known: [["10.0.0.1"], ["10.0.0.2"], []], waiting: [0, 2, 0]),
                Moment(time: 3051, known: [["10.0.0.1"], ["10.0.0.2"], []], waiting: [0, 3, 0]),
                Moment(time: gaveUp, known: [["10.0.0.1"], ["10.0.0.2"], []], waiting: [0, 0, 0]),
            ])
        }
    }

    /// 5 s depois da pergunta sem resposta.
    static let gaveUp = 5053

    static func notes(_ chosen: Case, _ lang: AppLanguage) -> [String] {
        switch chosen {
        case .first: [
            lang.t("**0 ms.** ana wants to send its SYN to r1 but has no MAC for it. The SYN waits in the queue, and a question goes to everyone on the lan.",
                   "**0 ms.** ana quer mandar o SYN a r1, mas não sabe o MAC dele. O SYN espera na fila, e uma pergunta vai para todos na lan."),
            lang.t("**1 ms.** r1 is the one asked. It learns ana's MAC from the question itself and answers only to ana.",
                   "**1 ms.** O alvo é r1. Ele aprende o MAC de ana na própria pergunta e responde só a ela."),
            lang.t("**2 ms.** Now ana knows. The SYN leaves the queue.", "**2 ms.** Agora ana sabe. O SYN sai da fila."),
            lang.t("**3 ms.** r1 has the same problem on the other link: the SYN waits again, and the question is for web.",
                   "**3 ms.** r1 tem o mesmo problema no outro enlace: o SYN espera de novo, e a pergunta é por web."),
            lang.t("**23 ms.** web answers. The wan is slow: 20 ms each way.", "**23 ms.** web responde. A wan é lenta: 20 ms em cada sentido."),
            lang.t("**43 ms.** r1 knows web's MAC. The SYN goes on, in a new frame.", "**43 ms.** r1 sabe o MAC de web. O SYN segue, num quadro novo."),
            lang.t("**63 ms.** The SYN arrives. Of those 63 ms, 42 went to two questions.", "**63 ms.** O SYN chega. Desses 63 ms, 42 foram de duas perguntas."),
        ]
        case .second: [
            lang.t("**84 ms.** ana sends the data. The table already has r1's MAC, so nothing waits.", "**84 ms.** ana manda os dados. A tabela já tem o MAC de r1, e nada espera."),
            lang.t("**85 ms.** r1 has web's too.", "**85 ms.** r1 também já tem o de web."),
            lang.t("**105 ms.** 21 ms from end to end, against 63 for the SYN. The question is paid once every 30 s.",
                   "**105 ms.** 21 ms de ponta a ponta, contra os 63 do SYN. A pergunta se paga uma vez a cada 30 s."),
        ]
        case .nobody: [
            lang.t("**50 ms.** In the Routing scenario, ana calls 8.8.8.8. The first hop is still r1, so the question is for r1.",
                   "**50 ms.** No cenário Roteamento, ana chama 8.8.8.8. O primeiro salto continua sendo r1, e a pergunta é por ele."),
            lang.t("**51 ms.** r1 answers.", "**51 ms.** r1 responde."),
            lang.t("**52 ms.** The SYN leaves ana.", "**52 ms.** O SYN sai de ana."),
            lang.t("**53 ms.** r1 asks for 172.16.0.2, its next hop, out eth2. There is nobody there to hear it.", "**53 ms.** r1 pergunta por 172.16.0.2, o próximo salto dele, pela eth2. Não há ninguém ali para ouvir."),
            lang.t("**1,051 ms.** ana's timer expired and it sent the SYN again. It joins the first in r1's queue, with no new question.", "**1.051 ms.** O temporizador de ana venceu e ela repetiu o SYN. Ele se junta ao primeiro na fila de r1, sem pergunta nova."),
            lang.t("**3,051 ms.** One more. ana has no idea what they are waiting for.", "**3.051 ms.** Mais um. ana não tem ideia do que eles esperam."),
            lang.t("**5,053 ms.** The question is 5 s old. r1 gives up and drops all three, without telling anyone.", "**5.053 ms.** A pergunta fez 5 s. r1 desiste e descarta os três, sem avisar ninguém."),
        ]
        }
    }
}

struct ARPFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var chosen = Delivery.Case.first

    var body: some View {
        let delivery = Delivery.of(chosen), drawn = script(delivery), lanes = drawn.script.lanes
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("Case", "Caso"), selection: $chosen, options: Delivery.Case.allCases.map { ($0, $0.name(lang)) })
            FigureSteps(notes: Delivery.notes(chosen, lang), pace: .milliseconds(2400)) { step in
                VStack(spacing: 14) {
                    WireDrawing(script: drawn.script, reached: drawn.stops[step], unit: 1.1, patience: 90, viewport: 250)
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(lanes.indices.prefix(chosen == .nobody ? 2 : 3), id: \.self) { lane in
                            Desk(name: lanes[lane], known: delivery.moments[step].known[lane], waiting: delivery.moments[step].waiting[lane])
                        }
                    }
                }
            }
            .id(chosen)
            FigureLegend(entries: [.init(lang.t("ARP question or answer", "pergunta ou resposta ARP"), SegmentPalette.color(.arp)),
                                   .init(lang.t("datagram", "datagrama"), SegmentPalette.color(chosen == .second ? .data : .syn))])
        }
    }

    private func script(_ delivery: Delivery) -> (script: WireScript, stops: [Int]) {
        var script = WireScript(lanes: ["ana", "r1", chosen == .nobody ? lang.t("nobody", "ninguém") : "web"])
        for frame in delivery.frames {
            let label: String, tint: Color
            switch frame.content {
            case .request(let ip): (label, tint) = ("\(ip)?", SegmentPalette.color(.arp))
            case .reply(_, let mac): (label, tint) = ("…\(mac.suffix(5))", SegmentPalette.color(.arp))
            case .datagram(let name): (label, tint) = (name, SegmentPalette.color(chosen == .second ? .data : .syn))
            }
            script.send(.init(from: frame.from, to: frame.to, label: label, tint: tint, lost: frame.arrival == nil), sent: frame.sent, arrival: frame.arrival ?? 0)
        }
        if chosen == .nobody { script.insert(.init(time: Delivery.gaveUp, item: .happens(lane: 1, lang.t("drops 3", "descarta 3")))) }
        return (script, delivery.moments.map { moment in script.entries.lastIndex { $0.time <= moment.time } ?? 0 })
    }
}

/// O que uma máquina tem nas interfaces: a tabela ARP e os datagramas à espera de um MAC.
private struct Desk: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let name: String
    let known: [String]
    let waiting: Int

    var body: some View {
        let s = scale.figureScale
        VStack(alignment: .leading, spacing: 5) {
            small(lang.t("\(name)'s table", "tabela de \(name)"))
            VStack(alignment: .leading, spacing: 4) {
                ForEach(known, id: \.self) { ip in
                    VStack(alignment: .leading, spacing: 0) {
                        mono(ip, Theme.text)
                        mono("…\(Delivery.macs[ip, default: ""].suffix(5))", SegmentPalette.color(.arp))
                    }
                    .transition(.opacity)
                }
                if known.isEmpty { small(lang.t("empty", "vazia")) }
            }
            .frame(height: 62 * s, alignment: .topLeading)
            small(lang.t("waiting for a MAC", "esperando um MAC"))
            HStack(spacing: 3) {
                ForEach(0..<waiting, id: \.self) { _ in
                    mono("SYN", SegmentPalette.color(.syn))
                        .padding(.horizontal, 3)
                        .background(SegmentPalette.color(.syn).opacity(0.18), in: .rect(cornerRadius: 3))
                        .transition(.scale.combined(with: .opacity))
                }
                if waiting == 0 { small(lang.t("nothing", "nada")) }
            }
            .frame(height: 18 * s)
        }
        .padding(8)
        .frame(maxWidth: 190 * s, alignment: .leading)
        .background(Theme.fill, in: .rect(cornerRadius: Theme.innerRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Theme.hairline))
        .accessibilityElement(children: .combine)
    }

    private func small(_ text: String) -> some View {
        Text(text).font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private func mono(_ text: String, _ tint: Color) -> some View {
        Text(verbatim: text).font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced)).foregroundStyle(tint).fixedSize()
    }
}
