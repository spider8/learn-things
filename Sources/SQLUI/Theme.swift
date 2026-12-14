import AppKit
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// O que o tema do SQL tem de seu; o comum está no `Theme` do LearnUI.
extension Theme {
    /// Tinta dos botões principais (`.buttonStyle(.glassProminent).tint(Theme.accent)`): o azul
    /// do ícone, escuro o bastante para o rótulo branco nas duas aparências.
    static let accent = Color(hex: 0x3567E0)
    /// Caixas dentro de um cartão (editor, resultado, plano): mais fundas que ele no escuro,
    /// papel branco no claro.
    static let well = Color.adaptive(dark: 0x1C1C1E, light: 0xFFFFFF, darkHC: 0x000000)
    /// Trilho opaco de barras e marcadores, por baixo da parte preenchida.
    static let track = Color.adaptive(dark: 0x38383B, light: 0xDCDCE1, darkHC: 0x4A4A4E, lightHC: 0xAEAEB2)
    static let hover = Color(nsColor: .veil(0.06, highContrast: 0.12))
    /// Linhas alternadas das tabelas de resultado.
    static let stripe = Color(nsColor: .veil(0.03, highContrast: 0.06))

    static func subheading(_ scale: CGFloat) -> Font { .system(size: 16 * scale, weight: .semibold) }
    /// Título das telas de trabalho (exercício, laboratórios), mais denso que o de página.
    static let screenTitle = Font.system(size: 22, weight: .bold)

    /// Corpo do texto corrido dos capítulos, em serifa, e a entrelinha em fração do corpo.
    static let readingSize: CGFloat = 17
    static let readingLeading: CGFloat = 0.38
    /// O texto dos guias: blocos a 0,9 do corpo, `<b>` em negrito, o marcador na serifa do texto.
    static let richText = RichTextStyle(paragraphGap: 0.9, leading: readingLeading, itemGap: 0.4, bold: .bold, sizedBullet: true)
    /// Largura da página, onde cartões, figuras e tabelas saem da coluna de leitura para os
    /// dois lados.
    static let pageWidth: CGFloat = 780
}

extension View {
    /// Caixa dentro de um cartão: o editor, um resultado, um plano.
    func well(padding: CGFloat = 10) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: Theme.innerRadius, fill: Theme.well)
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

/// Cartão com uma faixa de título separada do corpo por um fio: exemplo, exercício, pergunta,
/// laboratório e figura.
struct TitledCard<Header: View, Content: View>: View {
    @ViewBuilder let header: Header
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 16)
                .frame(minHeight: 42)
            Divider().overlay(Theme.hairline)
            content
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

/// Pílula de estado ("desfeito ao final", "Resolvido"). Fica no conteúdo, então leva um
/// preenchimento tingido, e não vidro: o vidro é da camada dos controles.
struct Pill: View {
    let text: String
    var color: Color = Theme.secondary
    var symbol: String?

    var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.system(size: 10, weight: .bold)) }
            Text(text)
        }
        .font(.subheadline.weight(.semibold))
        .monospacedDigit()
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .frame(height: 20)
        .background(color.opacity(0.16), in: .capsule)
    }
}

/// Título e subtítulo das telas de trabalho, com um controle opcional à direita.
struct ScreenHeader<Trailing: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(Theme.screenTitle).foregroundStyle(Theme.text)
                Text(subtitle)
                    .font(.system(size: 13))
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
    let symbol: String
    let title: String
    let message: String
    @ViewBuilder var action: Action

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 20))
                .foregroundStyle(Theme.secondary)
                .padding(.bottom, 4)
                .accessibilityHidden(true)
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.text)
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .frame(maxWidth: 320)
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

