import AppKit
import LearnCore
import LearnUI
import SwiftUI
import TCPCore

/// O que o tema do TCP tem de seu; o comum está no `Theme` do LearnUI.
extension Theme {
    /// Tinta dos botões principais: a cor de destaque escolhida nos Ajustes do Sistema.
    static let accent = Color.accentColor
    /// A marca da rede de bolso no topo da barra lateral.
    static let brand = CourseID.tcp.color
    static let panelRaised = Color.adaptive(dark: 0x2A2A2D, light: 0xF2F2F7)
    /// Trilho opaco de barras e medidores, por baixo da parte preenchida.
    static let track = Theme.progressTrack
    static let screenTitle = Font.title.bold()
    static func screenTitle(_ scale: CGFloat) -> Font {
        Theme.scaled(22, scale: scale, maxFactor: 1.45, weight: .bold)
    }
}

/// O palco da rede: azul-noite compartilhado com grade.
enum Stage {
    static let background = Theme.stageBackground
    static let border = Theme.stageBorder
    static let grid = Color.white.opacity(0.04)
    static let node = Color(hex: 0x18233E)
    static let nodeBorder = Color(hex: 0x5D74B8)
    static let wire = Theme.stageWire
    static let text = Color(hex: 0xEEF1FB)
    static let muted = Theme.stageMuted
    static let address = Color(hex: 0xC3CBE6)
}

/// Uma cor por família de quadro, a mesma na rede, na lista e no inspector.
enum SegmentPalette {
    static func color(_ tag: FrameTag) -> Color {
        switch tag {
        case .arp: TokenPalette.keyword
        case .syn: TokenPalette.number
        case .ack: TokenPalette.type
        case .data: TokenPalette.identifier
        case .fin: TokenPalette.op
        case .rst: Theme.fail
        }
    }

    static let lost = Theme.fail
    static let retransmit = Color.adaptive(dark: 0xF5B964, light: 0x9A5800)
}

/// Título e subtítulo das telas de trabalho, com um controle opcional à direita.
struct ScreenHeader<Trailing: View>: View {
    @Environment(\.textScale) private var scale
    let title: String
    let subtitle: String
    /// Abaixo desta largura o título e os controles não cabem lado a lado.
    var stacksBelow: CGFloat = 0
    @ViewBuilder var trailing: Trailing

    @State private var width = CGFloat.infinity
    @State private var titleWidth: CGFloat = 0
    /// Medida com os controles ao lado do título; empilhados eles ficam menores.
    @State private var trailingWidth: CGFloat = 0

    // A escolha sai da largura medida, e não de um ViewThatFits: numa tela que não rola ele mede a
    // altura mínima com uma variante e desenha a outra, e a tela passa do tamanho da janela.
    // Além de `stacksBelow`, empilha quando o título inteiro e os controles não cabem lado a
    // lado: o título em inglês é mais longo, e com a barra lateral mais larga ele era cortado.
    var body: some View {
        let stacked = width < max(stacksBelow, titleWidth + 16 + trailingWidth)
        Group {
            if stacked {
                VStack(alignment: .leading, spacing: 8) {
                    titles(lines: 2).frame(maxWidth: .infinity, alignment: .leading)
                    trailing.environment(\.headerIsStacked, true)
                }
            } else {
                // Um espaço só entre título e controles: é o 16 da conta de `stacked`.
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    titles(lines: 3).frame(maxWidth: .infinity, alignment: .leading)
                    trailing
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { trailingWidth = $0 }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background(alignment: .leading) {
            Text(title).font(Theme.screenTitle(scale)).fixedSize().hidden()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { titleWidth = $0 }
        }
    }

    private func titles(lines: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Theme.screenTitle(scale)).foregroundStyle(Theme.text).lineLimit(1)
            Text(subtitle)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .lineLimit(lines)
                .help(subtitle)
        }
    }
}

extension EnvironmentValues {
    /// Os controles do cabeçalho estão embaixo do título, numa coluna estreita, e ficam pequenos
    /// para a tela caber na altura mínima da janela.
    @Entry var headerIsStacked = false
}

extension View {
    /// O palco azul-noite da rede. Fica escuro nas duas aparências, e o que está dentro dele
    /// resolve as cores do tema como no modo escuro.
    func stage(radius: CGFloat = Theme.cardRadius) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return environment(\.colorScheme, .dark)
            .background { StageBackground() }
            .clipShape(shape)
            .overlay(shape.strokeBorder(Stage.border))
    }
}

struct StageBackground: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Stage.background))
            var grid = Path()
            for x in stride(from: 0, through: size.width, by: 24) {
                grid.move(to: CGPoint(x: x, y: 0))
                grid.addLine(to: CGPoint(x: x, y: size.height))
            }
            for y in stride(from: 0, through: size.height, by: 24) {
                grid.move(to: CGPoint(x: 0, y: y))
                grid.addLine(to: CGPoint(x: size.width, y: y))
            }
            ctx.stroke(grid, with: .color(Stage.grid), lineWidth: 1)
        }
    }
}

/// Localized number and duration formatting.
enum Numbers {
    static func integer(_ n: Int, language: AppLanguage = .en) -> String {
        n.formatted(.number.locale(language.locale))
    }

    static func ms(_ n: Int, language: AppLanguage = .en) -> String {
        integer(n, language: language) + " ms"
    }

    /// Seconds for long durations, milliseconds for short ones.
    static func duration(_ ms: Int, language: AppLanguage = .en) -> String {
        ms >= 1000 ? Challenge.seconds(ms, language: language) : self.ms(ms, language: language)
    }

    /// Retransmission timer: "—" without a timer, "stopped"/"parado", or time remaining.
    static func timer(_ timer: RetransmissionTimer?, at clock: Int, language: AppLanguage = .en) -> String {
        guard let timer else { return "—" }
        return timer.remaining(at: clock).map { ms($0, language: language) } ?? language.t("stopped", "parado")
    }
}

/// Pílula de estado ("Resolvido", "3 de 13 testes"). Fica no conteúdo, então leva um
/// preenchimento tingido, e não vidro: o vidro é da camada dos controles.
struct Pill: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color: Color = Theme.secondary
    var symbol: String?

    var body: some View {
        HStack(spacing: 5) {
            if let symbol {
                Image(systemName: symbol)
                    .font(Theme.scaled(10, scale: scale, maxFactor: 1.35, weight: .bold))
            }
            Text(text)
        }
        .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold).monospacedDigit())
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .frame(minHeight: 20)
        .background(color.opacity(0.12), in: .capsule)
        .overlay(Capsule().strokeBorder(color.opacity(0.22), lineWidth: 0.75))
    }
}

/// Tela ou painel sem conteúdo ainda: símbolo, uma linha de título e até três de explicação.
struct EmptyState: View {
    @Environment(\.textScale) private var scale
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 24))
                .foregroundStyle(Theme.tertiary)
                .padding(.bottom, 4)
                .accessibilityHidden(true)
            Text(title)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
                .foregroundStyle(Theme.text)
                .multilineTextAlignment(.center)
            Text(text)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .frame(maxWidth: 320)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// O Markdown do TCP: o código das leituras sai sem realce, numa caixa com rolagem horizontal clara.
extension MarkdownText {
    init(text: String, size: CGFloat = 14, color: Color = Theme.prose, design: Font.Design = .default, leading: CGFloat = 0.25) {
        self.init(text: text, size: size, color: color, design: design, leading: leading) { _, body, size in
            CodeBox(code: body, size: size)
        }
    }
}

/// O código do TCP, sem realce, numa caixa que só rola de lado, e só dá a pista disso, quando a
/// linha mais longa não cabe. A largura ideal é a do código, que o `wideBlock` usa. A palavra da
/// busca que abriu a leitura sai grifada nele também.
struct CodeBox: View {
    @Environment(\.searchHighlight) private var highlight
    @State private var overflows = false
    let code: String
    /// O corpo do texto em volta, já na escala.
    let size: CGFloat
    var padding: CGFloat = 12

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        ScrollView(.horizontal, showsIndicators: true) {
            Text(AttributedString(code).highlighting(highlight))
                .font(.system(size: max(size * 0.76, Theme.minimumSize + 1), design: .monospaced))
                .foregroundStyle(Theme.text)
                .lineSpacing(3)
                .textSelection(.enabled)
                .fixedSize()
                .padding(padding)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .onScrollGeometryChange(for: Bool.self) { $0.contentSize.width > $0.containerSize.width + 1 } action: { overflows = $1 }
        .horizontalScrollCue(width: overflows ? 18 : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fill, in: shape)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Theme.hairline))
    }
}
