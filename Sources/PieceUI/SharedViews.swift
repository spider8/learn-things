import LearnCore
import LearnUI
import PieceCore
import SwiftUI

// As peças de tela que os cursos de peças dividem: o cartão de atalho da Visão geral e o
// cabeçalho das telas de trabalho.

package struct ShortcutCard: View {
    @Environment(\.textScale) private var scale
    @State private var hovering = false
    let course: CourseID
    let symbol: String
    let title: String
    let text: String
    let prominent: Bool
    let action: () -> Void

    package init(course: CourseID, symbol: String, title: String, text: String, prominent: Bool = false, action: @escaping () -> Void) {
        self.course = course
        self.symbol = symbol
        self.title = title
        self.text = text
        self.prominent = prominent
        self.action = action
    }

    package var body: some View {
        let accent = prominent ? course.accessibleColor : Theme.link
        let baseFill = prominent ? course.color.opacity(hovering ? 0.14 : 0.09) : (hovering ? Theme.selection : Theme.fill)
        let border = prominent ? course.color.opacity(hovering ? 0.48 : 0.30) : (hovering ? Theme.tertiary.opacity(0.35) : Theme.hairline)
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: symbol)
                    .font(Theme.scaled(18, scale: scale, maxFactor: 1.3, weight: .semibold))
                    .foregroundStyle(accent)
                    // O símbolo cresce com o texto, e a coluna dele também: um mais largo encostava no título.
                    .frame(width: 26 * min(scale, 1.3), alignment: .center)
                    .padding(.top, 1)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.text)
                    Text(text)
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(hovering ? accent : Theme.tertiary)
                    .padding(.top, 4)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: prominent ? 76 : 96, maxHeight: .infinity, alignment: .topLeading)
            .background(baseFill, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).strokeBorder(border))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .motionSafeAnimation(.easeOut(duration: 0.15), value: hovering)
    }
}

/// Título e subtítulo das telas de trabalho, com um controle opcional à direita.
package struct ScreenHeader<Trailing: View>: View {
    @Environment(\.textScale) private var scale
    let title: String
    let subtitle: String
    /// Os outros subtítulos que esta tela pode ter: a altura do maior fica guardada, e o que vem embaixo não anda.
    let reserving: [String]
    /// Abaixo desta largura o título e os controles não cabem lado a lado.
    var stacksBelow: CGFloat = 0
    @ViewBuilder var trailing: Trailing

    package init(title: String, subtitle: String, reserving: [String] = [], stacksBelow: CGFloat = 0, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.reserving = reserving
        self.stacksBelow = stacksBelow
        self.trailing = trailing()
    }

    @State private var width = CGFloat.infinity
    @State private var titleWidth: CGFloat = 0
    /// O subtítulo numa linha só.
    @State private var subtitleWidth: CGFloat = 0
    /// Medida com os controles ao lado do título; empilhados eles ficam menores.
    @State private var trailingWidth: CGFloat = 0

    // A escolha sai da largura medida, e não de um ViewThatFits: numa tela que não rola ele mede a
    // altura mínima com uma variante e desenha a outra, e a tela passa do tamanho da janela.
    // Além de `stacksBelow`, empilha quando o título inteiro e os controles não cabem lado a
    // lado: o título em inglês é mais longo, e com a barra lateral mais larga ele era cortado.
    // E quando o subtítulo não cabe em três linhas ao lado deles; a quebra entre palavras deixa
    // sobras no fim de cada linha, daí os 85%.
    package var body: some View {
        let beside = width - 16 - trailingWidth
        let stacked = width < stacksBelow || beside < titleWidth || beside * 3 * 0.85 < subtitleWidth
        Group {
            if stacked {
                VStack(alignment: .leading, spacing: 8) {
                    titles.frame(maxWidth: .infinity, alignment: .leading)
                    trailing.environment(\.headerIsStacked, true)
                }
            } else {
                // Um espaço só entre título e controles: é o 16 da conta de `stacked`.
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    titles.frame(maxWidth: .infinity, alignment: .leading)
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
            ZStack {
                Text(subtitle).fixedSize()
                ForEach(reserving, id: \.self) { Text($0).fixedSize() }
            }
            .font(subtitleFont)
            .hidden()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { subtitleWidth = $0 }
        }
    }

    private var subtitleFont: Font { Theme.scaled(13, scale: scale, maxFactor: 1.4) }

    private var titles: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Theme.screenTitle(scale)).foregroundStyle(Theme.text).lineLimit(1)
            ZStack(alignment: .topLeading) {
                ForEach(reserving, id: \.self) { Text($0).hidden().accessibilityHidden(true) }
                Text(subtitle).foregroundStyle(Theme.secondary).help(subtitle)
            }
            .font(subtitleFont)
            .lineLimit(3)
        }
    }
}

extension EnvironmentValues {
    /// Os controles do cabeçalho estão embaixo do título, numa coluna estreita, e ficam pequenos
    /// para a tela caber na altura mínima da janela.
    @Entry package var headerIsStacked = false
}

/// De quem é a peça que roda agora: do aluno, em construção ou a de referência.
package enum PieceStatus {
    case mine
    /// Do aluno também, mas o código do editor já não é o que passou: o laboratório segue com aquele.
    case mineEarlier
    case building, reference

    /// O laboratório roda a peça do aluno.
    package var isMine: Bool { self == .mine || self == .mineEarlier }
}

extension PieceCourse {
    package func status(_ checkpoint: Checkpoint) -> PieceStatus {
        let saved = progress.progress(checkpoint.id)
        // A que entra no laboratório: mexer na peça depois de resolvida não a tira de lá.
        if let passing = saved.passingCode { return (saved.code ?? checkpoint.starter) == passing ? .mine : .mineEarlier }
        if let code = saved.code, code != checkpoint.starter { return .building }
        return .reference
    }
}

package struct StatusBadge: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let status: PieceStatus

    package init(status: PieceStatus) { self.status = status }

    package var body: some View {
        let (text, color): (String, Color) = switch status {
        case .mine: (lang.t("yours", "sua"), Theme.pass)
        case .mineEarlier: (lang.t("yours, earlier", "sua, anterior"), Theme.pass)
        case .building: (lang.t("in progress", "em construção"), Theme.warn)
        case .reference: (lang.t("reference", "referência"), Theme.secondary)
        }
        Text(text)
            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.3, weight: .bold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .frame(minHeight: 18)
            .background(color.opacity(0.14), in: Capsule())
            .fixedSize()
    }
}
