import SwiftUI

/// Um campo de bytes: as células, o nome embaixo e, se houver, o que ele vale.
package struct ByteField: Identifiable {
    package let id: String
    let cells: [String]
    let name: String
    let note: String?
    let tint: Color?

    /// - cells: o texto de cada célula, em geral um byte em hexadecimal; `…` serve para o que foi omitido.
    package init(_ cells: [String], name: String, note: String? = nil, tint: Color? = nil, id: String? = nil) {
        self.cells = cells
        self.name = name
        self.note = note
        self.tint = tint
        self.id = id ?? name + cells.joined()
    }
}

/// Bytes em ordem, agrupados por campo. Os campos quebram linha quando acaba a largura, e um campo
/// comprido quebra dentro dele.
package struct ByteStrip: View {
    @Environment(\.textScale) private var scale
    let fields: [ByteField]
    let selected: String?
    let side: CGFloat

    /// - selected: o `id` do campo aceso; os outros ficam só com o contorno.
    package init(_ fields: [ByteField], selected: String? = nil, side: CGFloat = 26) {
        self.fields = fields
        self.selected = selected
        self.side = side
    }

    package var body: some View {
        FlowLayout(spacing: 10) {
            ForEach(fields) { field in
                VStack(alignment: .leading, spacing: 5) {
                    FlowLayout(spacing: 2) {
                        ForEach(Array(field.cells.enumerated()), id: \.offset) { _, cell in byte(cell, field) }
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        FigureNote(field.name, color: field.tint ?? Theme.secondary)
                        if let note = field.note { FigureNote(note, color: Theme.text) }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel([field.name, field.cells.joined(separator: " "), field.note].compactMap { $0 }.joined(separator: ", "))
            }
        }
    }

    private func byte(_ text: String, _ field: ByteField) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let lit = selected == nil || selected == field.id
        let tint = field.tint ?? Theme.tertiary
        return Text(text)
            .font(Theme.scaled(side * 0.47, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
            .foregroundStyle(Theme.text)
            .fixedSize()
            .padding(.horizontal, 4)
            .frame(minWidth: side * scale.figureScale, minHeight: side * 1.1 * scale.figureScale)
            .background(tint.opacity(lit ? 0.2 : 0.05), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(lit ? 0.55 : 0.25)))
    }
}
