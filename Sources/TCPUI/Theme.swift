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
    static let track = Color.adaptive(dark: 0x232325, light: 0xE3E3E8, darkHC: 0x101012, lightHC: 0xC7C7CC)
    static let screenTitle = Font.title.bold()
}

/// O palco da rede: azul-noite com grade, como no protótipo.
enum Stage {
    static let background = Color(hex: 0x131A36)
    static let border = Color(hex: 0x27356A)
    static let grid = Color.white.opacity(0.035)
    static let node = Color(hex: 0x0E1430)
    static let nodeBorder = Color(hex: 0x3B4A86)
    static let wire = Color(hex: 0x3B4A86)
    static let text = Color(hex: 0xEEF1FB)
    static let muted = Color(hex: 0x93A3D6)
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
                VStack(alignment: .trailing, spacing: 8) {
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
            Text(title).font(Theme.screenTitle).fixedSize().hidden()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { titleWidth = $0 }
        }
    }

    private func titles(lines: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Theme.screenTitle).foregroundStyle(Theme.text).lineLimit(1)
            Text(subtitle)
                .font(.body)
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

/// Um desenho com medidas fixas (o palco da rede, os gráficos do Emissor) numa coluna mais
/// estreita que `minWidth`: é desenhado nessa largura e encolhido por inteiro, em vez de cortado.
struct ShrinkToFit<Content: View>: View {
    let minWidth: CGFloat
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { geo in
            let scale = min(1, geo.size.width / minWidth)
            content
                .frame(width: geo.size.width / scale, height: geo.size.height / scale)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
    }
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
    let text: String
    var color: Color = Theme.secondary
    var symbol: String?

    var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.caption.bold()) }
            Text(text)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .frame(height: 20)
        .background(color.opacity(0.16), in: .capsule)
    }
}

/// Tela ou painel sem conteúdo ainda: símbolo, uma linha de título e até três de explicação.
struct EmptyState: View {
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 28))
                .foregroundStyle(Theme.tertiary)
                .padding(.bottom, 6)
                .accessibilityHidden(true)
            Text(title).font(.body.weight(.semibold)).foregroundStyle(Theme.text)
            Text(text)
                .font(.callout)
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .frame(maxWidth: 300)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// O Markdown do TCP: o código das leituras sai sem realce, numa caixa da largura do texto.
extension MarkdownText {
    init(text: String, size: CGFloat = 14, color: Color = Theme.prose, design: Font.Design = .default, leading: CGFloat = 0.25) {
        self.init(text: text, size: size, color: color, design: design, leading: leading) { _, body, size in
            ScrollView(.horizontal, showsIndicators: false) {
                Text(body)
                    .font(.system(size: max(size * 0.76, Theme.minimumSize + 1), design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .lineSpacing(3)
                    .fixedSize()
                    .padding(12)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Theme.hairline))
        }
    }
}
