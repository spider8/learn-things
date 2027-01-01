import LearnCore
import LearnUI
import PieceCore
import SwiftUI

/// Right inspector in a checkpoint: prompt (the contract) or reading (why the piece exists),
/// symbols exported by the file, and progressive hints.
package struct CheckpointInspector: View {
    let session: CheckpointSession
    /// What to do comes first; once the piece is solved, the reading is what is left to see.
    @State private var panel: Panel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    package init(session: CheckpointSession) {
        self.session = session
        _panel = State(initialValue: session.progress.solved ? .reading : .contract)
    }

    enum Panel {
        case reading, contract
    }

    package var body: some View {
        let checkpoint = session.checkpoint
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if let reading = checkpoint.reading {
                            Picker(lang.t("Panel", "Painel"), selection: $panel) {
                                Text(lang.t("Prompt", "Enunciado")).tag(Panel.contract)
                                Text(lang.t("Reading", "Leitura")).tag(Panel.reading)
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            if panel == .reading {
                                VStack(alignment: .leading, spacing: 8) {
                                    LabelText(checkpoint.badge)
                                    Text(reading.title)
                                        .font(Theme.panelTitle(scale))
                                        .accessibilityAddTraits(.isHeader)
                                        .foregroundStyle(Theme.text)
                                        .fixedSize(horizontal: false, vertical: true)
                                    MarkdownText(text: reading.text, size: 13.5)
                                    RulesBox(rules: reading.rules)
                                }
                            } else {
                                contract(checkpoint)
                            }
                        } else {
                            contract(checkpoint)
                        }
                        revealedHints
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollEdgeEffectStyle(.hard, for: .top)
                .onChange(of: session.progress.hintsShown) { _, shown in
                    guard shown > 0 else { return }
                    withAnimation(motion) { proxy.scrollTo(hintID(shown - 1), anchor: .bottom) }
                }
            }
            if !checkpoint.hints.isEmpty {
                Divider().overlay(Theme.hairline)
                hintsBar
            }
        }
    }

    private func contract(_ checkpoint: Checkpoint) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                LabelText(lang.t("Prompt", "Enunciado"))
                MarkdownText(text: checkpoint.summary, size: 13.5)
            }
            VStack(alignment: .leading, spacing: 8) {
                LabelText(lang.t("Your file defines", "O seu arquivo define"))
                FlowChips(items: checkpoint.pieces)
                Text(session.app.referenceNote)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private var revealedHints: some View {
        let hints = session.checkpoint.hints
        let shown = min(session.progress.hintsShown, hints.count)
        if shown > 0 {
            VStack(alignment: .leading, spacing: 8) {
                LabelText(lang.t("Hints", "Dicas"))
                ForEach(0..<shown, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 4) {
                        LabelText(lang.t("Hint \(i + 1)", "Dica \(i + 1)"), color: Theme.warn)
                        MarkdownText(text: hints[i], size: 13)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card(radius: Theme.innerRadius, fill: Theme.warn.opacity(0.08))
                    .id(hintID(i))
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }

    /// Pinned at the bottom of the inspector so the hint button stays reachable without scrolling at 732 pt.
    private var hintsBar: some View {
        let hints = session.checkpoint.hints
        let shown = min(session.progress.hintsShown, hints.count)
        return HStack(spacing: 10) {
            if shown < hints.count {
                Button { withAnimation(motion) { session.showNextHint() } } label: {
                    Label(
                        shown == 0 ? lang.t("Show a Hint", "Mostrar uma dica") : lang.t("Another Hint", "Mais uma dica"),
                        systemImage: "lightbulb"
                    )
                }
                Text(lang.t("\(shown) of \(hints.count)", "\(shown) de \(hints.count)"))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospacedDigit())
                    .foregroundStyle(Theme.secondary)
            } else {
                Button { session.requestSolution() } label: {
                    Label(lang.t("See the Solution", "Ver a solução"), systemImage: "eye")
                }
            }
            Spacer(minLength: 4)
            if shown > 0 {
                Button(lang.t("Hide Hints", "Esconder as dicas")) { withAnimation(motion) { session.hideHints() } }
                    .buttonStyle(.link)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
            }
        }
        .controlSize(.small)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    private var motion: Animation? { reduceMotion ? nil : .smooth }

    private func hintID(_ index: Int) -> String { "hint-\(index)" }
}

private struct FlowChips: View {
    @Environment(\.textScale) private var scale
    let items: [String]

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(items, id: \.self) { item in
                Text(item)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, design: .monospaced))
                    .foregroundStyle(TokenPalette.type)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.inlineCode, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            }
        }
    }
}
