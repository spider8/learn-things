import LearnCore
import LearnUI
import SwiftUI

/// The structs of an ```` ```alinhamento ```` block: one row per 8-byte word, with the fields in
/// color and the padding hatched. Side by side when they fit, so that height compares size.
struct StructLayoutView: View {
    @Environment(\.appLanguage) private var lang
    let structs: [StructLayout]
    let size: CGFloat

    private var mono: CGFloat { max(size * 0.72, Theme.minimumSize) }
    private var row: CGFloat { mono * 2.5 }
    private var gutter: CGFloat { mono * 2 }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 28) { drawings(cell: mono * 3.1) }
            VStack(spacing: 20) { drawings(cell: mono * 3.1) }
            VStack(spacing: 20) { drawings(cell: mono * 2.2) }
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .card(radius: Theme.innerRadius)
    }

    private func drawings(cell: CGFloat) -> some View {
        ForEach(structs, id: \.name) { layout in
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(layout.name).font(.system(size: size * 0.8, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.text)
                    Spacer(minLength: 8)
                    Text(lang.many(layout.size, "byte", "bytes", "byte", "bytes")).font(.system(size: size * 0.8, weight: .semibold)).foregroundStyle(Theme.text)
                }
                .padding(.leading, gutter)
                ruler(layout, cell: cell)
                legend(layout).padding(.leading, gutter)
            }
            .frame(width: gutter + cell * CGFloat(StructLayout.word))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken(layout))
        }
    }

    // MARK: The ruler

    private func ruler(_ layout: StructLayout, cell: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 0) {
                ForEach(0..<StructLayout.word, id: \.self) { Text("\($0)").frame(width: cell) }
            }
            .padding(.leading, gutter)
            ForEach(Array(layout.words.enumerated()), id: \.offset) { index, word in
                HStack(spacing: 0) {
                    Text("\(index * StructLayout.word)")
                        .padding(.trailing, 8)
                        .frame(width: gutter, alignment: .trailing)
                    ForEach(Array(word.enumerated()), id: \.offset) { _, segment in
                        block(segment, cell: cell)
                            .padding(1)
                            .frame(width: cell * CGFloat(segment.count), height: row)
                    }
                }
            }
        }
        .font(.system(size: max(mono * 0.86, Theme.minimumSize)).monospacedDigit())
        .foregroundStyle(Theme.secondary)
    }

    @ViewBuilder private func block(_ segment: StructLayout.Segment, cell: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        ZStack {
            if let field = segment.field {
                let tint = color(field)
                shape.fill(tint.opacity(0.2))
                ticks(segment.count, cell: cell).stroke(tint.opacity(0.7), lineWidth: 1)
                shape.strokeBorder(tint.opacity(0.7))
                label {
                    Text(field.name)
                    Text(field.name.prefix(1))
                }
                .font(.system(size: mono, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.text)
            } else {
                Hatch(gap: mono * 0.55).stroke(Theme.tertiary.opacity(0.45), lineWidth: 1).clipShape(shape)
                shape.strokeBorder(Theme.tertiary.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                label {
                    Text(lang.many(segment.count, "byte of padding", "bytes of padding", "de preenchimento", "de preenchimento"))
                    Text("\(segment.count)")
                }
                .font(.system(size: max(mono * 0.92, Theme.minimumSize)))
                .foregroundStyle(Theme.text)
                .background(Theme.panel, in: .capsule)
            }
        }
    }

    /// The first text that fits in the block.
    private func label(@ViewBuilder _ options: () -> some View) -> some View {
        ViewThatFits(in: .horizontal, content: options)
            .lineLimit(1)
            .padding(.horizontal, 5)
    }

    /// Where one byte ends and the next begins, at the edges of the block: the name stays clear in
    /// the middle.
    private func ticks(_ count: Int, cell: CGFloat) -> Path {
        let height = row - 2, tick = row * 0.16
        return Path { path in
            for i in 1..<max(count, 1) {
                let x = CGFloat(i) * cell - 1
                for (from, to) in [(0, tick), (height - tick, height)] {
                    path.move(to: CGPoint(x: x, y: from))
                    path.addLine(to: CGPoint(x: x, y: to))
                }
            }
        }
    }

    // MARK: Legend

    private func legend(_ layout: StructLayout) -> some View {
        FlowLayout(spacing: 12) {
            ForEach(layout.fields, id: \.name) { field in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 3).fill(color(field).opacity(0.3))
                        .strokeBorder(color(field))
                        .frame(width: mono * 0.85, height: mono * 0.85)
                    Text(field.name).foregroundStyle(Theme.text)
                    Text(field.type).foregroundStyle(Theme.secondary)
                }
            }
        }
        .font(.system(size: max(mono * 0.95, Theme.minimumSize)))
    }

    /// The color belongs to the field's name: the same field has the same color in both orders.
    private func color(_ field: StructLayout.Field) -> Color {
        let palette = [TokenPalette.identifier, TokenPalette.number, TokenPalette.string, TokenPalette.keyword, TokenPalette.type, TokenPalette.op]
        var names: [String] = []
        for name in structs.flatMap(\.fields).map(\.name) where !names.contains(name) { names.append(name) }
        return palette[(names.firstIndex(of: field.name) ?? 0) % palette.count]
    }

    private func spoken(_ layout: StructLayout) -> String {
        let segments = layout.words.joined().map { segment in
            if let field = segment.field {
                lang.t("\(field.name), \(field.type), at byte \(field.offset)", "\(field.name), \(field.type), no byte \(field.offset)")
            } else {
                lang.many(segment.count, "byte of padding", "bytes of padding", "byte de preenchimento", "bytes de preenchimento")
            }
        }
        return "\(layout.name), \(lang.many(layout.size, "byte", "bytes", "byte", "bytes")): " + segments.joined(separator: "; ")
    }
}

/// Diagonal strokes: bytes nobody uses.
private struct Hatch: Shape {
    let gap: CGFloat

    func path(in rect: CGRect) -> Path {
        Path { path in
            for x in stride(from: rect.minX - rect.height, to: rect.maxX, by: gap) {
                path.move(to: CGPoint(x: x, y: rect.maxY))
                path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            }
        }
    }
}
