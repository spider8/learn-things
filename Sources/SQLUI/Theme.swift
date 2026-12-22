import AppKit
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// O que o tema do SQL tem de seu; o comum está no `Theme` do LearnUI.
extension Theme {
    /// Tinta dos botões principais: acompanha a cor de destaque do sistema.
    static let accent = Color.accentColor
    /// Caixas dentro de um cartão (editor, resultado, plano): mesmo fundo do editor do app.
    static let well = Theme.panel
    /// Trilho opaco de barras e marcadores, por baixo da parte preenchida.
    static let track = Theme.progressTrack
    static let hover = Color(nsColor: .veil(0.06, highContrast: 0.12))
    /// Linhas alternadas das tabelas de resultado.
    static let stripe = Color(nsColor: .veil(0.03, highContrast: 0.06))

    static func subheading(_ scale: CGFloat) -> Font { Theme.scaled(16, scale: scale, weight: .semibold) }
    /// Título das telas de trabalho (exercício, laboratórios), mais denso que o de página.
    static let screenTitle = Font.system(size: 22, weight: .bold)
    static func screenTitle(_ scale: CGFloat) -> Font { Theme.scaled(22, scale: scale, maxFactor: 1.45, weight: .bold) }

    /// Corpo do texto corrido dos capítulos, em serifa, e a entrelinha em fração do corpo.
    static let readingSize: CGFloat = 17
    static let readingLeading: CGFloat = 0.42
    /// O texto dos guias: blocos a 1,0 do corpo, `<b>` em semibold, o marcador na serifa do texto.
    static let richText = RichTextStyle(paragraphGap: 1.0, leading: readingLeading, itemGap: 0.4, bold: .semibold, sizedBullet: true)
}

extension View {
    /// Caixa dentro de um cartão: o editor, um resultado, um plano.
    func well(padding: CGFloat = 10) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: Theme.innerRadius, fill: Theme.well)
    }

    /// Para texto corrido dentro de um `wideBlock`: ele quebra, então não é ele que alarga o
    /// cartão. Só a grade, o código e o desenho pedem largura.
    func asksNoWidth() -> some View {
        frame(idealWidth: Theme.measure, maxWidth: .infinity, alignment: .leading)
    }

    /// Moldura de um editor dentro de um cartão: recorte e fio, no raio das caixas internas.
    func editorFrame() -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return clipShape(shape).overlay(shape.strokeBorder(Theme.hairline))
    }

    /// Faixa tingida dentro do conteúdo (dica, aviso, veredito): a cor em véu e um fio dela.
    func tinted(_ color: Color, radius: CGFloat = Theme.innerRadius) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(color.opacity(0.1), in: shape).overlay(shape.strokeBorder(color.opacity(0.3)))
    }
}

/// Superfície de conteúdo (exemplo, exercício, resultado). No Liquid Glass o vidro fica para a
/// camada de controles; o conteúdo usa superfícies discretas, com cantos concêntricos.
struct Card<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
    }
}

/// Embaixo de uma tabela ou figura mais larga que a coluna: só o degradê da borda não avisa que há
/// conteúdo escondido à direita.
struct ScrollSidewaysNote: View {
    @Environment(\.textScale) private var scale
    let text: String

    var body: some View {
        Label(text, systemImage: "arrow.right")
            .font(Theme.scaled(11, scale: scale))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Cartão com uma faixa de título separada do corpo por um fio: exemplo, exercício, pergunta,
/// laboratório e figura.
struct TitledCard<Header: View, Content: View>: View {
    @ViewBuilder let header: Header
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .asksNoWidth()
                .padding(.horizontal, 16)
                .frame(minHeight: 42)
            Divider().overlay(Theme.hairline)
            content
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Enquanto o cartão cresce com animação, o conteúdo novo já tem o tamanho final: sem o
        // recorte, o resultado aparece um instante fora do fundo.
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .card()
    }
}

/// Pílula de estado ("desfeito ao final", "Resolvido"). Fica no conteúdo, então leva um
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
        .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold))
        .monospacedDigit()
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .frame(minHeight: 20)
        .background(color.opacity(0.12), in: .capsule)
    }
}

/// Título e subtítulo das telas de trabalho, com um controle opcional à direita.
struct ScreenHeader<Trailing: View>: View {
    @Environment(\.textScale) private var scale
    let title: String
    let subtitle: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(Theme.screenTitle(scale))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(3)
                    .help(subtitle)
            }
            Spacer(minLength: 0)
            trailing
        }
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(title: String, subtitle: String) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// Estado vazio de um painel: símbolo, título, uma frase e, se houver, um botão pequeno.
struct EmptyState<Action: View>: View {
    @Environment(\.textScale) private var scale
    let symbol: String
    let title: String
    let message: String
    @ViewBuilder var action: Action

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(Theme.scaled(22, scale: scale, maxFactor: 1.3))
                .foregroundStyle(Theme.secondary)
                .padding(.bottom, 4)
                .accessibilityHidden(true)
            Text(title)
                .font(Theme.scaled(13, scale: scale, weight: .semibold))
                .foregroundStyle(Theme.text)
            Text(message)
                .font(Theme.scaled(12, scale: scale))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .frame(maxWidth: 320 * min(scale, 1.4))
            action.controlSize(.small).padding(.top, 6)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension EmptyState where Action == EmptyView {
    init(symbol: String, title: String, message: String) {
        self.init(symbol: symbol, title: title, message: message) { EmptyView() }
    }
}

/// O lugar dos resultados nos laboratórios enquanto o PostgreSQL sobe, ou quando não subiu.
struct DatabaseWaitingState: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let db: DatabaseService

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "cylinder.split.1x2")
                .font(Theme.scaled(22, scale: scale, maxFactor: 1.3))
                .foregroundStyle(Theme.secondary)
                .accessibilityHidden(true)
            Text(db.hasFailed ? lang.t("Database unavailable", "Banco indisponível") : lang.t("Preparing the database", "Preparando o banco"))
                .font(Theme.scaled(13, scale: scale, weight: .semibold))
                .foregroundStyle(Theme.text)
            Text(db.hasFailed ? db.notReadyText : db.statusText)
                .multilineTextAlignment(.center)
                .font(Theme.scaled(12, scale: scale))
                .foregroundStyle(Theme.secondary)
                .monospacedDigit()
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 120)
    }
}

/// Dispõe itens em linhas, quebrando quando a largura disponível acaba.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for i in row.indices {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = [Row()]
        for i in subviews.indices {
            let size = subviews[i].sizeThatFits(.unspecified)
            let extra = rows[rows.count - 1].indices.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + extra > width, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            let gap: CGFloat = rows[rows.count - 1].indices.isEmpty ? 0 : spacing
            rows[rows.count - 1].indices.append(i)
            rows[rows.count - 1].width += size.width + gap
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows
    }
}

/// Mede o conteúdo pelo que ele ocupa em até `limit`, para o caminho na barra nunca empurrar
/// os botões de ação para o menu de sobra (»).
struct CappedWidthLayout: Layout {
    let limit: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(ProposedViewSize(width: limit, height: proposal.height)) ?? .zero
        return CGSize(width: min(size.width, limit), height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
                              proposal: ProposedViewSize(width: limit, height: bounds.height))
    }
}

/// Número em pt-BR: 4.112, 0,94.
enum Numbers {
    static func integer(_ n: Int, language: AppLanguage = .en) -> String {
        n.formatted(.number.locale(language.locale))
    }

    static func ms(_ value: Double, language: AppLanguage = .en) -> String {
        let digits = value < 10 ? 2 : (value < 100 ? 1 : 0)
        return value.formatted(.number.precision(.fractionLength(digits)).locale(language.locale)) + " ms"
    }
}

