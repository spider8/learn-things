import SwiftUI

/// Uma região de um espaço contínuo: uma página, um arquivo, um cabeçalho, um intervalo de tempo.
package struct Region: Identifiable {
    package let id: String
    let title: String
    let detail: String?
    let range: String?
    let weight: CGFloat
    let tint: Color?
    let empty: Bool

    /// - range: onde ela começa ou vai, como `0–47`. - weight: a parte da largura, já ajustada para
    /// caber o texto; a figura diz quando não está em escala. - empty: tracejada, um espaço livre.
    package init(_ title: String, detail: String? = nil, range: String? = nil, weight: CGFloat = 1, tint: Color? = nil, empty: Bool = false) {
        id = title + (range ?? "")
        self.title = title
        self.detail = detail
        self.range = range
        self.weight = weight
        self.tint = tint
        self.empty = empty
    }
}

/// Regiões lado a lado, na proporção dos pesos; quando a mais apertada não cabe, uma sobre a outra.
package struct RegionBar: View {
    let regions: [Region]
    let minimum: CGFloat
    @Environment(\.textScale) private var scale
    @State private var width: CGFloat = 0

    /// - minimum: a menor largura em que o texto de uma região ainda se lê.
    package init(_ regions: [Region], minimum: CGFloat = 92) {
        self.regions = regions
        self.minimum = minimum
    }

    package var body: some View {
        let total = regions.reduce(0) { $0 + $1.weight }
        let narrowest = regions.map(\.weight).min() ?? 1
        let gaps = CGFloat(regions.count - 1) * 3
        let across = (width - gaps) * narrowest / max(total, 1) >= minimum * scale.figureScale
        VStack(spacing: 0) {
            Color.clear.frame(height: 0).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            if across {
                HStack(spacing: 3) {
                    ForEach(regions) { box($0).frame(width: (width - gaps) * $0.weight / total) }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(spacing: 3) { ForEach(regions) { box($0) } }
            }
        }
    }

    private func box(_ region: Region) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let tint = region.tint ?? Theme.tertiary
        return VStack(alignment: .leading, spacing: 3) {
            if let range = region.range {
                Text(range)
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .foregroundStyle(region.tint ?? Theme.secondary)
            }
            FigureTitle(region.title)
            if let detail = region.detail { FigureNote(detail) }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(tint.opacity(region.empty ? 0 : 0.14), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: region.empty ? [4, 3] : [])))
        .accessibilityElement(children: .combine)
    }
}
