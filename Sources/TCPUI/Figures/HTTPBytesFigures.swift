import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

/// As figuras de texto e bytes em "Bytes, HTTP/2 e HTTP/3".
enum HTTPBytesFigures: String, FigureGroup {
    case utf8 = "utf8-bytes"
    case png = "png-signature"

    var body: some View {
        switch self {
        case .utf8: UTF8Figure()
        case .png: PNGFigure()
        }
    }
}

private let lineEnd = HTTPInk.lineEnd

private func hex(_ byte: UInt8) -> String { (byte < 16 ? "0" : "") + String(byte, radix: 16, uppercase: true) }

/// O que o aluno digita, ponto de código por ponto de código, com os bits de cada byte.
private struct UTF8Figure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var typed: String?
    /// As contas são do texto inteiro; as fichas, só das primeiras letras.
    private static let limit = 12

    var body: some View {
        let text = typed ?? "a\(lang.t("ñ", "á"))€🙂", points = UTF8Point.points(text), more = points.count - Self.limit
        VStack(spacing: 14) {
            LabeledControl(label: lang.t("Type here", "Digite aqui")) {
                TextField(lang.t("Text", "Texto"), text: Binding(get: { text }, set: { typed = $0 }))
                    .accessibilityLabel(lang.t("Text", "Texto"))
                    .textFieldStyle(.roundedBorder)
                    .font(Theme.scaled(14, scale: scale, maxFactor: 1.4))
                    .frame(width: 190 * scale.figureScale)
            }
            FlowLayout(spacing: 6) {
                ValueChip(name: lang.t("characters", "caracteres"), value: "\(text.count)")
                ValueChip(name: lang.t("length in JavaScript", "length no JavaScript"), value: "\(UTF8Point.javaScriptLength(text))", tint: HTTPInk.waiting)
                ValueChip(name: "Content-Length", value: "\(text.utf8.count)", tint: TokenPalette.type)
            }
            FlowLayout(spacing: 10) {
                ForEach(Array(points.prefix(Self.limit).enumerated()), id: \.offset) { _, point in tile(point) }
            }
            if more > 0 {
                FigureNote(more == 1 ? lang.t("and 1 more, counted above", "e mais 1, contado lá em cima")
                    : lang.t("and \(more) more, counted above", "e mais \(more), contados lá em cima"))
            }
            FlowLayout(spacing: 14) {
                InkKey(name: lang.t("marks how many bytes", "marca quantos bytes são"), tint: TokenPalette.number)
                InkKey(name: lang.t("bits of the code point", "bits do ponto de código"), tint: TokenPalette.type)
            }
            FigureNote(verdict(text), reserving: [short, same], lines: .center)
                .frame(maxWidth: 520)
        }
    }

    private var short: String {
        lang.t("`length` is smaller than the number of bytes: used as `Content-Length`, it would cut the end of the page.",
               "O `length` é menor que o número de bytes: usado como `Content-Length`, ele cortaria o fim da página.")
    }

    private var same: String {
        lang.t("With ASCII only, the counts agree. That is how the mistake gets past an English-only test.",
               "Só com ASCII, as contas batem. É assim que o erro passa num teste feito em inglês.")
    }

    private func verdict(_ text: String) -> String { UTF8Point.javaScriptLength(text) < text.utf8.count ? short : same }

    private func tile(_ point: UTF8Point) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return HStack(spacing: 10) {
            VStack(spacing: 2) {
                Text(verbatim: String(Character(point.scalar)))
                    .font(Theme.scaled(20, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.text)
                    .frame(height: 26 * scale.figureScale)
                Text(verbatim: point.name)
                    .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
            }
            .frame(minWidth: 48 * scale.figureScale)
            VStack(alignment: .leading, spacing: 3) {
                ForEach(Array(point.bytes.enumerated()), id: \.offset) { _, byte in
                    HStack(spacing: 7) {
                        Text(verbatim: hex(byte.value)).fontWeight(.semibold).foregroundStyle(Theme.text)
                        HStack(spacing: 0) {
                            Text(verbatim: byte.prefix).fontWeight(.bold).foregroundStyle(TokenPalette.number)
                            Text(verbatim: byte.payload).foregroundStyle(TokenPalette.type)
                        }
                    }
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                }
            }
        }
        .fixedSize()
        .padding(8)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(Theme.hairline))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(String(Character(point.scalar))), \(point.name): \(point.bytes.map { hex($0.value) }.joined(separator: " "))")
    }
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
                ByteStrip(parts)
            }
            VStack(spacing: 8) {
                FigureTitle(lang.t("After a channel that…", "Depois de um canal que…"))
                FigurePicker(label: lang.t("Conversion", "Conversão"), selection: $damage, options: [
                    (.eighthBit, lang.t("clears the eighth bit", "zera o oitavo bit")),
                    (.toUnix, lang.t("turns CR LF into LF", "troca CR LF por LF")),
                    (.toWindows, lang.t("turns a lone LF into CR LF", "troca LF sozinho por CR LF")),
                ])
                ByteStrip(arrived)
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
            ByteField([bytes[6]], name: "Ctrl-Z"),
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
