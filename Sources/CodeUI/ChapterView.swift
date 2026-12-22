import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// Um capítulo: corpo em serifa numa coluna de 600 pt (cerca de 70 caracteres por linha), com
/// blocos de código e diagramas saindo dela no mesmo eixo, até onde o conteúdo pede, e os exercícios no fim.
struct ChapterView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// O idioma com que esta tela abriu: o app já está no outro quando ela sai de cena.
    @State private var language: AppLanguage
    @State private var place = ReadingPlace()
    let chapter: Chapter

    init(chapter: Chapter, language: AppLanguage) {
        self.chapter = chapter
        _language = State(initialValue: language)
    }

    private var margin: CGFloat { scale >= 1.5 ? 24 : 36 }

    private var segments: [ChapterSegment] { ChapterSegment.parse(chapter.text) }

    var body: some View {
        let segments = self.segments
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    header
                        .frame(maxWidth: Theme.measure * scale, alignment: .leading)
                    Divider()
                        .padding(.top, 24 * scale)
                        .padding(.bottom, 26 * scale)
                        .frame(maxWidth: Theme.measure * scale)
                    ForEach(Array(segments.enumerated()), id: \.offset) { i, segment in
                        Group {
                            switch segment {
                            case .prose(let chunk, _, _):
                                MarkdownText(text: chunk, size: 17, design: .serif, leading: 0.42)
                                    .environment(\.runsExamples, true)
                                    .frame(maxWidth: Theme.measure * scale, alignment: .leading)
                            case .code(let info, let body):
                                MarkdownExample(info: info, source: body, size: 17 * scale,
                                                minimumWidth: pane.width(upTo: Theme.wideWidth * scale, margins: margin * 2))
                                    .environment(\.runsExamples, true)
                                    // O id que `stagesJump` procura para rolar até o bloco.
                                    .id(app.engine.example(info: info, body: body))
                            case .table(let source):
                                MarkdownText(text: source, size: 17, design: .serif)
                                    .wideBlock(minimum: Theme.measure * scale)
                            }
                        }
                        .padding(.top, segmentGap(before: i, in: segments))
                    }
                    footer
                        .frame(maxWidth: Theme.measure * scale, alignment: .leading)
                }
                .frame(maxWidth: Theme.wideMaxWidth * scale)
                .environment(\.sectionAnchors, CourseSection.anchors(chapter.text))
                .padding(.horizontal, margin)
                .padding(.top, 28)
                .padding(.bottom, 56)
                .frame(maxWidth: .infinity)
            }
            .scrollEdgeEffectStyle(.hard, for: .top)
            .toolbar {
                ToolbarSpacer(.flexible, placement: .primaryAction)
                ToolbarItem(placement: .primaryAction) {
                    let read = app.progress.isRead(chapter.id)
                    Button {
                        app.progress.toggleRead(chapter.id)
                        if app.progress.isRead(chapter.id) { app.study.read(Route.chapter(chapter.id).key) }
                    } label: {
                        Label(
                            read ? app.t("Marked as Read", "Marcado como lido") : app.t("Mark as Read", "Marcar como lido"),
                            systemImage: read ? "checkmark.circle.fill" : "checkmark.circle"
                        )
                    }
                    .labelStyle(.iconOnly)
                    .tint(read ? Theme.pass : Color?.none)
                    .help(read ? app.t("Mark chapter as unread", "Desmarcar capítulo como lido")
                               : app.t("Mark chapter as read", "Marcar capítulo como lido"))
                }
            }
            .onChange(of: app.readingJump) { _, heading in
                guard let heading else { return }
                if reduceMotion {
                    proxy.scrollTo(heading, anchor: .top)
                } else {
                    withAnimation(.smooth) { proxy.scrollTo(heading, anchor: .top) }
                }
                app.readingJump = nil
            }
            .onChange(of: app.stagesJump) { _, example in
                guard let example else { return }
                // O bloco fica dentro da seção que talvez ainda espere para rolar: ele vence.
                app.readingJump = nil
                proxy.scrollTo(example, anchor: .top)
                app.stagesJump = nil
            }
            .task {
                // Um pedido feito antes de a página existir (`-anchor`, ou um clique que trocou de
                // capítulo): espera o texto montar e rola.
                guard app.readingJump != nil else { return }
                try? await Task.sleep(for: .milliseconds(250))
                guard let heading = app.readingJump else { return }
                proxy.scrollTo(heading, anchor: .top)
                app.readingJump = nil
            }
            .environment(\.readingPlace, place)
            .onDisappear {
                guard app.language != language, app.readingJump == nil, let translated = app.course.chapter(id: chapter.id) else { return }
                app.readingJump = place.heading(of: chapter.headings, in: translated.headings)
            }
        }
    }

    private func segmentGap(before index: Int, in segments: [ChapterSegment]) -> CGFloat {
        guard index > 0 else { return 0 }
        let bodySize = 17 * scale
        if case .prose(_, let starts, _) = segments[index], starts { return bodySize * 1.9 }
        if case .prose(_, _, let ends) = segments[index - 1], ends { return bodySize * 0.75 }
        return bodySize * (0.42 + 0.7)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                LabelText(app.eyebrow(chapter), color: app.spec.id.accessibleColor)
                if app.progress.isRead(chapter.id) {
                    Pill(text: app.t("Read", "Lido"), color: Theme.pass, symbol: "checkmark")
                }
            }
            .frame(minHeight: 22)
            Text(chapter.title)
                .font(Theme.display(scale))
                .tracking(-0.4)
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 8 * scale)
            Text(chapter.summary)
                .font(.system(size: max(18 * scale, Theme.minimumSize), design: .serif).italic())
                .foregroundStyle(Theme.secondary)
                .lineSpacing(7 * scale)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16 * scale)
        }
    }

    /// O fim do capítulo: os exercícios dele, e cartões discretos de capítulo anterior e próximo.
    private var footer: some View {
        let prev = app.previousChapter(before: chapter)
        let next = app.nextChapter(after: chapter)
        return VStack(alignment: .leading, spacing: 14) {
            Divider().padding(.top, 32 * scale)
            if !chapter.exercises.isEmpty {
                Text(app.t("Practice", "Pratique"))
                    .font(Theme.sectionTitle(min(scale, 1.5)))
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    ForEach(Array(chapter.exercises.enumerated()), id: \.element.id) { i, exercise in
                        if i > 0 { Divider().overlay(Theme.hairline) }
                        ExerciseLink(exercise: exercise)
                    }
                }
                .card()
            }
            if prev != nil || next != nil {
                HStack(spacing: 12) {
                    if let prev {
                        ChapterNavCard(
                            label: prev.part == .course ? app.t("Previous chapter", "Capítulo anterior") : app.t("Previous guide", "Guia anterior"),
                            title: prev.title,
                            forward: false
                        ) { app.route = .chapter(prev.id) }
                    }
                    if let next {
                        ChapterNavCard(
                            label: next.part == .course ? app.t("Next chapter", "Próximo capítulo") : app.t("Next guide", "Próximo guia"),
                            title: next.title,
                            forward: true
                        ) { app.route = .chapter(next.id) }
                    }
                }
                .padding(.top, 8)
            }
        }
        // O VStack não é preguiçoso: onAppear dispararia ao abrir. Lido é quem chegou ao fim.
        .onScrollVisibilityChange(threshold: 0.3) { visible in
            if visible {
                app.progress.markRead(chapter.id)
                app.study.read(Route.chapter(chapter.id).key)
            }
        }
    }
}

/// Divide o Markdown do capítulo em trechos de prosa, tabelas e blocos de código ou diagrama, para
/// só a prosa ficar presa à coluna de leitura.
enum ChapterSegment {
    case prose(String, startsWithHeading: Bool, endsWithHeading: Bool)
    case code(info: String, body: String)
    case table(String)

    static func parse(_ text: String) -> [ChapterSegment] {
        var result: [ChapterSegment] = []
        var proseLines: [String] = []
        var tableLines: [String] = []
        var code: (info: String, lines: [String])?

        func flushProse() {
            let chunk = proseLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            proseLines = []
            guard !chunk.isEmpty else { return }
            let blocks = MarkdownText.blocks(chunk)
            let startsH: Bool = if case .heading? = blocks.first { true } else { false }
            let endsH: Bool = if case .heading? = blocks.last { true } else { false }
            result.append(.prose(chunk, startsWithHeading: startsH, endsWithHeading: endsH))
        }

        func flushTable() {
            guard !tableLines.isEmpty else { return }
            result.append(.table(tableLines.joined(separator: "\n")))
            tableLines = []
        }

        for line in text.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if code == nil, trimmed.hasPrefix("|") {
                flushProse()
                tableLines.append(line)
                continue
            }
            flushTable()
            if let open = code {
                if trimmed.hasPrefix("```") {
                    result.append(.code(info: open.info, body: open.lines.joined(separator: "\n")))
                    code = nil
                } else {
                    code = (open.info, open.lines + [line])
                }
            } else if trimmed.hasPrefix("```") {
                flushProse()
                code = (String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces), [])
            } else {
                proseLines.append(line)
            }
        }
        if let open = code {
            result.append(.code(info: open.info, body: open.lines.joined(separator: "\n")))
        }
        flushTable()
        flushProse()
        return result
    }
}

/// Cartão discreto de capítulo anterior / próximo no rodapé da leitura.
private struct ChapterNavCard: View {
    @Environment(\.textScale) private var scale
    @State private var hovering = false
    let label: String
    let title: String
    let forward: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if !forward {
                    Image(systemName: "arrow.left")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold))
                        .foregroundStyle(Theme.secondary)
                        .accessibilityHidden(true)
                }
                VStack(alignment: forward ? .trailing : .leading, spacing: 4) {
                    LabelText(label)
                    Text(title)
                        .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .multilineTextAlignment(forward ? .trailing : .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: forward ? .trailing : .leading)
                if forward {
                    Image(systemName: "arrow.right")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold))
                        .foregroundStyle(Theme.secondary)
                        .accessibilityHidden(true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: forward ? .trailing : .leading)
            .card(fill: hovering ? Theme.selection : Theme.fill)
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .motionSafeAnimation(.easeOut(duration: 0.15), value: hovering)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// Uma linha que abre um exercício, com o estado dele.
private struct ExerciseLink: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @State private var hovering = false
    let exercise: Exercise

    var body: some View {
        let saved = app.progress.progress(exercise.id)
        Button { app.route = .exercise(exercise.id) } label: {
            HStack(spacing: 12) {
                Image(systemName: saved.solved ? "checkmark.circle.fill" : exercise.kind.symbol)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(saved.solved ? Theme.pass : Theme.link)
                    .frame(width: 20)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.title)
                        .font(Theme.scaled(13.5, scale: scale, maxFactor: 1.45, weight: .semibold))
                        .foregroundStyle(Theme.text)
                    Text("\(app.engine.kindLabel(exercise.kind, in: app.language)) · \(exercise.concept)")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold))
                    .foregroundStyle(Theme.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(hovering ? Theme.selection : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .motionSafeAnimation(.easeOut(duration: 0.15), value: hovering)
        .accessibilityLabel("\(exercise.title), " + (saved.solved ? app.t("solved", "resolvido") : app.engine.kindLabel(exercise.kind, in: app.language)))
    }
}

/// O painel de um capítulo: as seções dele, que levam até o título, e os exercícios.
struct ChapterInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let chapter: Chapter

    var body: some View {
        let headings = chapter.headings
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if !headings.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        LabelText(chapter.part == .course ? app.t("In this chapter", "Neste capítulo") : app.t("In this guide", "Neste guia"))
                            .padding(.bottom, 6)
                        ForEach(headings, id: \.self) { heading in
                            InspectorLinkRow(
                                text: MarkdownText.attributed(heading, size: max(13 * min(scale, 1.5), Theme.minimumSize)),
                                done: false
                            ) { app.readingJump = heading }
                        }
                    }
                }
                if !chapter.exercises.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        LabelText(app.t("Exercises · \(app.solvedCount(in: chapter)) of \(chapter.exercises.count)",
                                        "Exercícios · \(app.solvedCount(in: chapter)) de \(chapter.exercises.count)"))
                            .padding(.bottom, 6)
                        ForEach(chapter.exercises) { exercise in
                            InspectorLinkRow(
                                text: AttributedString(exercise.title),
                                font: Theme.scaled(13, scale: scale, maxFactor: 1.5),
                                done: app.progress.progress(exercise.id).solved
                            ) {
                                app.route = .exercise(exercise.id)
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(app.t("The examples", "Os exemplos"))
                    MarkdownText(text: app.spec.examplesNote(app.course)(app.language), size: 13)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }
}

private struct InspectorLinkRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var hovering = false
    let text: AttributedString
    var font: Font? = nil
    let done: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let font {
                    Text(text)
                        .font(font)
                        .foregroundStyle(Theme.prose)
                        .multilineTextAlignment(.leading)
                } else {
                    Text(text)
                        .foregroundStyle(Theme.prose)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 4)
                if done {
                    Image(systemName: "checkmark.circle.fill")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                        .foregroundStyle(Theme.pass)
                        .accessibilityLabel(lang.t("solved", "resolvido"))
                }
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(hovering ? Theme.selection : Color.clear, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -8)
        .onHover { hovering = $0 }
        .motionSafeAnimation(.easeOut(duration: 0.15), value: hovering)
    }
}

private extension Chapter {
    var headings: [String] {
        MarkdownText.blocks(text).compactMap { block in
            if case .heading(let text) = block { text } else { nil }
        }
    }
}
