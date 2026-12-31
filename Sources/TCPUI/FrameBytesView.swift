import LearnCore
import LearnUI
import SwiftUI
import TCPCore

extension DecodedLayer.Kind {
    var tint: Color {
        switch self {
        case .ethernet, .arp: LayerInk.ethernet
        case .ipv4: LayerInk.ip
        case .icmp, .udp, .tcp: LayerInk.tcp
        case .dns, .http, .data: LayerInk.application
        case .padding: Theme.tertiary
        }
    }
}

/// The bytes of a frame in rows, with each field as one block of the color of its layer. Shared by the
/// chapter figure and the full path.
struct FrameBytesView: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let frame: DecodedFrame
    /// The first byte of the chosen field.
    @Binding var chosen: Int?
    /// Rows past this many are only counted: a full frame has 95 of them.
    var limit = 160

    private struct Piece: Identifiable {
        let bytes: Range<Int>
        let layer: DecodedLayer
        let field: DecodedField
        var id: Int { bytes.lowerBound }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .horizontal) {
                rows(of: 16)
                rows(of: 8)
            }
            if frame.bytes.count > limit {
                FigureNote(lang.t("and ", "e ") + lang.many(frame.bytes.count - limit, "more byte", "more bytes", "outro byte", "outros bytes") + lang.t(" of the same field", " do mesmo campo"))
            }
        }
    }

    private func rows(of columns: Int) -> some View {
        let shown = min(frame.bytes.count, limit)
        return VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(stride(from: 0, to: shown, by: columns)), id: \.self) { start in
                HStack(spacing: 0) {
                    Text(verbatim: String(format: "%04x", start))
                        .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize()
                        .padding(.trailing, 8)
                        .accessibilityHidden(true)
                    ForEach(pieces(start..<min(start + columns, shown))) { block($0) }
                }
            }
        }
    }

    /// A row cut where the field changes.
    private func pieces(_ row: Range<Int>) -> [Piece] {
        frame.layers.flatMap { layer in
            layer.fields.compactMap { field in
                let bytes = field.bytes.clamped(to: row)
                return bytes.isEmpty ? nil : Piece(bytes: bytes, layer: layer, field: field)
            }
        }
    }

    private func block(_ piece: Piece) -> some View {
        let lit = piece.field.bytes.lowerBound == chosen
        let tint = piece.field.isBad ? Theme.fail : piece.layer.kind.tint
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let continues = piece.bytes.lowerBound > piece.field.bytes.lowerBound
        return Button { chosen = piece.field.bytes.lowerBound } label: {
            HStack(spacing: 0) {
                ForEach(piece.bytes, id: \.self) { at in
                    Text(verbatim: String(format: "%02x", frame.bytes[at]))
                        .frame(width: 24 * scale.figureScale, height: 24 * scale.figureScale)
                }
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: lit ? .bold : .medium, design: .monospaced))
            .foregroundStyle(piece.layer.kind == .padding && !lit ? Theme.secondary : Theme.text)
            .background(tint.opacity(lit ? 0.42 : 0.15), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(lit ? 1 : 0.35), lineWidth: lit ? 1.5 : 1))
            .padding(.horizontal, 1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("\(piece.layer.title(lang)), \(piece.field.name)")
        .accessibilityLabel("\(piece.layer.title(lang)), \(piece.field.name): \(piece.field.value)")
        .accessibilityAddTraits(lit ? .isSelected : [])
        .accessibilityHidden(continues)
    }
}

/// The chosen field in words.
extension DecodedFrame {
    func story(at byte: Int?, _ lang: AppLanguage) -> String {
        guard let byte, let (layer, field) = field(at: byte) else {
            return lang.t("Click a byte to see its field.", "Clique num byte para ver o campo dele.")
        }
        return "**\(layer.title(lang)), \(field.name)**: \(field.value)" + (field.note.map { " (\($0))" } ?? "")
    }

    /// The layers present, each with its color.
    @MainActor func legend(_ lang: AppLanguage) -> [FigureLegend.Entry] {
        layers.map { FigureLegend.Entry($0.title(lang), $0.kind.tint, hollow: $0.kind == .padding) }
    }
}
