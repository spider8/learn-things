import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum HTTPFigures: String, FigureGroup {
    case grammar = "http-message-grammar"
    case boundaries = "tcp-udp-boundaries"
    case requestLine = "request-line-bytes"
    case utf8 = "utf8-bytes"
    case png = "png-signature"

    var body: some View {
        switch self {
        case .grammar: GrammarFigure()
        case .boundaries: BoundariesFigure()
        case .requestLine: RequestLineFigure()
        case .utf8: UTF8Figure()
        case .png: PNGFigure()
        }
    }
}

/// O CR LF que fecha uma linha tem a mesma cor em todas as figuras do grupo.
private let lineEnd = TokenPalette.number

private func hex(_ byte: UInt8) -> String { (byte < 16 ? "0" : "") + String(byte, radix: 16, uppercase: true) }

/// Uma fileira na largura dela, para ficar no centro; quando não cabe, ela quebra linha.
private struct Snug<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            content.fixedSize()
            content
        }
    }
}

/// A resposta que o `curl -v` do começo da leitura mostra.
enum SampleResponse {
    static let start = "HTTP/1.1 200 OK"
    static func fields(_ lang: AppLanguage) -> [String] {
        ["content-length: \(lang.t("231", "226"))", "connection: close", "content-type: text/html; charset=utf-8"]
    }
}

/// Cada parte da gramática ao lado das linhas de uma resposta que ela descreve.
private struct GrammarFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        ViewThatFits(in: .horizontal) {
            rows(AnyLayout(HStackLayout(alignment: .top, spacing: 14)), rule: 185 * scale.figureScale)
            rows(AnyLayout(VStackLayout(alignment: .leading, spacing: 8)), rule: nil)
        }
    }

    private func rows(_ layout: AnyLayout, rule width: CGFloat?) -> some View {
        VStack(spacing: 4) {
            row("start-line CRLF", lang.t("a start line", "uma linha inicial"), [SampleResponse.start], TokenPalette.identifier, layout, width)
            row("*( field-line CRLF )", lang.t("zero or more field lines", "zero ou mais linhas de campo"), SampleResponse.fields(lang), TokenPalette.type, layout, width)
            row("CRLF", lang.t("an empty line", "uma linha vazia"), [""], lineEnd, layout, width)
            row("[ message-body ]", lang.t("maybe a body", "talvez um corpo"), ["<html> ..."], TokenPalette.string, layout, width, ended: false)
        }
    }

    private func row(_ rule: String, _ meaning: String, _ lines: [String], _ tint: Color, _ layout: AnyLayout, _ width: CGFloat?, ended: Bool = true) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return layout {
            VStack(alignment: .leading, spacing: 1) {
                FigureTitle(rule, color: tint, mono: true)
                FigureNote(meaning)
            }
            .frame(width: width, alignment: .leading)
            VStack(alignment: .leading, spacing: 5) {
                ForEach(lines, id: \.self) { line in
                    HStack(spacing: 6) {
                        if !line.isEmpty {
                            Text(line)
                                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                                .foregroundStyle(Theme.text)
                        }
                        if ended { crlf }
                    }
                    .fixedSize()
                }
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.1), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.4)))
        .accessibilityElement(children: .combine)
    }

    private var crlf: some View {
        Text("CR LF")
            .font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(lineEnd)
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(lineEnd.opacity(0.16), in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
    }
}

/// Os mesmos três `send` pelos dois transportes: o que cada `recv` devolve do outro lado.
private struct BoundariesFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigureTitle(lang.t("ana calls send three times", "ana chama send três vezes"))
                HStack(spacing: 10) {
                    Packet("AAA", label: "send 1")
                    Packet("BB", label: "send 2")
                    Packet("CCCC", label: "send 3")
                }
            }
            TileGrid(minimum: 300) {
                tile(lang.t("What web reads over TCP", "O que web lê pelo TCP"),
                     lang.t("All 9 bytes, in order. The edges of the sends are gone.", "Os 9 bytes, na ordem. As bordas dos `send` sumiram.")) {
                    Packet("AAAB", label: "recv 1")
                    Packet("BCCCC", label: "recv 2")
                }
                tile(lang.t("What web reads over UDP", "O que web lê pelo UDP"),
                     lang.t("Each datagram whole, with its edge. One was lost, another overtook it, and nobody says so.",
                            "Cada datagrama inteiro, com a borda. Um se perdeu, outro passou à frente, e ninguém avisa.")) {
                    Packet("CCCC", label: "recv 1")
                    Packet("AAA", label: "recv 2")
                    Packet("BB", label: lang.t("lost", "perdido"), lost: true)
                }
            }
        }
    }

    private func tile(_ title: String, _ note: String, @ViewBuilder packets: () -> some View) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 9) {
                FigureTitle(title)
                FlowLayout(spacing: 10) { packets() }
                FigureNote(note)
            }
        }
    }
}

/// Os bytes de um `send` ou de um `recv` numa caixa: a caixa é a borda.
private struct Packet: View {
    let bytes: String
    let label: String
    let lost: Bool

    init(_ bytes: String, label: String, lost: Bool = false) {
        self.bytes = bytes
        self.label = label
        self.lost = lost
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 4) {
            GlyphStrip(text: bytes, tint: { tint(Array(bytes)[$0]) }, side: 20)
                .opacity(lost ? 0.45 : 1)
                .padding(4)
                .overlay(shape.strokeBorder(lost ? SegmentPalette.lost : Theme.secondary, style: StrokeStyle(lineWidth: 1.5, dash: lost ? [4, 3] : [])))
            FigureNote(label, color: lost ? SegmentPalette.lost : Theme.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(bytes)")
    }

    private func tint(_ byte: Character) -> Color {
        switch byte {
        case "A": TokenPalette.identifier
        case "B": TokenPalette.type
        default: TokenPalette.keyword
        }
    }
}

/// O que chegou, cortado como o `parseRequestLine` corta: as partes da linha e a sobra.
struct RequestLineSketch {
    let arrived: String
    /// Método, alvo e versão; vazio enquanto não há CRLF.
    let parts: [String]
    let rest: String
    let consumed: Int

    init(_ arrived: String) {
        self.arrived = arrived
        guard let end = arrived.range(of: "\r\n") else {
            (parts, rest, consumed) = ([], arrived, 0)
            return
        }
        parts = arrived[..<end.lowerBound].split(separator: " ").map(String.init)
        rest = String(arrived[end.upperBound...])
        consumed = arrived.utf8.count - rest.utf8.count
    }

    static let half = RequestLineSketch("GET / HT")
    static let whole = RequestLineSketch("GET / HTTP/1.1\r\nHo")
}

/// As duas chamadas do texto: sem CRLF nada é usado; com ele, a linha sai e a sobra fica.
private struct RequestLineFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        VStack(spacing: 10) {
            call(1, .half, lang.t("8 bytes arrived, and no CR LF among them", "Chegaram 8 bytes, e nenhum CR LF entre eles"),
                 result: lang.t("nothing yet", "nada ainda"))
            call(2, .whole, lang.t("More bytes arrived, with the CR LF", "Chegaram mais bytes, com o CR LF"),
                 result: "GET / 1.1")
        }
    }

    private func call(_ number: Int, _ sketch: RequestLineSketch, _ title: String, result: String) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 8) {
                    StageNumber(number: number)
                    FigureTitle(title)
                }
                ByteStrip(fields(sketch), side: 23)
                FlowLayout(spacing: 6) {
                    ValueChip(name: lang.t("returns", "devolve"), value: result, tint: sketch.parts.isEmpty ? Theme.secondary : TokenPalette.identifier)
                    ValueChip(name: lang.t("bytes used", "bytes usados"), value: "\(sketch.consumed)", tint: sketch.parts.isEmpty ? Theme.secondary : TokenPalette.identifier)
                }
            }
        }
    }

    private func fields(_ sketch: RequestLineSketch) -> [ByteField] {
        let names = [lang.t("method", "método"), lang.t("target", "alvo"), lang.t("version", "versão")]
        var fields: [ByteField] = []
        for (part, name) in zip(sketch.parts, names) {
            fields.append(ByteField(part.map(String.init), name: name, tint: TokenPalette.identifier))
            fields.append(name == names.last
                ? ByteField(["CR", "LF"], name: lang.t("end of the line", "fim da linha"), tint: lineEnd)
                : ByteField(["·"], name: "SP", id: "space after \(name)"))
        }
        fields.append(ByteField(sketch.rest.map(visibleGlyph), name: lang.t("kept for the next call", "fica para a próxima chamada")))
        return fields
    }
}

/// Um caractere de cada tamanho em UTF-8, e a soma dos dois jeitos de contar.
private struct UTF8Figure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let text = "a\(lang.t("ñ", "á"))€🙂"
        VStack(spacing: 12) {
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 7) {
                ForEach(Array(text.enumerated()), id: \.offset) { _, char in
                    let bytes = Array(String(char).utf8)
                    GridRow {
                        GlyphCell(char: char, tint: TokenPalette.identifier, strong: true, side: 28)
                        HStack(spacing: 2) {
                            ForEach(bytes.indices, id: \.self) { byte(bytes[$0]) }
                        }
                        FigureNote(size(bytes.count))
                    }
                }
            }
            HStack(spacing: 6) {
                ValueChip(name: lang.t("characters", "caracteres"), value: "\(text.count)")
                ValueChip(name: "bytes", value: "\(text.utf8.count)", tint: TokenPalette.type)
            }
        }
    }

    private func byte(_ value: UInt8) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Text(hex(value))
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
            .foregroundStyle(Theme.text)
            .frame(width: 32 * scale.figureScale, height: 30 * scale.figureScale)
            .background(TokenPalette.type.opacity(0.2), in: shape)
            .overlay(shape.strokeBorder(TokenPalette.type.opacity(0.55)))
    }

    private func size(_ count: Int) -> String { count == 1 ? "1 byte" : "\(count) bytes" }
}

/// Os estragos que a assinatura do PNG denuncia, cada um em trechos: como era e como chega.
enum PNGDamage: CaseIterable {
    case eighthBit, toUnix, toWindows

    static let signature: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]

    /// O campo da assinatura que muda, em posições dela.
    var target: Range<Int> {
        switch self {
        case .eighthBit: 0..<1
        case .toUnix: 4..<6
        case .toWindows: 7..<8
        }
    }

    var replacement: [UInt8] {
        switch self {
        case .eighthBit: [0x09]
        case .toUnix: [0x0A]
        case .toWindows: [0x0D, 0x0A]
        }
    }

    var arrived: [UInt8] {
        Self.signature[..<target.lowerBound] + replacement + Self.signature[target.upperBound...]
    }
}

/// A assinatura por partes e, embaixo, como ela chega depois de cada conversão.
private struct PNGFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var damage = PNGDamage.toUnix

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigureTitle(lang.t("The signature", "A assinatura"))
                Snug { ByteStrip(parts) }
            }
            VStack(spacing: 8) {
                FigureTitle(lang.t("After a channel that…", "Depois de um canal que…"))
                FigurePicker(label: lang.t("Conversion", "Conversão"), selection: $damage, options: [
                    (.eighthBit, lang.t("clears the eighth bit", "zera o oitavo bit")),
                    (.toUnix, lang.t("turns CR LF into LF", "troca CR LF por LF")),
                    (.toWindows, lang.t("turns a lone LF into CR LF", "troca LF sozinho por CR LF")),
                ])
                Snug { ByteStrip(arrived) }
                FigureNote(lang.t("The bytes no longer match the signature: the file is rejected.", "Os bytes não batem mais com a assinatura: o arquivo é recusado."))
            }
        }
    }

    private var parts: [ByteField] {
        let bytes = PNGDamage.signature.map(hex)
        return [
            ByteField([bytes[0]], name: lang.t("eighth bit on", "8º bit ligado"), tint: TokenPalette.keyword),
            ByteField(Array(bytes[1...3]), name: "P N G", tint: TokenPalette.identifier),
            ByteField(Array(bytes[4...5]), name: "CR LF", tint: lineEnd),
            ByteField([bytes[6]], name: lang.t("not text", "não é texto")),
            ByteField([bytes[7]], name: "LF", tint: lineEnd),
        ]
    }

    private var arrived: [ByteField] {
        let bytes = PNGDamage.signature.map(hex), target = damage.target
        let was = bytes[target].joined(separator: " ")
        let same = lang.t("unchanged", "igual")
        let changed = ByteField(damage.replacement.map(hex), name: lang.t("was \(was)", "era \(was)"), tint: Theme.fail)
        let before = target.lowerBound > 0 ? [ByteField(Array(bytes[..<target.lowerBound]), name: same, id: "before")] : []
        let after = target.upperBound < bytes.count ? [ByteField(Array(bytes[target.upperBound...]), name: same, id: "after")] : []
        return before + [changed] + after
    }
}
