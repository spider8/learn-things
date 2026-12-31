import Foundation
import LearnCore

/// One field of a header: which bytes it takes and what they say.
public struct DecodedField: Hashable, Sendable, Identifiable {
    public let name: String
    /// Positions in the frame.
    public let bytes: Range<Int>
    public let value: String
    public let note: String?
    /// The note says something is wrong, such as a checksum that does not hold.
    public let isBad: Bool

    public var id: Int { bytes.lowerBound }
}

public struct DecodedLayer: Hashable, Sendable, Identifiable {
    public enum Kind: String, Hashable, Sendable {
        case ethernet, arp, ipv4, icmp, udp, tcp, dns, http, data, padding
    }

    public let kind: Kind
    public let bytes: Range<Int>
    public let fields: [DecodedField]

    public var id: Int { bytes.lowerBound }

    public func title(_ language: AppLanguage) -> String {
        switch kind {
        case .ethernet: "Ethernet"
        case .arp: "ARP"
        case .ipv4: "IPv4"
        case .icmp: "ICMP"
        case .udp: "UDP"
        case .tcp: "TCP"
        case .dns: "DNS"
        case .http: "HTTP"
        case .data: language.t("Data", "Dados")
        case .padding: language.t("Filler", "Enchimento")
        }
    }
}

/// An Ethernet frame read layer by layer, as a network analyzer does. It never fails: what makes no sense
/// is left as data.
public struct DecodedFrame: Hashable, Sendable {
    public let bytes: [UInt8]
    public let layers: [DecodedLayer]
    /// The frame in one line.
    public let summary: String

    public init(_ bytes: [UInt8], language: AppLanguage) {
        var reader = FrameReader(bytes: bytes, lang: language)
        reader.ethernet()
        self.bytes = bytes
        layers = reader.layers
        summary = reader.summary
    }

    public func field(at byte: Int) -> (layer: DecodedLayer, field: DecodedField)? {
        guard let layer = layers.first(where: { $0.bytes.contains(byte) }),
              let field = layer.fields.first(where: { $0.bytes.contains(byte) }) else { return nil }
        return (layer, field)
    }
}

private struct FrameReader {
    let bytes: [UInt8]
    let lang: AppLanguage
    var layers: [DecodedLayer] = []
    var summary = ""

    init(bytes: [UInt8], lang: AppLanguage) {
        self.bytes = bytes
        self.lang = lang
    }

    // MARK: Bytes

    private func u16(_ at: Int) -> Int { Int(bytes[at]) << 8 | Int(bytes[at + 1]) }
    private func u32(_ at: Int) -> Int { u16(at) << 16 | u16(at + 2) }
    private func mac(_ at: Int) -> String { bytes[at..<at + 6].map { String(format: "%02x", $0) }.joined(separator: ":") }
    private func ip(_ at: Int) -> String { bytes[at..<at + 4].map(String.init).joined(separator: ".") }
    private func hex(_ n: Int, _ digits: Int = 4) -> String { "0x" + String(format: "%0\(digits)x", n) }
    private func count(_ n: Int) -> String { lang.many(n, "byte", "bytes", "byte", "bytes") }

    private func holds(_ list: [UInt8]) -> Bool { InternetChecksum.of(InternetChecksum.words(list)) == 0 }

    private func field(_ en: String, _ pt: String, _ at: Int, _ size: Int, _ value: String, _ note: String? = nil, bad: Bool = false) -> DecodedField {
        DecodedField(name: lang.t(en, pt), bytes: at..<at + size, value: value, note: note, isBad: bad)
    }

    private func checksum(_ at: Int, holds: Bool) -> DecodedField {
        field("checksum", "checksum", at, 2, hex(u16(at)), holds ? lang.t("holds", "confere") : lang.t("does not hold", "não confere"), bad: !holds)
    }

    private mutating func add(_ kind: DecodedLayer.Kind, _ range: Range<Int>, _ fields: [DecodedField]) {
        layers.append(DecodedLayer(kind: kind, bytes: range, fields: fields))
    }

    /// Bytes this reader does not open: they are a layer with a single field.
    private mutating func rest(_ kind: DecodedLayer.Kind, _ range: Range<Int>, _ value: String? = nil, _ note: String? = nil) {
        guard !range.isEmpty else { return }
        add(kind, range, [DecodedField(name: lang.t("content", "conteúdo"), bytes: range, value: value ?? count(range.count), note: note, isBad: false)])
    }

    private func text(_ range: Range<Int>) -> String {
        String(String.UnicodeScalarView(bytes[range].map { (32...126).contains($0) ? Unicode.Scalar($0) : "·" }))
    }

    // MARK: Layers

    mutating func ethernet() {
        guard bytes.count >= 14 else {
            summary = lang.t("too short to be a frame", "curto demais para ser um quadro")
            return rest(.data, 0..<bytes.count)
        }
        let type = u16(12), to = mac(0)
        add(.ethernet, 0..<14, [
            field("destination", "destino", 0, 6, to, to == "ff:ff:ff:ff:ff:ff" ? lang.t("everyone on this link", "todos neste enlace") : nil),
            field("source", "origem", 6, 6, mac(6)),
            field("type", "tipo", 12, 2, hex(type), [0x0800: "IPv4", 0x0806: "ARP"][type]),
        ])
        switch type {
        case 0x0806 where bytes.count >= 42: arp()
        case 0x0800 where bytes.count >= 34: ipv4()
        default:
            summary = lang.t("type ", "tipo ") + hex(type) + ", " + count(bytes.count)
            rest(.data, 14..<bytes.count)
        }
    }

    private mutating func arp() {
        let operation = u16(20), asks = operation == 1
        add(.arp, 14..<42, [
            field("hardware", "hardware", 14, 2, "\(u16(14))", u16(14) == 1 ? "Ethernet" : nil),
            field("protocol", "protocolo", 16, 2, hex(u16(16)), u16(16) == 0x0800 ? "IPv4" : nil),
            field("MAC size", "tamanho do MAC", 18, 1, "\(bytes[18])"),
            field("IP size", "tamanho do IP", 19, 1, "\(bytes[19])"),
            field("operation", "operação", 20, 2, "\(operation)", asks ? lang.t("request", "pergunta") : operation == 2 ? lang.t("reply", "resposta") : nil),
            field("sender MAC", "MAC de quem fala", 22, 6, mac(22)),
            field("sender IP", "IP de quem fala", 28, 4, ip(28)),
            field("target MAC", "MAC procurado", 32, 6, mac(32), asks ? lang.t("what the request wants to know", "o que a pergunta quer saber") : nil),
            field("target IP", "IP procurado", 38, 4, ip(38)),
        ])
        summary = asks ? lang.t("who has \(ip(38))? tell \(ip(28))", "quem tem \(ip(38))? avise \(ip(28))")
            : lang.t("\(ip(28)) is at \(mac(22))", "\(ip(28)) está em \(mac(22))")
        rest(.padding, 42..<bytes.count)
    }

    private mutating func ipv4() {
        let header = Int(bytes[14] & 15) * 4, total = u16(16), body = 14 + header, end = 14 + total
        guard bytes[14] >> 4 == 4, header >= 20, header <= total, end <= bytes.count else {
            summary = lang.t("an IPv4 packet whose sizes do not add up", "um pacote IPv4 cujos tamanhos não fecham")
            return rest(.data, 14..<bytes.count)
        }
        let number = Int(bytes[23]), fragment = u16(20)
        var fields = [
            field("version and header", "versão e cabeçalho", 14, 1, hex(Int(bytes[14]), 2), lang.t("version 4, header of \(header) bytes", "versão 4, cabeçalho de \(header) bytes")),
            field("service", "serviço", 15, 1, "\(bytes[15])"),
            field("total length", "tamanho total", 16, 2, lang.number(total), lang.t("header and payload", "cabeçalho e carga")),
            field("identification", "identificação", 18, 2, "\(u16(18))"),
            field("fragmentation", "fragmentação", 20, 2, hex(fragment), fragment & 0x4000 != 0 ? lang.t("do not split", "não partir") : nil),
            field("TTL", "TTL", 22, 1, "\(bytes[22])", lang.t("routers it can still cross", "roteadores que ainda pode cruzar")),
            field("protocol", "protocolo", 23, 1, "\(number)", [1: "ICMP", 6: "TCP", 17: "UDP"][number]),
            checksum(24, holds: holds(Array(bytes[14..<body]))),
            field("source", "origem", 26, 4, ip(26)),
            field("destination", "destino", 30, 4, ip(30)),
        ]
        if header > 20 { fields.append(field("options", "opções", 34, header - 20, count(header - 20))) }
        add(.ipv4, 14..<body, fields)

        let route = lang.t("\(ip(26)) to \(ip(30))", "\(ip(26)) para \(ip(30))")
        switch number {
        case 1 where end - body >= 8: icmp(body..<end, route)
        case 17 where end - body >= 8: udp(body..<end, route)
        case 6 where end - body >= 20: tcp(body..<end, route)
        default:
            summary = route + lang.t(", protocol \(number)", ", protocolo \(number)")
            rest(.data, body..<end)
        }
        rest(.padding, end..<bytes.count)
    }

    private mutating func icmp(_ range: Range<Int>, _ route: String) {
        let at = range.lowerBound, type = bytes[at], isPing = type == 8 || type == 0
        let name = switch type {
        case 8: lang.t("ping, request", "ping, pergunta")
        case 0: lang.t("ping, reply", "ping, resposta")
        case 11: lang.t("the TTL ran out", "o TTL acabou")
        case 3: lang.t("destination unreachable", "destino inalcançável")
        default: lang.t("type \(type)", "tipo \(type)")
        }
        var fields = [
            field("type", "tipo", at, 1, "\(type)", name),
            field("code", "código", at + 1, 1, "\(bytes[at + 1])"),
            checksum(at + 2, holds: holds(Array(bytes[range]))),
        ]
        fields += isPing
            ? [field("identifier", "identificador", at + 4, 2, "\(u16(at + 4))"), field("sequence", "sequência", at + 6, 2, "\(u16(at + 6))")]
            : [field("not used", "não usado", at + 4, 4, "\(u32(at + 4))")]
        add(.icmp, at..<at + 8, fields)
        summary = route + ", " + name + (isPing ? " \(u16(at + 6))" : "")
        rest(.data, at + 8..<range.upperBound, isPing ? text(at + 8..<range.upperBound) : nil,
             isPing ? nil : lang.t("the start of the packet that failed", "o começo do pacote que falhou"))
    }

    private func pseudo(_ range: Range<Int>, _ number: UInt8) -> [UInt8] {
        Array(bytes[26..<34]) + [0, number, UInt8(range.count >> 8), UInt8(range.count & 255)] + bytes[range]
    }

    private mutating func udp(_ range: Range<Int>, _ route: String) {
        let at = range.lowerBound, from = u16(at), to = u16(at + 2)
        add(.udp, at..<at + 8, [
            field("source port", "porta de origem", at, 2, "\(from)", from == 53 ? "DNS" : nil),
            field("destination port", "porta de destino", at + 2, 2, "\(to)", to == 53 ? "DNS" : nil),
            field("length", "tamanho", at + 4, 2, "\(u16(at + 4))", lang.t("header and data", "cabeçalho e dados")),
            u16(at + 6) == 0
                ? field("checksum", "checksum", at + 6, 2, hex(0), lang.t("not computed", "não calculado"))
                : checksum(at + 6, holds: holds(pseudo(range, 17))),
        ])
        summary = route + ", UDP, " + count(range.count - 8)
        let body = at + 8..<range.upperBound
        if from == 53 || to == 53, let fields = dns(body) { add(.dns, body, fields) } else { rest(.data, body) }
    }

    /// The fields of a DNS message with its questions and records, or nil if it does not read to the end.
    private mutating func dns(_ range: Range<Int>) -> [DecodedField]? {
        let start = range.lowerBound, end = range.upperBound
        guard range.count >= 12 else { return nil }
        let isAnswer = bytes[start + 2] & 0x80 != 0, questions = u16(start + 4), answers = u16(start + 6)
        var fields = [
            field("id", "id", start, 2, hex(u16(start))),
            field("flags", "flags", start + 2, 2, hex(u16(start + 2)), isAnswer ? lang.t("answer", "resposta") : lang.t("question", "pergunta")),
            field("questions", "perguntas", start + 4, 2, "\(questions)"),
            field("answers", "respostas", start + 6, 2, "\(answers)"),
            field("other records", "outros registros", start + 8, 4, "\(u16(start + 8) + u16(start + 10))"),
        ]
        var at = start + 12, asked = "", found: [String] = []
        for _ in 0..<questions {
            guard let name = name(at, from: start, limit: end), name.end + 4 <= end else { return nil }
            asked = name.text
            fields.append(field("name", "nome", at, name.end - at, name.text))
            fields.append(field("type", "tipo", name.end, 2, "\(u16(name.end))", u16(name.end) == 1 ? lang.t("IPv4 address", "endereço IPv4") : nil))
            fields.append(field("class", "classe", name.end + 2, 2, "\(u16(name.end + 2))", "internet"))
            at = name.end + 4
        }
        for _ in 0..<answers {
            guard let name = name(at, from: start, limit: end), name.end + 10 <= end else { return nil }
            let type = u16(name.end), size = u16(name.end + 8), data = name.end + 10
            guard data + size <= end else { return nil }
            fields.append(field("name", "nome", at, name.end - at, name.text, name.points ? lang.t("a pointer to a name already written", "um ponteiro para um nome já escrito") : nil))
            fields.append(field("type", "tipo", name.end, 2, "\(type)", type == 1 ? lang.t("IPv4 address", "endereço IPv4") : nil))
            fields.append(field("class", "classe", name.end + 2, 2, "\(u16(name.end + 2))", "internet"))
            fields.append(field("validity", "validade", name.end + 4, 4, "\(u32(name.end + 4)) s"))
            fields.append(field("data size", "tamanho dos dados", name.end + 8, 2, "\(size)"))
            if size > 0 {
                let isAddress = type == 1 && size == 4
                if isAddress { found.append(ip(data)) }
                fields.append(field("data", "dados", data, size, isAddress ? ip(data) : count(size)))
            }
            at = data + size
        }
        guard at == end else { return nil }
        summary = isAnswer
            ? "DNS, \(asked): " + (found.isEmpty ? lang.t("no address", "nenhum endereço") : found.joined(separator: ", "))
            : lang.t("DNS, what is the address of \(asked)?", "DNS, qual é o endereço de \(asked)?")
        return fields
    }

    /// The name at `at`, with the pointers followed, and where it ends there. A pointer only goes back, so it stops.
    private func name(_ at: Int, from start: Int, limit: Int) -> (text: String, end: Int, points: Bool)? {
        var labels: [String] = [], at = at, end: Int?, lowest = at
        while at < limit {
            let size = Int(bytes[at])
            if size == 0 { return (labels.joined(separator: "."), end ?? at + 1, end != nil) }
            if size >= 0xC0 {
                guard at + 1 < limit else { return nil }
                let target = start + (size & 0x3F) << 8 + Int(bytes[at + 1])
                guard target < lowest else { return nil }
                end = end ?? at + 2
                lowest = target
                at = target
            } else {
                guard size < 64, at + 1 + size <= limit else { return nil }
                labels.append(text(at + 1..<at + 1 + size))
                at += 1 + size
            }
        }
        return nil
    }

    private mutating func tcp(_ range: Range<Int>, _ route: String) {
        let at = range.lowerBound, header = Int(bytes[at + 12] >> 4) * 4, flags = Int(bytes[at + 13])
        guard header >= 20, header <= range.count else {
            summary = route + lang.t(", a TCP header whose size does not add up", ", um cabeçalho TCP cujo tamanho não fecha")
            return rest(.data, range)
        }
        let names = [(2, "SYN"), (16, "ACK"), (8, "PSH"), (1, "FIN"), (4, "RST")].filter { flags & $0.0 != 0 }.map(\.1).joined(separator: " ")
        var fields = [
            field("source port", "porta de origem", at, 2, "\(u16(at))"),
            field("destination port", "porta de destino", at + 2, 2, "\(u16(at + 2))"),
            field("sequence number", "número de sequência", at + 4, 4, "\(u32(at + 4))"),
            field("acknowledgment number", "número de confirmação", at + 8, 4, "\(u32(at + 8))", flags & 16 == 0 ? lang.t("worth nothing without ACK", "não vale nada sem o ACK") : nil),
            field("header length", "tamanho do cabeçalho", at + 12, 1, "\(header / 4)", lang.t("words of 4 bytes", "palavras de 4 bytes")),
            field("flags", "flags", at + 13, 1, hex(flags, 2), names),
            field("window", "janela", at + 14, 2, lang.number(u16(at + 14))),
            checksum(at + 16, holds: holds(pseudo(range, 6))),
            field("urgent", "urgente", at + 18, 2, "\(u16(at + 18))"),
        ]
        if header > 20 { fields.append(field("options", "opções", at + 20, header - 20, count(header - 20))) }
        add(.tcp, at..<at + header, fields)
        let data = at + header..<range.upperBound
        summary = "\(ip(26)):\(u16(at)) \(lang.t("to", "para")) \(ip(30)):\(u16(at + 2)), \(names)" + (data.isEmpty ? "" : ", " + count(data.count))
        let start = text(data.prefix(80))
        if ["GET ", "POST ", "HEAD ", "PUT ", "DELETE ", "HTTP/1."].contains(where: start.hasPrefix) {
            let line = String(decoding: bytes[data].prefix { $0 != 13 }, as: UTF8.self)
            summary = line
            rest(.http, data, line)
        } else {
            rest(.data, data)
        }
    }
}
