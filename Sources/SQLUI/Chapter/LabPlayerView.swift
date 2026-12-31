import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// Plays back a lab recording (two or three sessions on the same database).
struct LabPlayerView: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.pageScroll) private var pageScroll
    let id: String
    let title: String
    let recording: LabRecording?

    /// How many steps have run: 0 is before the first, `steps.count` is the end.
    @State private var position = 0
    @State private var playing = false
    @State private var width: CGFloat = 0
    @State private var barHeight: CGFloat = 0

    var body: some View {
        TitledCard {
            header
        } content: {
            VStack(alignment: .leading, spacing: 14) {
                if let recording, recording.setupError == nil, !recording.steps.isEmpty {
                    player(recording)
                } else {
                    unavailable
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .frame(idealWidth: CGFloat(recording?.sessions.count ?? 1) * LabTimeline.column * scale, maxWidth: .infinity)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            LabelText(lang.t("Lab", "Laboratório"), color: Catalog.lab)
            HighlightedText(title)
                .font(Theme.cardTitle(scale))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 10)
            Spacer(minLength: 8)
            if let recording, recording.setupError == nil {
                Pill(
                    text: lang.t("\(recording.sessions.count) sessions · \(recording.steps.count) steps", "\(recording.sessions.count) sessões · \(recording.steps.count) passos"),
                    color: Theme.secondary,
                    symbol: "record.circle"
                )
            }
        }
    }

    private var unavailable: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle").foregroundStyle(Theme.warn)
            VStack(alignment: .leading, spacing: 4) {
                if let error = recording?.setupError {
                    Text(lang.t("Recording this lab failed while setting up the scenario.", "A gravação deste laboratório falhou ao preparar o cenário."))
                        .font(.system(size: 13 * scale))
                        .foregroundStyle(Theme.text)
                    Text(error)
                        .font(.system(size: 12 * scale, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .textSelection(.enabled)
                } else {
                    Text(lang.t("This lab has not been recorded yet.", "Este laboratório ainda não foi gravado."))
                        .font(.system(size: 13 * scale))
                        .foregroundStyle(Theme.text)
                }
            }
        }
    }

    private func player(_ rec: LabRecording) -> some View {
        let count = rec.steps.count
        let current = position - 1
        let columns = CGFloat(rec.sessions.count)
        let stacked = width > 0 && (width - LabTimeline.badgeWidth) / columns - LabTimeline.gap < LabTimeline.narrowest * min(scale, 1.4)
        return VStack(alignment: .leading, spacing: 14) {
            Text(lang.t(
                "Recorded \(rec.server.map { "on PostgreSQL \($0)" } ?? "on a live PostgreSQL server") with \(rec.sessions.count) concurrent sessions. Step through: each statement runs in the session shown with it.",
                "Gravado \(rec.server.map { "em PostgreSQL \($0)" } ?? "num PostgreSQL real") com \(rec.sessions.count) sessões simultâneas. Avance passo a passo: cada comando roda na sessão indicada junto dele."
            ))
                .font(.system(size: 13 * scale))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            controls(count: count)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
                .staysInView(within: LabTimeline.space)
                .zIndex(1)
            VStack(alignment: .leading, spacing: 10) {
                if !stacked {
                    HStack(spacing: LabTimeline.gap) {
                        Color.clear.frame(width: LabTimeline.badgeWidth, height: 1)
                        ForEach(rec.sessions, id: \.self) { s in
                            LabTimeline.label(s, lang)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                ForEach(Array(rec.steps.enumerated()), id: \.offset) { i, step in
                    LabStepRow(index: i, step: step, recording: rec, current: current, stacked: stacked)
                        .background { mark(i) }
                }
            }
            .motionSafeAnimation(.smooth, value: position)
        }
        .coordinateSpace(.named(LabTimeline.space))
        .onChange(of: position) { old, new in show(step: max(new - 1, 0), from: old - 1) }
        .task(id: playing) {
            guard playing else { return }
            if position >= count { position = 0 }
            while !Task.isCancelled {
                position += 1
                if position >= count { break }
                try? await Task.sleep(for: .seconds(1.4))
            }
            if !Task.isCancelled { playing = false }
        }
    }

    private func controls(count: Int) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 4) {
                Button { go(to: 0) } label: { Label(lang.t("Back to start", "Voltar ao início"), systemImage: "backward.end.fill").clickTarget() }
                    .help(lang.t("Back to start", "Voltar ao início"))
                    .disabled(position == 0)
                Button { go(to: position - 1) } label: { Label(lang.t("Previous step", "Passo anterior"), systemImage: "backward.frame.fill").clickTarget() }
                    .help(lang.t("Previous step", "Passo anterior"))
                    .disabled(position == 0)
                Button { playing.toggle() } label: {
                    Label(playing ? lang.t("Pause", "Pausar") : lang.t("Play", "Reproduzir"), systemImage: playing ? "pause.fill" : "play.fill")
                        .font(.system(size: 15))
                        .clickTarget()
                }
                .help(playing ? lang.t("Pause", "Pausar") : (position == 0 ? lang.t("Start", "Começar") : lang.t("Resume", "Continuar")))
                Button { go(to: position + 1) } label: { Label(lang.t("Next step", "Próximo passo"), systemImage: "forward.frame.fill").clickTarget() }
                    .help(lang.t("Next step", "Próximo passo"))
                    .disabled(position >= count)
                Button { go(to: count) } label: { Label(lang.t("Show all", "Mostrar tudo"), systemImage: "forward.end.fill").clickTarget() }
                    .help(lang.t("Show all", "Mostrar tudo"))
                    .disabled(position >= count)
            }
            .buttonStyle(.borderless)
            .labelStyle(.iconOnly)
            Slider(
                value: Binding(get: { Double(position) }, set: { go(to: Int($0.rounded())) }),
                in: 0...Double(count),
                step: 1
            )
            .accessibilityLabel(lang.t("Recording step", "Passo da gravação"))
            Text(position == 0 ? lang.t("\(count) steps", "\(count) passos") : lang.t("t\(position) of t\(count)", "t\(position) de t\(count)"))
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(Theme.secondary)
                .frame(minWidth: 74, alignment: .trailing)
        }
        .figureControls()
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Theme.fill, in: .capsule)
        // The timeline goes underneath when the bar sticks to the top.
        .background(Theme.fill, in: .capsule)
        .background(Color(nsColor: .windowBackgroundColor), in: .capsule)
        .overlay(Capsule().strokeBorder(Theme.hairline))
    }

    private func markID(_ step: Int) -> String { "\(id)/t\(step + 1)" }

    /// The scroll target: the step, with what the bar covers on top and some room below.
    private func mark(_ step: Int) -> some View {
        Color.clear
            .id(markID(step))
            .padding(.top, -(barHeight + 24))
            .padding(.bottom, -16)
            .accessibilityHidden(true)
    }

    /// The timeline grows downward: without this, from the sixth step on the new command was born off screen.
    private func show(step: Int, from old: Int) {
        guard let pageScroll else { return }
        Task { @MainActor in
            // Going back a lot, the card shrinks so much that it leaves the view, and the lazy
            // stack discards the steps: the card, which is one of its rows, can always be found.
            if step < old - 1 { pageScroll.open(id) }
            try? await Task.sleep(for: .milliseconds(50)) // the step doesn't have its new height yet
            pageScroll.reveal(markID(step))
        }
    }

    private func go(to step: Int) {
        playing = false
        position = min(max(step, 0), recording?.steps.count ?? 0)
    }
}

private extension View {
    /// Stays in place until the page scrolls past it, and from then on at the top of the view,
    /// without leaving the end of `space`.
    func staysInView(within space: String) -> some View {
        visualEffect { content, geometry in
            let top = geometry.bounds(of: .scrollView)?.minY ?? 0
            let end = geometry.bounds(of: .named(space))?.maxY ?? 0
            return content.offset(y: max(0, min(top + 8, end - geometry.size.height)))
        }
    }
}

enum LabTimeline {
    static let space = "lab"
    static let badgeWidth: CGFloat = 34
    static let gap: CGFloat = 10
    /// A session's column when there's room, and the narrowest where the SQL is still readable;
    /// below it the steps go one under another.
    static let column: CGFloat = 460
    static let narrowest: CGFloat = 230

    @MainActor static func label(_ session: String, _ lang: AppLanguage) -> LabelText {
        LabelText(lang.t("Session \(session)", "Sessão \(session)"), color: color(of: session))
    }

    /// Session colors: A blue, B lilac, C sea green. Recordings go up to C; figures, up to E.
    static func color(of session: String) -> Color {
        switch session {
        case "A": TokenPalette.identifier
        case "B": TokenPalette.keyword
        case "D": TokenPalette.number
        case "E": TokenPalette.op
        default: TokenPalette.type
        }
    }
}
