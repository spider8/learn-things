import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "Three strategies for the same file": the same source with two errors seen by a parser that
/// stops, one that enters panic mode and a resilient one.
struct ErrorRecoveryDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @State private var selection = 2

    var body: some View {
        let strategies = app.demos.errorRecovery
        if let strategy = strategies.first(where: { $0.id == selection }) ?? strategies.last {
            content(strategies, strategy)
        }
    }

    private func content(_ strategies: [ErrorRecoveryStrategy], _ strategy: ErrorRecoveryStrategy) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker(app.t("Strategy", "Estratégia"), selection: $selection) {
                ForEach(strategies) { Text($0.name).tag($0.id) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            DuoPanels(stackBelow: 560) {
                VStack(alignment: .leading, spacing: 8) {
                    PanelLabel(app.t("Source", "Fonte"))
                    Text(source(strategy.source))
                        .font(.system(size: 13.5 * scale, design: .monospaced))
                        .lineSpacing(6 * scale)
                        .foregroundStyle(Theme.text)
                        .textSelection(.enabled)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .inset()
                    PanelLabel(app.t("Diagnostics", "Diagnósticos"))
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(strategy.diagnostics, id: \.self) { line in
                            Text(line)
                        }
                    }
                    .font(.system(size: 12 * scale, design: .monospaced))
                    .foregroundStyle(Theme.fail)
                    .textSelection(.enabled)
                }
            } trailing: {
                PanelLabel(app.t("Produced tree", "Árvore produzida"))
                TreeView(
                    roots: strategy.tree.map { [$0] } ?? [],
                    name: app.t("Tree produced by the selected strategy", "Árvore produzida pela estratégia selecionada"),
                    empty: app.t(
                        "No tree: parsing stopped at the first error.",
                        "Nenhuma árvore: a análise foi interrompida no primeiro erro."
                    ),
                    reserving: TreeView.size(of: strategies.compactMap { $0.tree.map { [$0] } })
                )
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("▸")
                    .font(.system(size: 13 * scale, weight: .bold, design: .monospaced))
                    .foregroundStyle(Theme.link)
                    .accessibilityHidden(true)
                Text(strategy.note)
                    .font(.system(size: 14 * scale))
                    .foregroundStyle(Theme.prose)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .inset()
        }
        .motionSafeAnimation(.easeOut(duration: 0.15), value: selection)
    }

    /// Errors underlined, discarded text struck through, unparsed text dimmed, like the original's
    /// bad, skip and off classes.
    private func source(_ runs: [ErrorRecoveryStrategy.Run]) -> AttributedString {
        var out = AttributedString()
        for run in runs {
            var piece = AttributedString(run.text)
            switch run.mark {
            case .bad:
                piece.swiftUI.underlineStyle = Text.LineStyle(pattern: .solid, color: Theme.fail)
            case .skipped:
                piece.swiftUI.strikethroughStyle = Text.LineStyle(pattern: .solid, color: Theme.fail)
                piece.swiftUI.foregroundColor = Theme.secondary
            case .unread:
                piece.swiftUI.foregroundColor = Theme.text.opacity(0.35)
            case nil:
                break
            }
            out += piece
        }
        return out
    }
}
