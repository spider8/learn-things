import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// As tabelas de um schema e as setas das chaves estrangeiras, com as contagens do momento. Clicar numa
/// tabela abre o detalhe dela.
struct SchemaDiagramView: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let diagram: SchemaDiagram
    let open: (String) -> Void
    @State private var width: CGFloat = 0
    @State private var hovered: String?

    private static let fontSize: CGFloat = 11

    var body: some View {
        let factor = min(max(scale, 1), 1.35)
        let box = diagram.boxWidth(character: 6.65)
        let columns = max(1, Int((width / factor - 28 + SchemaDiagram.gap.width) / (box + SchemaDiagram.gap.width)))
        let layout = diagram.layout(boxWidth: box, columns: columns)
        VStack(spacing: 0) {
            Color.clear.frame(maxWidth: .infinity, minHeight: 0, maxHeight: 0)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            FitDiagram(natural: layout.size, readable: 0.92 * factor, upTo: 1.25 * factor) { zoom in
                ZStack(alignment: .topLeading) {
                    ForEach(diagram.tables, id: \.name) { table in
                        if let frame = layout.boxes[table.name] {
                            card(table, zoom)
                                .frame(width: frame.width * zoom, height: frame.height * zoom)
                                .offset(x: frame.minX * zoom, y: frame.minY * zoom)
                        }
                    }
                    wires(layout, zoom)
                }
                .frame(width: layout.size.width * zoom, height: layout.size.height * zoom, alignment: .topLeading)
            }
        }
    }

    private func card(_ table: SchemaDiagram.Table, _ zoom: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6 * zoom, style: .continuous)
        let outside = table.rows == nil
        return Button { open(table.name) } label: {
            VStack(spacing: 0) {
                HStack(spacing: 6 * zoom) {
                    Text(table.name).font(font(zoom, .bold)).foregroundStyle(Theme.text)
                    Spacer(minLength: 0)
                    if let rows = table.rows {
                        Text(lang.many(rows, "row", "rows", "linha", "linhas")).font(font(zoom)).foregroundStyle(Theme.secondary).layoutPriority(1)
                    }
                }
                .padding(.horizontal, 8 * zoom)
                .frame(height: SchemaDiagram.headerHeight * zoom)
                .background(outside ? .clear : Theme.link.opacity(hovered == table.name ? 0.24 : 0.14))
                if !table.columns.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(table.columns, id: \.name) { column in
                            HStack(spacing: 6 * zoom) {
                                Text(column.name).font(font(zoom, column.isPrimary ? .bold : .regular)).foregroundStyle(Theme.text).layoutPriority(1)
                                Spacer(minLength: 0)
                                Text(column.note).font(font(zoom)).foregroundStyle(Theme.secondary)
                            }
                            .frame(height: SchemaDiagram.rowHeight * zoom)
                        }
                    }
                    .padding(.horizontal, 8 * zoom)
                    .padding(.vertical, 3 * zoom)
                }
            }
            .lineLimit(1)
            .background(Theme.panel)
            .clipShape(shape)
            .overlay(shape.strokeBorder(outside ? Theme.secondary : Theme.link.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: outside ? [4, 3] : [])))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(outside)
        .onHover { hovered = $0 && !outside ? table.name : nil }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(table))
        .accessibilityAddTraits(.isButton)
    }

    private func wires(_ layout: SchemaDiagram.Layout, _ zoom: CGFloat) -> some View {
        Canvas { context, _ in
            for (link, points) in layout.wires {
                let lit = hovered == nil || hovered == link.from || hovered == link.to
                let p = points.map { CGPoint(x: $0.x * zoom, y: $0.y * zoom) }
                let color = GraphicsContext.Shading.color((lit ? Theme.text : Theme.secondary).opacity(lit ? 0.75 : 0.25))
                let tip = 6 * zoom, end = p[p.count - 1]
                var line = Path()
                line.move(to: p[0])
                if p.count == 2, p[0].x <= end.x + 1 {
                    let out = max(p[0].x, end.x) + 16 * zoom
                    line.addLine(to: CGPoint(x: out, y: p[0].y))
                    line.addLine(to: CGPoint(x: out, y: end.y))
                    line.addLine(to: CGPoint(x: end.x + tip, y: end.y))
                } else {
                    for k in stride(from: 1, to: p.count, by: 2) {
                        let a = p[k - 1], b = k == p.count - 1 ? CGPoint(x: end.x + tip, y: end.y) : p[k]
                        let middle = (a.x + b.x) / 2
                        line.addCurve(to: b, control1: CGPoint(x: middle, y: a.y), control2: CGPoint(x: middle, y: b.y))
                        if k + 1 < p.count { line.addLine(to: p[k + 1]) }
                    }
                }
                context.stroke(line, with: color, lineWidth: 1.2 * zoom)
                var head = Path()
                head.move(to: end)
                head.addLine(to: CGPoint(x: end.x + tip, y: end.y - tip * 0.6))
                head.addLine(to: CGPoint(x: end.x + tip, y: end.y + tip * 0.6))
                head.closeSubpath()
                context.fill(head, with: color)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func spoken(_ table: SchemaDiagram.Table) -> String {
        let links = diagram.links.filter { $0.from == table.name }
            .map { lang.t("\($0.column) references \($0.to)", "\($0.column) referencia \($0.to)") }
        let rows = table.rows.map { [lang.many($0, "row", "rows", "linha", "linhas")] } ?? [lang.t("in another schema", "em outro schema")]
        return ([lang.t("Table \(table.name)", "Tabela \(table.name)")] + rows + links).joined(separator: ", ")
    }

    private func font(_ zoom: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: Self.fontSize * zoom, weight: weight, design: .monospaced)
    }
}
