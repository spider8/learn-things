import LearnCore
import LearnUI
import SwiftUI

/// The pocket browser's panel: what the engine did with the open page, stage by stage. The tokens,
/// the tree, the style of the chosen element, the boxes, and the lines; at the top, what differs
/// from WebKit.
struct PocketInspector: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    /// The choice came from a click in the tree: the row is already in view.
    @State private var pickedHere = false

    var body: some View {
        @Bindable var lab = lab
        VStack(alignment: .leading, spacing: 0) {
            // The five tabs don't fit in the narrow panel at normal size, and they widened the whole panel.
            ViewThatFits(in: .horizontal) {
                stages($lab.tab).pickerStyle(.segmented).figureControls(from: .regular, rebuilt: true)
                stages($lab.tab).pickerStyle(.segmented).figureControls(rebuilt: true)
                stages($lab.tab).pickerStyle(.menu)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if let state = lab.state {
                            if let diffs = state.diffs, !diffs.isEmpty { Differences(diffs: diffs, focus: state.focus) }
                            if state.isUnbuilt {
                                hint(lang.t("The engine stopped before it finished this page, so there is nothing to show here. The notice above the page says where it stopped.",
                                            "O motor parou antes de terminar esta página, e não há o que mostrar aqui. O aviso acima da página diz onde ele parou."))
                            } else {
                                content(state)
                            }
                        } else {
                            hint(lang.t("The page is loading.", "A página está carregando."))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .id(Self.top)
                }
                .scrollEdgeEffectStyle(.hard, for: .top)
                // Another page or another tab is another list: it starts from the top, or from the
                // chosen row.
                .onChange(of: [lab.state?.url ?? "", lab.tab.rawValue]) {
                    guard selectedRow == nil || lab.state?.focus != nil else { return }
                    Task { proxy.scrollTo(Self.top, anchor: .top) }
                }
                .onChange(of: selectedRow, initial: true) { _, row in
                    defer { pickedHere = false }
                    guard !pickedHere else { return }
                    // A difference chosen is read in the list at the top: scrolling to the tree
                    // would hide it.
                    guard let row, lab.state?.focus == nil else { return }
                    // The tab that just opened only has its rows after this update.
                    Task { proxy.scrollTo(row, anchor: .center) }
                }
            }
        }
    }

    private static let top = "top"

    private func pick(_ path: String?, _ current: String?) {
        guard let path else { return }
        pickedHere = path != current
        lab.choose(path)
    }

    /// The row of the element chosen on the page, in the tree that is open.
    private var selectedRow: TreeRowID? {
        switch lab.tab {
        case .dom: lab.state?.domRow.map { TreeRowID(tree: .dom, index: $0) }
        case .boxes: lab.state?.boxRow.map { TreeRowID(tree: .boxes, index: $0) }
        case .tokens, .style, .lines: nil
        }
    }

    private func stages(_ tab: Binding<PocketLab.Tab>) -> some View {
        Picker(lang.t("Stage", "Etapa"), selection: tab) {
            ForEach(PocketLab.Tab.allCases, id: \.self) { Text($0.title(lang)).tag($0) }
        }
        .labelsHidden()
        .fixedSize()
    }

    @ViewBuilder private func content(_ state: PageState) -> some View {
        switch lab.tab {
        case .tokens:
            section(lang.t("\(state.tokens.count) tokens", "\(state.tokens.count) tokens"), state.tokens)
        case .dom:
            tree(lang.t("The tree", "A árvore")) { 
                DOMTree(rows: state.dom, selected: state.domRow) { pick(state.dom[$0].path, state.domRow.map { state.dom[$0].path } ?? nil) }
            }
        case .style:
            if let selected = state.selected {
                StyleSection(selected: selected)
            } else {
                hint(lang.t("Click an element on either side to see the rules that match it, what the cascade kept and its computed style.",
                            "Clique num elemento de qualquer lado para ver as regras que casam com ele, o que a cascata guardou e o estilo computado."))
            }
        case .boxes:
            tree(lang.t("The box tree", "A árvore de caixas")) { 
                BoxTree(rows: state.boxes, selected: state.boxRow) { pick(state.boxes[$0].path, state.boxRow.map { state.boxes[$0].path } ?? nil) }
            }
        case .lines:
            if state.lines.isEmpty {
                hint(lang.t("No block holds text.", "Nenhum bloco tem texto."))
            }
            ForEach(Array(state.lines.enumerated()), id: \.offset) { _, block in
                // The element's name as it is: in uppercase, `p.lead` would be a different class.
                VStack(alignment: .leading, spacing: 8) {
                    Text(block.block == "(anonymous)" ? lang.t("anonymous block", "bloco anônimo") : block.block)
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                    CodeLines(lines: block.lines)
                }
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

    private func tree(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            LabelText(title)
            content()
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

/// Lines of code. One that doesn't fit the panel's width wraps, and one that goes past the line
/// limit shows in full under the pointer.
private struct CodeLines: View {
    @Environment(\.textScale) private var scale
    let lines: [String]

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 6) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Text(line.isEmpty ? " " : line)
                    .lineLimit(6)
                    .fixedSize(horizontal: false, vertical: true)
                    .help(line)
            }
        }
        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
        .foregroundStyle(Theme.text)
        .textSelection(.enabled)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }
}

/// What the judge found different between the engine and WebKit on this page: what differs and the
/// value on each side. Each row picks the difference on the page.
private struct Differences: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let diffs: [PageState.Difference]
    let focus: Int?

    /// The first 40, and the one chosen on the page if it comes after them.
    private var shown: [Int] {
        let first = Array(diffs.indices.prefix(40))
        guard let focus, diffs.indices.contains(focus), !first.contains(focus) else { return first }
        return first + [focus]
    }

    /// As in the title on the left side of the page: the learner's pieces only count when they loaded.
    private var usesMine: Bool { !lab.minePieces.isEmpty && lab.refused == nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LabelText(diffs.count == 1 ? lang.t("1 difference from WebKit", "1 diferença do WebKit")
                                       : lang.t("\(diffs.count) differences from WebKit", "\(diffs.count) diferenças do WebKit"))
            VStack(alignment: .leading, spacing: 2) {
                ForEach(shown, id: \.self) { index in
                    row(index)
                }
                if diffs.count > shown.count {
                    Text(lang.t("and \(diffs.count - shown.count) more", "e mais \(diffs.count - shown.count)"))
                        .foregroundStyle(Theme.secondary)
                        .padding(.horizontal, 6)
                        .padding(.top, 2)
                }
            }
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
            .foregroundStyle(Theme.text)
            .padding(4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.warn.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
            if lab.showsDifferences {
                Text(lang.t("Each difference is outlined on both sides. Click one, here or on the page, to see where the other side put it.",
                            "Cada diferença está contornada nos dois lados. Clique numa, aqui ou na página, para ver onde o outro lado a pôs."))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func row(_ index: Int) -> some View {
        let diff = diffs[index]
        let focused = index == focus
        return Button { lab.focus(index) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(diff.title(lang))
                    .fontWeight(focused ? .semibold : .regular)
                    .fixedSize(horizontal: false, vertical: true)
                if !diff.mineValue.isEmpty {
                    Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 2) {
                        GridRow {
                            Text(usesMine ? lang.t("Your pieces", "Suas peças") : lang.t("Course engine", "Motor do curso"))
                                .foregroundStyle(Theme.secondary)
                            Text(diff.shown(diff.mineValue, lang)).fixedSize(horizontal: false, vertical: true)
                        }
                        GridRow {
                            Text("WebKit").foregroundStyle(Theme.secondary)
                            Text(diff.shown(diff.webkitValue, lang)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(focused ? Theme.selection : .clear, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(lang.t("Shows this difference on the page", "Mostra esta diferença na página"))
    }
}

/// The chosen element: the rules that match it, in cascade order, the declared value of each
/// property, and the computed style.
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
                Text(lang.t("The lower a rule is in the list, the stronger: the cascade sorts by origin, then specificity, then order. !important changes that for its declaration.",
                            "Quanto mais abaixo na lista, mais forte a regra: a cascata ordena por origem, depois especificidade, depois ordem. O !important muda isso para a declaração dele."))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 8) {
                LabelText(lang.t("Cascaded values", "Valores em cascata"))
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
