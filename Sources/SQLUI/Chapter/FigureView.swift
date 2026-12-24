import AppKit
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// Figura estática do guia: o SVG desenhado pelo NSImage, que cresce com a janela e, na estreita,
/// para de encolher onde o texto ainda se lê e rola de lado.
struct FigureView: View {
    let svg: String
    var number: Int?
    var title: String?
    var caption: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    @State private var zoom: FigureZoom?

    var body: some View {
        let image = FigureImage.image(svg, scheme: scheme)
        TitledCard {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                FigureHeading(number: number, title: title)
                Spacer(minLength: 8)
                if image != nil {
                    Button {
                        zoom = FigureZoom(window: Self.windowSize ?? pane.size)
                    } label: {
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
                    FigureDrawing(image: image, title: title, maxHeight: maxHeight, upTo: Self.zoomLimit * scale,
                                  sidewaysNote: lang.t("The figure continues to the right: scroll sideways or click Zoom.", "A figura continua à direita: role para o lado ou clique em Ampliar."))
                } else {
                    Text(lang.t("Could not render this figure.", "Não foi possível desenhar esta figura."))
                        .font(Theme.scaled(12, scale: scale))
                        .foregroundStyle(Theme.secondary)
                }
                if let caption, !caption.isEmpty { FigureCaption(html: caption) }
            }
        }
        .frame(idealWidth: image.map(idealWidth), maxWidth: .infinity)
        .sheet(item: $zoom) { zoom in
            if let image {
                FigureZoomSheet(
                    image: image,
                    label: number.map { lang.t("Figure \($0)", "Figura \($0)") } ?? lang.t("Figure", "Figura"),
                    title: title,
                    caption: caption,
                    window: zoom.window
                )
            }
        }
    }

    private static let zoomLimit: CGFloat = 1.5

    /// A janela em foco pode não existir (o app atrás de outro) ou ser um painel: a folha abriria do
    /// tamanho da coluna, com a figura tão pequena quanto no capítulo.
    private static var windowSize: CGSize? {
        (NSApp.mainWindow ?? NSApp.orderedWindows.first(where: \.canBecomeMain))?.frame.size
    }

    private var maxHeight: CGFloat { pane.height(0.65, atLeast: 320) }

    /// O cartão cresce até onde o desenho cresce: além da altura que há, só sobraria fundo dos lados.
    private func idealWidth(_ image: NSImage) -> CGFloat {
        let limit = Self.zoomLimit * scale
        let zoom = DiagramFit.zoom(natural: image.size, in: CGSize(width: .infinity, height: maxHeight), upTo: limit)
        return image.size.width * zoom + 32
    }
}

/// "Figura 2" e o título, no alto do cartão de uma figura.
struct FigureHeading: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let number: Int?
    let title: String?

    var body: some View {
        LabelText(number.map { lang.t("Figure \($0)", "Figura \($0)") } ?? lang.t("Figure", "Figura"))
        if let title {
            HighlightedText(title)
                .font(Theme.cardTitle(scale))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 10)
        }
    }
}

struct FigureCaption: View {
    @Environment(\.textScale) private var scale
    let html: String

    var body: some View {
        GuideText(blocks: BlockCache.rich(html), size: 12, color: Theme.secondary, design: .default)
            .frame(maxWidth: Theme.measure * scale, alignment: .leading)
    }
}

/// A folha da figura aberta, com o tamanho que a janela tinha: depois de aberta, a janela em foco é
/// a própria folha.
private struct FigureZoom: Identifiable {
    let id = UUID()
    let window: CGSize
}

/// O desenho na maior escala que cabe. O texto dos SVG tem 12 ou 13 pt: a 0,78 ele fica perto dos
/// 10 pt, e a figura mais larga (900 pt) cabe na coluna da janela padrão.
private struct FigureDrawing: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let image: NSImage
    let title: String?
    var maxHeight: CGFloat = 0
    let upTo: CGFloat
    /// O aviso de quando o desenho rola de lado.
    var sidewaysNote: String?
    @State private var overflows = false

    var body: some View {
        let readable = 0.78 * min(scale, 1.25)
        let smallest = image.size.width * readable
        VStack(alignment: .leading, spacing: 8) {
            FitDiagram(natural: image.size, maxHeight: maxHeight, readable: readable, upTo: upTo) { _ in
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .accessibilityLabel(title ?? lang.t("Figure", "Figura"))
            }
            .onGeometryChange(for: Bool.self) { $0.size.width > 0 && smallest > $0.size.width + 1 } action: { overflows = $0 }
            if overflows, let sidewaysNote { ScrollSidewaysNote(text: sidewaysNote).asksNoWidth() }
        }
    }
}

/// A figura numa folha quase do tamanho da janela, para ver de perto o que no capítulo divide a
/// altura com o texto.
private struct FigureZoomSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let image: NSImage
    let label: String
    let title: String?
    let caption: String?
    let window: CGSize
    /// A altura do desenho e da legenda; a folha abre com uma estimativa até medi-los.
    @State private var contentHeight: CGFloat?

    /// Cabeçalho e margens em volta do que rola.
    private static let chrome: CGFloat = 100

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
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    FigureDrawing(image: image, title: title, upTo: 2.5)
                    if let caption, !caption.isEmpty { FigureCaption(html: caption) }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(20)
        .frame(width: size.width, height: size.height)
    }

    private var size: CGSize {
        let width = min(window.width * 0.94, image.size.width * 2 + 40)
        let content = contentHeight ?? (width - 40) * image.size.height / image.size.width + 60
        return CGSize(width: width, height: min(content + Self.chrome, window.height * 0.9))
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
