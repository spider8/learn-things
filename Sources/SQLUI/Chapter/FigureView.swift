import AppKit
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// Figura estática do guia: o SVG desenhado pelo NSImage, preservando legibilidade mínima
/// mesmo na janela estreita (com rolagem horizontal e pista visual) e opção de ampliar.
struct FigureView: View {
    let svg: String
    var number: Int?
    var title: String?
    var caption: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var containerWidth: CGFloat = 0
    @State private var zoomed = false

    var body: some View {
        let image = FigureImage.image(svg, scheme: scheme)
        TitledCard {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                LabelText(number.map { lang.t("Figure \($0)", "Figura \($0)") } ?? lang.t("Figure", "Figura"))
                if let title {
                    Text(title)
                        .font(Theme.cardTitle(scale))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 10)
                }
                Spacer(minLength: 8)
                if image != nil {
                    Button { zoomed = true } label: {
                        Label(lang.t("Zoom", "Ampliar"), systemImage: "arrow.up.left.and.arrow.down.right")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help(lang.t("View figure at full size", "Ver a figura em tamanho completo"))
                }
            }
        } content: {
            VStack(alignment: .leading, spacing: 14) {
                if let image {
                    figureGraphic(image)
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { containerWidth = $0 }
                } else {
                    Text(lang.t("Could not render this figure.", "Não foi possível desenhar esta figura."))
                        .font(Theme.scaled(12, scale: scale))
                        .foregroundStyle(Theme.secondary)
                }
                if let caption, !caption.isEmpty {
                    GuideText(blocks: BlockCache.rich(caption), size: 12, color: Theme.secondary, design: .default)
                        .frame(maxWidth: Theme.measure * scale, alignment: .leading)
                }
            }
        }
        .sheet(isPresented: $zoomed) {
            if let image {
                FigureZoomSheet(
                    image: image,
                    label: number.map { lang.t("Figure \($0)", "Figura \($0)") } ?? lang.t("Figure", "Figura"),
                    title: title,
                    caption: caption
                )
            }
        }
    }

    @ViewBuilder
    private func figureGraphic(_ image: NSImage) -> some View {
        // Os SVGs usam texto de ~12–13 pt; manter >= 0,78× evita cair abaixo do mínimo de 10 pt.
        let naturalWidth = image.size.width * min(scale, 1.4)
        let minReadableWidth = image.size.width * 0.78 * min(scale, 1.25)
        if containerWidth > 0, containerWidth < minReadableWidth {
            ScrollView(.horizontal) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(image.size, contentMode: .fit)
                    .frame(width: minReadableWidth)
                    .accessibilityLabel(title ?? lang.t("Figure", "Figura"))
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .horizontalScrollCue()
        } else {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(image.size, contentMode: .fit)
                .frame(maxWidth: naturalWidth)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(title ?? lang.t("Figure", "Figura"))
        }
    }
}

private struct FigureZoomSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let image: NSImage
    let label: String
    let title: String?
    let caption: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                LabelText(label)
                if let title {
                    Text(title)
                        .font(Theme.cardTitle(scale))
                        .foregroundStyle(Theme.text)
                }
                Spacer()
                Button(lang.t("Close", "Fechar")) { dismiss() }
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)
            }
            Divider().overlay(Theme.hairline)
            ScrollView([.horizontal, .vertical]) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(image.size, contentMode: .fit)
                    .frame(width: image.size.width * max(1, min(scale, 1.4)))
                    .padding(8)
            }
            .defaultScrollAnchor(.topLeading)
            if let caption, !caption.isEmpty {
                GuideText(blocks: BlockCache.rich(caption), size: 12, color: Theme.secondary, design: .default)
            }
        }
        .padding(20)
        .frame(
            minWidth: 720,
            idealWidth: max(720, min(image.size.width + 64, 1080)),
            minHeight: 420,
            idealHeight: max(420, min(image.size.height + 160, 720))
        )
    }
}

/// Os SVG do guia e do diagrama da loja, desenhados pelo NSImage. O extrator grava as figuras
/// com as cores do tema escuro; na aparência clara cada cor dá lugar ao seu par.
@MainActor
enum FigureImage {
    private struct Key: Hashable {
        let svg: String
        let light: Bool
    }

    private static var images: [Key: NSImage?] = [:]

    /// Fundo, texto, linhas e os quatro pares de destaque (azul, laranja, verde, vermelho) do
    /// `tools/sql/extract.mjs`, na ordem escuro → claro.
    private static let lightPalette: [(dark: String, light: String)] = [
        ("#1B1E22", "#FFFFFF"), ("#E2E8EE", "#1D1D1F"), ("#C3CCD5", "#3C4654"), ("#8E9AA7", "#5B6675"),
        ("#3A4652", "#B4BEC9"), ("#6DB3E4", "#1F6FB5"), ("#163044", "#DCEBF8"), ("#E2A65A", "#9A5800"),
        ("#33261A", "#FBEBD3"), ("#66C18C", "#1A7A43"), ("#15301F", "#DDF2E5"), ("#EF7F7F", "#C4302B"),
        ("#3A1C1E", "#FBE1E0"),
    ]

    static func image(_ svg: String, scheme: ColorScheme) -> NSImage? {
        let key = Key(svg: svg, light: scheme == .light)
        if let hit = images[key] { return hit }
        let source = key.light ? lightPalette.reduce(svg) { $0.replacingOccurrences(of: $1.dark, with: $1.light) } : svg
        let image = NSImage(data: Data(source.utf8))
        images[key] = image
        return image
    }
}
