import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

enum HeaderFigures: String, FigureGroup {
    case bytes = "tcp-header-bytes"
    case overhead = "mss-overhead"

    var body: some View {
        switch self {
        case .bytes: HeaderBytesFigure()
        case .overhead: OverheadFigure()
        }
    }
}

// MARK: tcp-header-bytes

extension SYNFrame.Layer {
    var tint: Color {
        switch self {
        case .ethernet: LayerInk.ethernet
        case .ip: LayerInk.ip
        case .tcp: LayerInk.tcp
        }
    }
}

/// What each field of the SYN is, its value and what it is for.
struct HeaderFieldStory {
    let short: String
    let name: String
    let value: String
    let meaning: String

    init(_ field: SYNFrame.Field, in frame: SYNFrame, lang: AppLanguage) {
        let raw = frame.value(field), number = Numbers.integer(Int(raw), language: lang)
        let mac = (0..<6).map { String(format: "%02x", UInt8(truncatingIfNeeded: raw >> (8 * (5 - $0)))) }.joined(separator: ":")
        func story(_ short: String, _ name: String, _ value: String, _ meaning: String) -> (String, String, String, String) { (short, name, value, meaning) }
        (short, name, value, meaning) = switch field.id {
        case "to": story(lang.t("to", "para"), lang.t("destination MAC", "MAC de destino"), mac, lang.t("the neighbor that picks up this frame.", "o vizinho que pega este quadro."))
        case "from": story(lang.t("from", "de"), lang.t("source MAC", "MAC de origem"), mac, lang.t("the card that put the frame on this link.", "a placa que pôs o quadro neste enlace."))
        case "type": story(lang.t("type", "tipo"), lang.t("type", "tipo"), "0x0800", lang.t("what is inside. 0x0800 is IPv4, and 0x0806 would be ARP.", "o que vai dentro. 0x0800 é IPv4, e 0x0806 seria ARP."))
        case "version": story(lang.t("ver.", "ver."), lang.t("version", "versão"), number, "IPv4.")
        case "ihl": story(lang.t("len.", "tam."), lang.t("header length", "tamanho do cabeçalho"), number, lang.t("counted in 4-byte words: 5 are 20 bytes.", "contado em palavras de 4 bytes: 5 são 20 bytes."))
        case "tos": story(lang.t("service", "serviço"), lang.t("class of service and ECN", "classe de serviço e ECN"), number, lang.t("priority, and the two bits a router uses to warn of congestion.", "a prioridade, e os dois bits com que um roteador avisa de congestionamento."))
        case "total": story(lang.t("total length", "tamanho total"), lang.t("total length", "tamanho total"), number, lang.t("20 of IP and 20 of TCP. A SYN carries no data.", "20 do IP e 20 do TCP. Um SYN não leva dados."))
        case "id": story(lang.t("identification", "identificação"), lang.t("identification", "identificação"), number, lang.t("ties together the fragments of one datagram. This one is not split.", "junta os fragmentos de um mesmo datagrama. Este não é partido."))
        case "frag": story(lang.t("fragmentation", "fragmentação"), lang.t("flags and fragment offset", "bandeiras e posição do fragmento"), "0x4000", lang.t("the DF bit is on: no router may split this datagram.", "o bit DF está ligado: nenhum roteador pode partir este datagrama."))
        case "ttl": story("TTL", lang.t("time to live", "tempo de vida"), number, lang.t("each router subtracts 1, and the one that brings it to 0 discards the datagram.", "cada roteador tira 1, e o que o faz chegar a 0 descarta o datagrama."))
        case "protocol": story(lang.t("protocol", "protocolo"), lang.t("protocol", "protocolo"), number, lang.t("whom to deliver to at the endpoint. 6 is TCP.", "a quem entregar na ponta. 6 é o TCP."))
        case "ipsum": story("checksum", lang.t("header checksum", "checksum do cabeçalho"), hex(raw), lang.t("covers only the IP header. The TTL changed, so the router redoes it.", "cobre só o cabeçalho IP. Como o TTL muda, o roteador refaz a conta."))
        case "src": story(lang.t("source", "origem"), lang.t("source IP", "IP de origem"), IPv4.text(UInt32(raw)), lang.t("ana, from end to end.", "ana, de ponta a ponta."))
        case "dst": story(lang.t("destination", "destino"), lang.t("destination IP", "IP de destino"), IPv4.text(UInt32(raw)), lang.t("web, from end to end. It is what r1 looks up in its table.", "web, de ponta a ponta. É o que r1 procura na tabela."))
        case "sport": story(lang.t("source port", "porta de origem"), lang.t("source port", "porta de origem"), "\(raw)", lang.t("ana's side of this conversation.", "o lado de ana nesta conversa."))
        case "dport": story(lang.t("destination port", "porta de destino"), lang.t("destination port", "porta de destino"), "\(raw)", lang.t("where web listens.", "onde web escuta."))
        case "seq": story(lang.t("sequence number", "número de sequência"), lang.t("sequence number", "número de sequência"), "\(raw)", lang.t("ana's ISN, 500 before the number wraps around to 0.", "o ISN de ana, a 500 de o número dar a volta e recomeçar em 0."))
        case "ack": story("ack", lang.t("acknowledgment number", "número de reconhecimento"), number, lang.t("worth nothing here: the ACK flag is off.", "não vale nada aqui: o flag ACK está desligado."))
        case "offset": story(lang.t("len.", "tam."), lang.t("header length", "tamanho do cabeçalho"), number, lang.t("5 words of 4 bytes, so there are no options.", "5 palavras de 4 bytes, então não há opções."))
        case "reserved": story(lang.t("free", "livre"), lang.t("reserved", "reservado"), number, lang.t("kept at zero.", "fica em zero."))
        case "flags": story("flags", "flags", "0x02", lang.t("one bit per flag: only SYN is on.", "um bit por flag: só o SYN está ligado."))
        case "window": story(lang.t("window", "janela"), lang.t("window", "janela"), number, lang.t("how many bytes ana accepts from web.", "quantos bytes ana aceita de web."))
        case "sum": story("checksum", "checksum", hex(raw), lang.t("covers the segment and the two IPs, not the TTL. That is why r1 leaves it alone.", "cobre o segmento e os dois IPs, e não o TTL. Por isso r1 não mexe nele."))
        default: story(lang.t("urgent", "urgente"), lang.t("urgent pointer", "ponteiro de urgência"), number, lang.t("almost no program uses it.", "quase nenhum programa usa."))
        }
        func hex(_ value: UInt64) -> String { "0x" + String(format: "%04X", Int(value)) }
    }

    static func readers(_ layer: SYNFrame.Layer, _ lang: AppLanguage) -> String {
        switch layer {
        case .ethernet: lang.t("Read by the neighbor on this link only.", "Quem lê: só o vizinho deste enlace.")
        case .ip: lang.t("Read by every router and by web.", "Quem lê: todo roteador e web.")
        case .tcp: lang.t("Read by ana and web only.", "Quem lê: só ana e web.")
        }
    }
}

private struct HeaderBytesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var after = false
    @State private var chosen = "ttl"

    private let first = SYNFrame(afterRouter: false), second = SYNFrame(afterRouter: true)
    private var frame: SYNFrame { after ? second : first }

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 12) {
            FigurePicker(label: lang.t("Link", "Enlace"), selection: $after, options: [(false, lang.t("On the lan", "Na lan")), (true, lang.t("Past r1", "Depois de r1"))])
            VStack(alignment: .leading, spacing: 10) {
                block(.ethernet, lang.t("Ethernet header, 14 bytes", "Cabeçalho Ethernet, 14 bytes"))
                block(.ip, lang.t("IPv4 header, 20 bytes", "Cabeçalho IPv4, 20 bytes"))
                block(.tcp, lang.t("TCP header, 20 bytes", "Cabeçalho TCP, 20 bytes"))
                HStack(spacing: 3) {
                    tail(lang.t("padding, 6 zeros", "enchimento, 6 zeros"))
                    tail(lang.t("CRC, 4 bytes, done by the card", "CRC, 4 bytes, feito pela placa"))
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 560 * s)
            FigureNote(note(chosen), reserving: SYNFrame.fields.map { note($0.id) }, lines: .center).frame(maxWidth: 560 * s)
        }
    }

    private func block(_ layer: SYNFrame.Layer, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            FigureTitle(title, color: layer.tint)
            ForEach(rows(layer), id: \.first!.id) { row in
                GeometryReader { proxy in
                    let bits = row.reduce(0) { $0 + $1.bits }, room = proxy.size.width - CGFloat(row.count - 1) * 3
                    HStack(spacing: 3) {
                        ForEach(row) { field in cell(field).frame(width: room * CGFloat(field.bits) / CGFloat(bits)) }
                    }
                }
                .frame(height: 36 * scale.figureScale)
            }
        }
    }

    /// 32-bit rows, as in the RFCs; the three Ethernet fields fit in a single one.
    private func rows(_ layer: SYNFrame.Layer) -> [[SYNFrame.Field]] {
        let fields = SYNFrame.fields.filter { $0.layer == layer }
        guard layer != .ethernet else { return [fields] }
        return Dictionary(grouping: fields) { $0.offset / 32 }.sorted { $0.key < $1.key }.map(\.value)
    }

    private func cell(_ field: SYNFrame.Field) -> some View {
        let story = HeaderFieldStory(field, in: frame, lang: lang), lit = field.id == chosen
        let changed = after && first.value(field) != second.value(field), tint = changed ? TokenPalette.number : field.layer.tint
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Button { chosen = field.id } label: {
            VStack(spacing: 1) {
                Text(story.short).font(Theme.scaled(10, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                Text(verbatim: digits(field)).font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                    .foregroundStyle(changed ? tint : Theme.text)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.9)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(tint.opacity(changed ? 0.26 : lit ? 0.24 : 0.1), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(lit ? 1 : 0.4), lineWidth: lit ? 2 : 1))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(story.name): \(story.value)")
        .accessibilityAddTraits(lit ? .isSelected : [])
    }

    /// The field in hexadecimal; the MAC has no separator, so it fits.
    private func digits(_ field: SYNFrame.Field) -> String {
        let text = String(format: "%0\(field.bits / 4)llX", frame.value(field))
        guard field.bits == 32 || field.bits == 16 else { return text }
        return stride(from: 0, to: text.count, by: 2).map { String(text.dropFirst($0).prefix(2)) }.joined(separator: " ")
    }

    private func tail(_ text: String) -> some View {
        FigureNote(text, lines: .center)
            .padding(6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                .strokeBorder(LayerInk.ethernet.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
    }

    private func note(_ id: String) -> String {
        let field = SYNFrame.fields.first { $0.id == id }!, story = HeaderFieldStory(field, in: frame, lang: lang)
        return "**\(story.name)**, `\(story.value)`: \(story.meaning) \(HeaderFieldStory.readers(field.layer, lang))"
    }
}

// MARK: mss-overhead

private struct OverheadFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var payload = 24.0

    private static let stops = [1, 24, 100, 536, 1000, 1460]

    var body: some View {
        let cost = WireCost(payload: Int(payload)), s = scale.figureScale
        VStack(spacing: 14) {
            bar(cost)
            FigureReadout(entries: [
                .init("Ethernet", Numbers.integer(cost.total - WireCost.ip - WireCost.tcp - cost.payload, language: lang), LayerInk.ethernet),
                .init("IP", "\(WireCost.ip)", LayerInk.ip),
                .init("TCP", "\(WireCost.tcp)", LayerInk.tcp),
                .init(lang.t("data", "dados"), Numbers.integer(cost.payload, language: lang), LayerInk.application),
            ])
            PlotArea(x: 0...1500, y: 0...100, xTicks: [0, 500, 1000, 1500], yTicks: [0, 25, 50, 75, 100],
                     xTitle: lang.t("bytes of data in the segment", "bytes de dados no segmento"),
                     yTitle: lang.t("% of the wire that is data", "% do fio que é dado"), height: 130,
                     format: { Numbers.integer(Int($0), language: lang) }) { plot in
                let points = (1...WireCost.largest).map { (Double($0), WireCost(payload: $0).efficiency * 100) }
                plot.line(points).stroke(LayerInk.application, lineWidth: 2)
                PlotDot(tint: LayerInk.application, side: 11 * s).position(plot(payload, cost.efficiency * 100))
            }
            FigureDial(label: lang.t("data", "dados"), value: $payload, range: 1...Double(WireCost.largest), step: 1, text: "\(Numbers.integer(cost.payload, language: lang)) B")
            FigurePicker(label: lang.t("Segment size", "Tamanho do segmento"), selection: Binding(get: { Int(payload) }, set: { payload = Double($0) }),
                         options: Self.stops.map { ($0, Numbers.integer($0, language: lang)) })
            FigureNote(note(cost), reserving: Self.stops.map { note(WireCost(payload: $0)) }, lines: .center)
        }
        .frame(maxWidth: 560 * s)
    }

    /// What goes over the wire, to scale.
    private func bar(_ cost: WireCost) -> some View {
        let parts: [(Int, Color)] = [
            (WireCost.preamble + WireCost.ethernet, LayerInk.ethernet), (WireCost.ip, LayerInk.ip), (WireCost.tcp, LayerInk.tcp),
            (cost.payload, LayerInk.application), (cost.padding + WireCost.trailer + WireCost.gap, LayerInk.ethernet),
        ]
        return GeometryReader { proxy in
            HStack(spacing: 0) {
                ForEach(parts.indices, id: \.self) { i in
                    Rectangle().fill(parts[i].1.opacity(0.55))
                        .overlay(alignment: .leading) { Theme.panel.frame(width: i == 0 ? 0 : 1) }
                        .frame(width: proxy.size.width * CGFloat(parts[i].0) / CGFloat(cost.total))
                }
            }
        }
        .frame(height: 30 * scale.figureScale)
        .clipShape(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
        .accessibilityHidden(true)
    }

    private func note(_ cost: WireCost) -> String {
        let share = (cost.efficiency * 100).formatted(.number.precision(.fractionLength(1)).locale(lang.locale))
        let total = Numbers.integer(cost.total, language: lang)
        let filler = cost.padding > 0 ? lang.t(" Of those, \(cost.padding) \(cost.padding == 1 ? "is a zero that fills" : "are zeros that fill") the frame up to its minimum.", " Desses, \(cost.padding) \(cost.padding == 1 ? "é um zero" : "são zeros"), só para o quadro chegar ao mínimo.") : ""
        return lang.t("\(lang.many(cost.payload, "byte of data occupies", "bytes of data occupy", "byte de dados ocupa", "bytes de dados ocupam")) **\(total)** bytes of wire: **\(share)%** is data.", "\(lang.many(cost.payload, "byte of data occupies", "bytes of data occupy", "byte de dados ocupa", "bytes de dados ocupam")) **\(total)** bytes de fio: **\(share)%** é dado.") + filler
    }
}
