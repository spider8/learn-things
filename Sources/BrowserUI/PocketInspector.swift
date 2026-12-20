import LearnCore
import LearnUI
import SwiftUI

/// O painel do Navegador de bolso: o que o motor fez com a página aberta, etapa por etapa. Os
/// tokens, a árvore, o estilo do elemento escolhido, as caixas e as linhas; em cima, o que difere
/// do WebKit.
struct PocketInspector: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        @Bindable var lab = lab
        VStack(alignment: .leading, spacing: 0) {
            Picker(lang.t("Stage", "Etapa"), selection: $lab.tab) {
                ForEach(PocketLab.Tab.allCases, id: \.self) { tab in
                    Text(tab.title(lang)).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let state = lab.state {
                        if let diffs = state.diffs, !diffs.isEmpty { Differences(diffs: diffs) }
                        content(state)
                    } else {
                        hint(lang.t("The page is loading.", "A página está carregando."))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
        }
    }

    @ViewBuilder private func content(_ state: PageState) -> some View {
        switch lab.tab {
        case .tokens:
            section(lang.t("\(state.tokens.count) tokens", "\(state.tokens.count) tokens"), state.tokens)
        case .dom:
            section(lang.t("The tree", "A árvore"), state.dom)
        case .style:
            if let selected = state.selected {
                StyleSection(selected: selected)
            } else {
                hint(lang.t("Click an element on either side to see the rules that match it, what the cascade kept and its computed style.",
                            "Clique num elemento de qualquer lado para ver as regras que casam com ele, o que a cascata guardou e o estilo computado."))
            }
        case .boxes:
            section(lang.t("Boxes, with x, y, width × height", "Caixas, com x, y, largura × altura"), state.boxes)
        case .lines:
            if state.lines.isEmpty {
                hint(lang.t("No block holds text.", "Nenhum bloco tem texto."))
            }
            ForEach(Array(state.lines.enumerated()), id: \.offset) { _, block in
                section(block.block, block.lines)
            }
        }
    }

    private func hint(_ text: String) -> some View {
        Text(text)
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func section(_ title: String, _ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            LabelText(title)
            CodeLines(lines: lines)
        }
    }
}

extension PocketLab.Tab {
    func title(_ language: AppLanguage) -> String {
        switch self {
        case .tokens: language.t("Tokens", "Tokens")
        case .dom: language.t("DOM", "DOM")
        case .style: language.t("Style", "Estilo")
        case .boxes: language.t("Boxes", "Caixas")
        case .lines: language.t("Lines", "Linhas")
        }
    }
}

/// Linhas de código, uma por linha, sem quebrar: a árvore e as caixas dependem do recuo.
private struct CodeLines: View {
    @Environment(\.textScale) private var scale
    let lines: [String]

    var body: some View {
        ScrollView(.horizontal) {
            LazyVStack(alignment: .leading, spacing: 2) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(line.isEmpty ? " " : line)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
            .foregroundStyle(Theme.text)
            .textSelection(.enabled)
            .padding(10)
        }
        .scrollIndicators(.automatic)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }
}

/// O que o juiz achou de diferente entre o motor e o WebKit nesta página.
private struct Differences: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let diffs: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LabelText(diffs.count == 1 ? lang.t("1 difference from WebKit", "1 diferença do WebKit")
                                       : lang.t("\(diffs.count) differences from WebKit", "\(diffs.count) diferenças do WebKit"))
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(diffs.prefix(40).enumerated()), id: \.offset) { _, diff in
                    Text(diff).fixedSize(horizontal: false, vertical: true)
                }
                if diffs.count > 40 {
                    Text(lang.t("and \(diffs.count - 40) more", "e mais \(diffs.count - 40)")).foregroundStyle(Theme.secondary)
                }
            }
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
            .foregroundStyle(Theme.text)
            .textSelection(.enabled)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.warn.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        }
    }
}

/// O elemento escolhido: as regras que casam com ele, na ordem da cascata, o valor declarado de
/// cada propriedade e o estilo computado.
private struct StyleSection: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let selected: PageState.Selected

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(selected.label)
                .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, design: .monospaced).weight(.semibold))
                .foregroundStyle(Theme.text)
                .textSelection(.enabled)
            VStack(alignment: .leading, spacing: 8) {
                LabelText(lang.t("Rules that match", "Regras que casam"))
                ForEach(Array(selected.rules.enumerated()), id: \.offset) { _, rule in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(rule.selector).fontWeight(.semibold)
                            Spacer(minLength: 8)
                            Text(origin(rule)).foregroundStyle(Theme.secondary)
                        }
                        ForEach(Array(rule.declarations.enumerated()), id: \.offset) { _, declaration in
                            Text("  " + declaration)
                        }
                    }
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .textSelection(.enabled)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
                }
                Text(lang.t("Lower in the list wins a tie: the cascade sorts by origin, then specificity, then order.",
                            "Mais abaixo na lista vence o empate: a cascata ordena por origem, depois especificidade, depois ordem."))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 8) {
                LabelText(lang.t("Declared values", "Valores declarados"))
                CodeLines(lines: selected.declared.isEmpty ? [lang.t("(none)", "(nenhum)")] : selected.declared)
            }
            VStack(alignment: .leading, spacing: 8) {
                LabelText(lang.t("Computed style", "Estilo computado"))
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 3) {
                    ForEach(Array(selected.computed.enumerated()), id: \.offset) { _, pair in
                        GridRow {
                            Text(pair.first ?? "").foregroundStyle(Theme.secondary)
                            Text(pair.last ?? "").foregroundStyle(Theme.text)
                        }
                    }
                }
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                .textSelection(.enabled)
            }
        }
    }

    private func origin(_ rule: PageState.Rule) -> String {
        let name = switch rule.origin {
        case "agent": lang.t("browser", "navegador")
        case "inline": lang.t("attribute", "atributo")
        default: lang.t("author", "autor")
        }
        return rule.specificity.isEmpty ? name : "\(name) · \(rule.specificity)"
    }
}
