import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// The right panel in an exercise: the statement, the hints opened one at a time, and the chapter
/// it comes from.
struct ExerciseInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let session: ExerciseSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var openFile: String?

    var body: some View {
        let exercise = session.exercise
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        LabelText(app.engine.kindLabel(exercise.kind, in: app.language), color: app.spec.id.accessibleColor)
                        Text(exercise.title).font(Theme.panelTitle(scale)).accessibilityAddTraits(.isHeader).foregroundStyle(Theme.text)
                        MarkdownText(text: exercise.summary, size: 13.5)
                            .padding(.top, 2)
                    }
                    if !exercise.forbidden.isEmpty {
                        rules(exercise.forbidden, title: app.t("Without", "Sem usar"), symbol: "nosign", color: Theme.fail)
                    }
                    if !exercise.required.isEmpty {
                        rules(exercise.required, title: app.t("Must have", "Precisa ter"), symbol: "asterisk", color: Theme.secondary)
                    }
                    if !exercise.data.isEmpty {
                        VStack(alignment: .leading, spacing: 2) {
                            LabelText(app.t("Files in the folder", "Arquivos na pasta")).padding(.bottom, 6)
                            ForEach(app.course.data.filter { exercise.data.contains($0.name) }) { file in
                                DataFileRow(file: file, open: openFile == file.name) {
                                    openFile = openFile == file.name ? nil : file.name
                                }
                            }
                        }
                    }
                    if !exercise.hints.isEmpty { hints }
                    if let chapter = app.course.chapter(id: exercise.chapter) {
                        VStack(alignment: .leading, spacing: 8) {
                            LabelText(chapter.part == .course ? app.t("From the chapter", "Do capítulo") : app.t("From the guide", "Do guia"))
                            Button { app.route = .chapter(chapter.id) } label: {
                                if chapter.part == .course {
                                    Label("\(chapter.number). \(chapter.title)", systemImage: "book")
                                } else {
                                    Label(chapter.title, systemImage: "text.magnifyingglass")
                                }
                            }
                            .font(Theme.scaled(13, scale: scale, maxFactor: 1.45))
                            .buttonStyle(.link)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollEdgeEffectStyle(.hard, for: .top)
            .onChange(of: session.progress.hintsShown) { _, shown in
                guard shown > 0 else { return }
                if reduceMotion {
                    proxy.scrollTo(hintID(shown - 1), anchor: .bottom)
                } else {
                    withAnimation(.smooth) { proxy.scrollTo(hintID(shown - 1), anchor: .bottom) }
                }
            }
        }
    }

    static func grouped(_ rules: [Exercise.WordRule]) -> [(words: [String], reason: String)] {
        var groups: [(words: [String], reason: String)] = []
        for rule in rules {
            if let i = groups.firstIndex(where: { $0.reason == rule.reason }) { groups[i].words.append(rule.word) } else { groups.append(([rule.word], rule.reason)) }
        }
        return groups
    }

    private func rules(_ rules: [Exercise.WordRule], title: String, symbol: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            LabelText(title)
            // The words forbidden for the same reason stay together, and the reason shows once.
            ForEach(Self.grouped(rules), id: \.reason) { rule in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
                    // The reason is a whole sentence, which also shows on its own in the test results.
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach([rule.words.map(\.ruleMarkdown).joined(separator: ", "), rule.reason], id: \.self) { text in
                            Text(MarkdownText.attributed(text, size: max(13 * min(scale, 1.5), Theme.minimumSize)))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .foregroundStyle(Theme.prose)
                }
            }
        }
    }

    private var hints: some View {
        let hints = session.exercise.hints
        let shown = min(session.progress.hintsShown, hints.count)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                LabelText(app.t("Hints", "Dicas"))
                Spacer(minLength: 6)
                Text(app.t("\(shown) of \(hints.count)", "\(shown) de \(hints.count)"))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
                    .monospacedDigit()
            }
            ForEach(0..<shown, id: \.self) { i in
                VStack(alignment: .leading, spacing: 4) {
                    LabelText(app.t("Hint \(i + 1)", "Dica \(i + 1)"), color: Theme.warn)
                    MarkdownText(text: hints[i], size: 13)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(radius: Theme.innerRadius, fill: Theme.warn.opacity(0.08))
                .id(hintID(i))
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
            HStack(spacing: 10) {
                if shown < hints.count {
                    Button { withAnimation(motion) { session.showNextHint() } } label: {
                        Label(shown == 0 ? app.t("Show a Hint", "Mostrar uma dica") : app.t("Another Hint", "Mais uma dica"), systemImage: "lightbulb")
                    }
                } else if session.exercise.kind != .predict {
                    Button { session.requestSolution() } label: { Label(app.t("See the Solution", "Ver a solução"), systemImage: "eye") }
                }
                Spacer()
                if shown > 0 {
                    Button(app.t("Hide Hints", "Esconder as dicas")) { withAnimation(motion) { session.hideHints() } }
                        .buttonStyle(.link)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                }
            }
            .controlSize(.small)
        }
    }

    private var motion: Animation? { reduceMotion ? nil : .smooth }

    private func hintID(_ index: Int) -> String { "hint-\(index)" }
}

/// An example file in the panel: name and size, and the first lines when opened.
struct DataFileRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var hovering = false
    let file: DataFile
    let open: Bool
    let toggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button(action: toggle) {
                HStack(spacing: 6) {
                    Image(systemName: open ? "chevron.down" : "chevron.right")
                        .font(Theme.scaled(10, scale: scale, maxFactor: 1.35, weight: .semibold))
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 12)
                    Text(file.name)
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45, design: .monospaced))
                        .foregroundStyle(Theme.prose)
                    Spacer()
                    Text(lang.lines(file.lineCount))
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                        .monospacedDigit()
                        .foregroundStyle(Theme.secondary)
                }
                .padding(.vertical, 5)
                .padding(.horizontal, 8)
                .background(hovering ? Theme.selection : Color.clear, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, -8)
            .onHover { hovering = $0 }
            .motionSafeAnimation(.easeOut(duration: 0.15), value: hovering)
            .accessibilityValue(open ? lang.t("open", "aberto") : lang.t("closed", "fechado"))
            if open {
                // Wraps the line: scrolling sideways, its end (the shell, in `passwd`) stayed hidden.
                Text(preview)
                    .font(.system(size: max(11 * scale, Theme.minimumSize), design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.panel.opacity(0.6), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            }
        }
    }

    private var preview: String {
        let lines = file.content.split(separator: "\n", omittingEmptySubsequences: false)
        let shown = lines.prefix(12).joined(separator: "\n")
        return lines.count > 13 ? shown + "\n…" : shown.trimmingCharacters(in: .newlines)
    }
}
