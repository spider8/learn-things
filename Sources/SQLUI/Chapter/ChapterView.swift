import Observation
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// A guide chapter: serif text in a reading column, with runnable examples, exercises, questions
/// and labs in between. Each section and each block is a row of a lazy stack: chapters have
/// hundreds of blocks and dozens of editors.
struct ChapterView: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The row where the learner stopped, until the screen scrolls to it.
    @State private var resume: String?
    @State private var position: ScrollPosition
    @State private var cards = ChapterCards()
    @State private var jump = SectionJump()
    @State private var place = PagePlace()
    /// The row in the middle of the chapter where the page opens, until it reaches the top.
    @State private var opening: String?
    let chapter: Chapter

    init(chapter: Chapter, places: ReadingPlaces, anchor: String?) {
        self.chapter = chapter
        let row = places[chapter.id].row
        _resume = State(initialValue: row)
        // Opens already at the target: in a long chapter the top showed first, and the page jumped
        // afterwards.
        _position = State(initialValue: (anchor ?? row).map { ScrollPosition(id: $0, anchor: .top) } ?? ScrollPosition(idType: String.self))
        _opening = State(initialValue: anchor ?? row)
    }

    var body: some View {
        let rows = ReaderRow.rows(of: chapter)
        let color = app.catalog.color(for: .chapter(chapter.id))
        ScrollViewReader { proxy in
            ScrollView {
                // Centered reading column; cards, figures, tables and code extend past it on both
                // sides, as in the reference app.
                LazyVStack(spacing: 20) {
                    ChapterHeader(chapter: chapter, color: color, isRead: app.isRead(chapter.id))
                        .frame(maxWidth: Theme.measure * scale, alignment: .leading)
                        .background { RowMarker(row: ReaderRow.top, place: place) }
                        .id(ReaderRow.top)
                    ForEach(rows) { row in
                        Group {
                            switch row.content {
                            case .section(let section, let number):
                                SectionTitle(number: number, title: section.title, anchor: section.id, color: color)
                                    .frame(maxWidth: Theme.measure * scale, alignment: .leading)
                            case .block(let block, let figure):
                                BlockView(block: block, chapter: chapter, figureNumber: figure)
                                    .modifier(BlockWidth(wide: block.isWide))
                            }
                        }
                        .background { RowMarker(row: row.id, place: place) }
                        .modifier(LandingProbe(id: row.id, jump: jump))
                    }
                    ChapterFooter(chapter: chapter)
                        .frame(maxWidth: Theme.measure * scale, alignment: .leading)
                        .padding(.top, 32)
                        .background { RowMarker(row: ReaderRow.footer, place: place) }
                        .id(ReaderRow.footer)
                }
                .scrollTargetLayout()
                .frame(maxWidth: Theme.wideMaxWidth * scale)
                .padding(.horizontal, scale >= 1.5 ? 24 : 40)
                .padding(.top, 28)
                .padding(.bottom, 64)
                .frame(maxWidth: .infinity)
            }
            .scrollPosition($position)
            // The stack opens at the estimated height, and the row only gets into place one or two
            // passes later: in the meantime another part of the chapter showed, and the page
            // jumped.
            .opacity(opening == nil ? 1 : 0)
            .task {
                for _ in 0..<50 {
                    try? await Task.sleep(for: .milliseconds(16))
                    guard let opening, jump.target == opening, !jump.hasSettled, !place.isAtTop(opening) else { break }
                }
                opening = nil
            }
            .onAppear {
                place.changed = { see($0, in: rows) }
                place.bring = { proxy.scrollTo($0, anchor: .top) }
                place.isJumping = { jump.target != nil }
                place.refresh()
            }
            .onChange(of: scale) { place.resized() }
            .onChange(of: app.language) { place.resized() }
            // The column, without the sidebar and the panel: the scroll view is always as wide as the window.
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { _ in place.resized() }
            .toolbar {
                ToolbarSpacer(.flexible, placement: .primaryAction)
                ToolbarItem(placement: .primaryAction) {
                    ReadToggle(isRead: app.isRead(chapter.id), language: app.language) { app.setChapterRead(chapter.id, $0) }
                }
            }
            .environment(cards)
            .environment(jump)
            .onChange(of: jump.target) { _, target in ReadingPosition.shared.heading = target }
            .onChange(of: app.db.generation) { cards.forgetExamples() }
            .onChange(of: app.guideReview?.run.item) { old, new in
                for id in [old, new].compactMap({ $0 }) { cards.restart(id) }
            }
            .environment(\.pageScroll, PageScroll(proxy: proxy, animation: reduceMotion ? nil : .smooth))
            .onChange(of: nav.anchor, initial: true) { _, anchor in
                guard nav.route == .chapter(chapter.id), let anchor = anchor ?? resume else { return }
                nav.anchor = nil
                resume = nil
                place.release()
                jump.start(anchor) {
                    if !place.isPinned { proxy.scrollTo(anchor, anchor: .top) }
                } settled: {
                    // While the position holds the target the screen opened with, any relayout goes
                    // back to it if the scroll didn't come from the trackpad: the editor cursor
                    // scrolled, and the page went back to the title. And what grew above the target
                    // was subtracted twice, by the position and by the stack.
                    position = ScrollPosition(idType: String.self)
                    place.pin(anchor)
                } done: {
                    place.refresh()
                }
            }
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentInsets.top } action: { _, top in jump.inset = top }
            .onScrollPhaseChange { _, phase in
                guard phase == .tracking || phase == .interacting else { return }
                place.release()
                jump.stop()
            }
        }
        .environment(\.openURL, OpenURLAction { url in follow(url) })
        .onDisappear { place.stopWatching() }
    }

    private func see(_ visible: [String], in rows: [ReaderRow]) {
        let section = ReaderRow.topSection(of: visible, in: rows)
        ReadingPosition.shared.update(chapter: chapter.id, section: section)
        track(visible, in: rows)
    }

    /// Saves where the reading is and marks the chapter as read at the end (`ReadingSpot`). Rows
    /// have the same id in both languages.
    private func track(_ visible: [String], in rows: [ReaderRow]) {
        let ids = Set(visible)
        guard !ids.isEmpty else { return }
        let atEnd = ids.contains(ReaderRow.footer)
        let first = ids.contains(ReaderRow.top) ? 0 : rows.firstIndex { ids.contains($0.id) }
        let last = atEnd ? rows.count - 1 : rows.lastIndex { ids.contains($0.id) }
        let count = Double(max(rows.count, 1))
        var spot = app.study.readingPlaces[chapter.id]
        spot.row = ids.contains(ReaderRow.top) ? nil : first.map { rows[$0].id } ?? spot.row
        let seen = Double(first ?? last ?? 0) / count...Double(max(first ?? 0, last ?? 0) + 1) / count
        let isRead = spot.see(seen, atEnd: atEnd)
        app.study.readingPlaces[chapter.id] = spot
        if isRead { app.setChapterRead(chapter.id, true) }
    }

    /// The guide's internal links: "#c03" opens a chapter, "#c04-5" a section.
    private func follow(_ url: URL) -> OpenURLAction.Result {
        let link = url.absoluteString
        guard link.hasPrefix("#") else { return .systemAction }
        let target = String(link.dropFirst())
        let chapterID = String(target.prefix { $0 != "-" })
        guard app.guide.chapter(id: chapterID) != nil else { return .discarded }
        if target != chapterID {
            nav.go(.chapter(chapterID), anchor: target)
        } else {
            nav.go(.chapter(chapterID), anchor: chapterID == chapter.id ? ReaderRow.top : nil)
        }
        return .handled
    }
}

/// The jump to a section or exercise. The lazy stack estimates the height of what was never drawn,
/// and the first scroll stops close; on a busy Mac the second one, timed, arrived before the rows
/// had a height, and the page stopped at the previous exercise. Here the measurement decides: it
/// scrolls again until the target is at the top, and then still fixes whatever grows above it right
/// after.
@MainActor
@Observable
final class SectionJump {
    /// The target, while the jump hasn't finished.
    fileprivate(set) var target: String?
    /// The page has already stopped once where the target asked. The jump still holds it: whatever
    /// grows above it is corrected.
    private(set) var hasSettled = true
    /// The target's distance from the top of the view, or `nil` if it hasn't been drawn yet.
    @ObservationIgnored var y: CGFloat?
    /// What the window's toolbar covers.
    @ObservationIgnored fileprivate var inset: CGFloat = 0
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var settled: (() -> Void)?
    @ObservationIgnored private var done: (() -> Void)?

    /// The previous target's row can still measure after the target changes. It's usually at the
    /// top, and the new jump, thinking it had already arrived, ended without scrolling.
    func measure(_ row: String, _ y: CGFloat) {
        if row == target { self.y = y }
    }

    private var landed: Bool { y.map { $0 > -2 && $0 < inset + 2 } ?? false }

    /// `settled`, the first time the page stops at the target, or at the end of the jump if it
    /// didn't stop; `done`, at the end.
    func start(_ anchor: String, scroll: @escaping () -> Void, settled: @escaping () -> Void = {}, done: @escaping () -> Void) {
        stop()
        y = nil
        hasSettled = false
        target = anchor
        self.settled = settled
        self.done = done
        task = Task { @MainActor in
            // One frame for the panel to highlight the clicked item before the work of drawing the
            // destination.
            try? await Task.sleep(for: .milliseconds(20))
            var still = 0, previous = y
            // `still` counts equal measurements in a row. At the end of the chapter the target
            // doesn't reach the top, and the jump ends by them.
            for _ in 0..<100 where still < (landed ? 14 : 20) {
                guard !Task.isCancelled else { return }
                if !landed { scroll() }
                try? await Task.sleep(for: .milliseconds(50))
                still = y != nil && abs((previous ?? .infinity) - (y ?? 0)) < 1 ? still + 1 : 0
                previous = y
                // Now the examples above can run, and the count starts over to fix whatever their
                // results push.
                if !hasSettled, still == 4 {
                    settle()
                    still = 0
                }
            }
            guard !Task.isCancelled else { return }
            stop()
        }
    }

    private func settle() {
        let settled = settled
        self.settled = nil
        settled?()
        hasSettled = true
    }

    /// Ends wherever it is: the learner started scrolling, or the page arrived.
    fileprivate func stop() {
        task?.cancel()
        task = nil
        target = nil
        settle()
        let done = done
        self.done = nil
        done?()
    }
}

/// Measures the row that is the jump's target, and only it.
private struct LandingProbe: ViewModifier {
    let id: String
    let jump: SectionJump

    func body(content: Content) -> some View {
        content.background {
            if jump.target == id {
                Color.clear
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .scrollView).minY } action: { jump.measure(id, $0) }
            }
        }
    }
}

/// The chapter's scrolling, so a card can bring into view what just appeared in it.
struct PageScroll {
    let proxy: ScrollViewProxy
    let animation: Animation?

    /// Without an anchor, it moves only what's missing, and nothing when the target already shows
    /// in full. It's the `proxy`, not the `ScrollPosition`, because it doesn't hold on to the
    /// target: a later relayout doesn't bring the page back.
    @MainActor func reveal(_ id: String) {
        withAnimation(animation) { proxy.scrollTo(id) }
    }


    /// Puts the start of a block at the top, even when it isn't drawn.
    @MainActor func open(_ id: String) {
        withAnimation(animation) { proxy.scrollTo(id, anchor: .top) }
    }
}

extension EnvironmentValues {
    @Entry var pageScroll: PageScroll?
}

/// Text stays in the reading column; cards, tables, figures and code grow as far as the content
/// asks.
private struct BlockWidth: ViewModifier {
    @Environment(\.textScale) private var scale
    let wide: Bool

    func body(content: Content) -> some View {
        if wide {
            content.wideBlock(minimum: Theme.wideWidth * scale)
        } else {
            content.frame(maxWidth: Theme.measure * scale, alignment: .leading)
        }
    }
}

/// A reader row: a section title or one of its blocks. The id is what `nav.anchor` uses to scroll:
/// section, title anchor or the id of the example, exercise, question or lab.
struct ReaderRow: Identifiable {
    enum Content {
        case section(SQLCore.Section, number: String)
        case block(GuideBlock, figure: Int?)
    }

    static let top = "top"
    static let footer = "footer"

    let id: String
    let section: String
    let content: Content

    /// Keeps the chapter too: on a language change the screen may redraw once with the previous
    /// language's chapter, and the id alone left that text in the screen's cache. Comparing the
    /// same value is cheap (strings and arrays share memory).
    @MainActor private static var cache: [String: (chapter: Chapter, rows: [ReaderRow])] = [:]

    @MainActor
    static func rows(of chapter: Chapter) -> [ReaderRow] {
        if let hit = cache[chapter.id], hit.chapter == chapter { return hit.rows }
        var rows: [ReaderRow] = []
        var figures = 0
        for (n, section) in chapter.sections.enumerated() {
            rows.append(ReaderRow(id: section.id, section: section.id, content: .section(section, number: "\(chapter.num).\(n + 1)")))
            for (i, block) in section.blocks.enumerated() {
                var figure: Int?
                switch block {
                case .figure, .drawing:
                    figures += 1
                    figure = figures
                default: break
                }
                let id = anchor(of: block) ?? "\(section.id)#\(i)"
                rows.append(ReaderRow(id: id, section: section.id, content: .block(block, figure: figure)))
            }
        }
        cache[chapter.id] = (chapter, rows)
        return rows
    }

    @MainActor
    static func clearCache() {
        cache.removeAll()
    }

    private static func anchor(of block: GuideBlock) -> String? {
        switch block {
        case .heading(_, _, let anchor): anchor
        case .example(let e): e.id
        case .exercise(let e): e.id
        case .quiz(let q): q.id
        case .lab(let id, _): id
        default: nil
        }
    }

    /// The section of the first visible row; with the chapter header in view, none.
    static func topSection(of visible: [String], in rows: [ReaderRow]) -> String? {
        let ids = Set(visible)
        guard !ids.contains(top) else { return nil }
        return rows.first { ids.contains($0.id) }?.section
    }
}

/// Section in view in the open chapter, for the panel to highlight in the outline.
@MainActor
@Observable
final class ReadingPosition {
    static let shared = ReadingPosition()

    private(set) var chapter: String?
    private(set) var section: String?

    /// The panel item just clicked, until the page gets to it.
    var heading: String?

    func update(chapter: String, section: String?) {
        if self.chapter != chapter { self.chapter = chapter }
        if self.section != section { self.section = section }
    }

    func section(in chapter: String) -> String? {
        self.chapter == chapter ? section : nil
    }
}

private struct ChapterHeader: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let chapter: Chapter
    let color: Color
    let isRead: Bool

    var body: some View {
        let hasLede = !chapter.lede.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(lang.t("Chapter \(chapter.num)", "Capítulo \(chapter.num)"))
                    .textCase(.uppercase)
                    .font(Theme.label(11, scale: scale))
                    .tracking(Theme.sectionTracking)
                    .foregroundStyle(color)
                if isRead { ReadPill() }
            }
            .frame(minHeight: 22)
            HighlightedText(chapter.title)
                .font(Theme.display(scale))
                .tracking(-0.4)
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10 * min(scale, 1.3))
                .accessibilityAddTraits(.isHeader)
            if hasLede {
                GuideText(blocks: BlockCache.rich(chapter.lede), size: 18, color: Theme.secondary, italic: true)
                    .padding(.top, 16 * min(scale, 1.3))
            }
            Text(chapter.summary(language: lang))
                .font(Theme.scaled(12, scale: scale))
                .foregroundStyle(Theme.secondary)
                .monospacedDigit()
                .padding(.top, hasLede ? 16 : 12)
            Divider().overlay(Theme.hairline).padding(.top, 18)
        }
    }
}

private struct SectionTitle: View {
    @Environment(\.textScale) private var scale
    @Environment(\.searchHighlight) private var highlight
    let number: String
    let title: String
    let anchor: String
    let color: Color

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(number)
                .font(Theme.scaled(15, scale: scale, weight: .semibold, design: .monospaced))
                .foregroundStyle(color)
            Text(AttributedString(title).highlighting(highlight))
                .font(Theme.sectionTitle(scale))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .sectionBookmark(anchor)
        .padding(.top, 36 * min(scale, 1.3))
        .padding(.bottom, 2)
    }
}

/// Previous and next in reading order (which ends in the labs).
private struct ChapterFooter: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    let chapter: Chapter

    var body: some View {
        let sequence = app.catalog.sequence
        let index = sequence.firstIndex(of: .chapter(chapter.id))
        VStack(alignment: .leading, spacing: 18) {
            Divider().overlay(Theme.hairline)
            HStack(alignment: .top, spacing: 12) {
                if let index, index > 0 {
                    ChapterFooterCard(
                        label: app.language.t("Previous", "Anterior"),
                        title: app.title(of: sequence[index - 1]),
                        next: false
                    ) { nav.go(sequence[index - 1]) }
                }
                Spacer(minLength: 0)
                if let index, index + 1 < sequence.count {
                    ChapterFooterCard(
                        label: app.language.t("Next", "Próximo"),
                        title: app.title(of: sequence[index + 1]),
                        next: true
                    ) { nav.go(sequence[index + 1]) }
                }
            }
        }
    }
}

private struct ChapterFooterCard: View {
    @Environment(\.textScale) private var scale
    let label: String
    let title: String
    let next: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if !next { Image(systemName: "chevron.left").foregroundStyle(Theme.secondary) }
                VStack(alignment: next ? .trailing : .leading, spacing: 3) {
                    LabelText(label)
                    Text(title)
                        .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                        .multilineTextAlignment(next ? .trailing : .leading)
                }
                if next { Image(systemName: "chevron.right").foregroundStyle(Theme.secondary) }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .card(radius: Theme.innerRadius, fill: hovering ? Theme.selection : Theme.fill)
            .contentShape(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// The right panel in a chapter: the outline, the progress on exercises and the next chapter.
struct ChapterInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale
    @State private var showSetup = false
    let chapter: Chapter

    var body: some View {
        let lang = app.language
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    LabelText(lang.t("Chapter \(chapter.num)", "Capítulo \(chapter.num)"), color: color)
                    Text(chapter.title)
                        .font(Theme.panelTitle(scale))
                        .accessibilityAddTraits(.isHeader)
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                outline
                if let failure = app.db.setupFailures[chapter.id] { setupNote(failure) }
                practice
                facts
                next
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
    }

    private var color: Color { app.catalog.color(for: .chapter(chapter.id)) }

    private var outline: some View {
        let current = ReadingPosition.shared.section(in: chapter.id)
        let heading = ReadingPosition.shared.heading.flatMap { id in chapter.sections.first { $0.id == id }?.id }
        return VStack(alignment: .leading, spacing: 2) {
            LabelText(app.language.t("In this chapter", "Neste capítulo")).padding(.bottom, 8)
            ForEach(Array(chapter.sections.enumerated()), id: \.element.id) { i, section in
                let on = section.id == (heading ?? current)
                Button { nav.go(.chapter(chapter.id), anchor: section.id) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(chapter.num).\(i + 1)")
                            .font(Theme.scaled(11, scale: scale, design: .monospaced))
                            .foregroundStyle(on ? color : Theme.secondary)
                            .frame(minWidth: 34 * min(scale, 1.4), alignment: .leading)
                        Text(section.title)
                            .font(Theme.scaled(13, scale: scale, weight: on ? .semibold : .regular))
                            .foregroundStyle(on ? Theme.text : Theme.prose)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .motionSafeAnimation(.smooth(duration: 0.2), value: current)
    }

    @ViewBuilder private var practice: some View {
        let exercises = chapter.exercises
        if !exercises.isEmpty {
            let solved = exercises.filter { app.progress.progress($0.id).solved }.count
            let lang = app.language
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    LabelText(lang.t("Exercises", "Exercícios"))
                    Spacer()
                    Text(lang.t("\(solved) of \(exercises.count)", "\(solved) de \(exercises.count)"))
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.secondary)
                }
                ZeroSafeProgressBar(value: Double(solved), total: Double(max(exercises.count, 1)), tint: Theme.pass)
                    .accessibilityHidden(true)
                    .padding(.bottom, 4)
                ForEach(Array(exercises.enumerated()), id: \.element.id) { i, ex in
                    let done = app.progress.progress(ex.id).solved
                    Button { nav.go(.chapter(chapter.id), anchor: ex.id) } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                .font(Theme.scaled(11, scale: scale))
                                .foregroundStyle(done ? Theme.pass : Theme.tertiary)
                                .accessibilityHidden(true)
                            Text("\(i + 1)")
                                .font(Theme.scaled(11, scale: scale, design: .monospaced))
                                .foregroundStyle(Theme.secondary)
                                .frame(width: 16 * min(scale, 1.4), alignment: .trailing)
                            let heading = ReadingPosition.shared.heading == ex.id
                            Text(ex.title)
                                .font(Theme.scaled(13, scale: scale, weight: heading ? .semibold : .regular))
                                .foregroundStyle(heading ? Theme.text : Theme.prose)
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("\(ex.num): \(ex.title)")
                    // Said separately: the ✓ symbol would make VoiceOver announce the button as selected.
                    .accessibilityLabel("\(i + 1). \(ex.title)")
                    .accessibilityValue(done ? lang.t("solved", "resolvido") : lang.t("to do", "por fazer"))
                }
            }
        }
    }

    private var facts: some View {
        let lang = app.language
        let quizzes = chapter.quizzes
        let right = quizzes.filter { quiz in
            guard let key = app.progress.quizAnswer(quiz.id) else { return false }
            return quiz.options.contains { $0.key == key && $0.correct }
        }.count
        return VStack(alignment: .leading, spacing: 6) {
            LabelText(lang.t("This chapter", "O capítulo")).padding(.bottom, 2)
            fact(lang.t("Runnable examples", "Exemplos executáveis"), "\(chapter.exampleCount)")
            if !quizzes.isEmpty { fact(lang.t("Questions answered", "Perguntas acertadas"), lang.t("\(right) of \(quizzes.count)", "\(right) de \(quizzes.count)")) }
            if chapter.labCount > 0 { fact(lang.t("Labs", "Laboratórios"), "\(chapter.labCount)") }
            fact(lang.t("Schema", "Esquema"), app.searchPath(forChapter: chapter.id))
            if let setup = app.info.setups[chapter.id] {
                Button(lang.t("See this chapter's tables", "Ver as tabelas do capítulo")) {
                    app.schemaBrowser.tab = .tables
                    app.schemaBrowser.show(chapter.id)
                    nav.go(.schema)
                }
                .buttonStyle(.link)
                .font(Theme.scaled(12, scale: scale))
                Button(lang.t("See this chapter's setup", "Ver o setup do capítulo")) { showSetup = true }
                    .buttonStyle(.link)
                    .font(Theme.scaled(12, scale: scale))
                    .help(lang.t("The script that creates and fills this chapter's tables.", "O script que cria e preenche as tabelas deste capítulo."))
                    .sheet(isPresented: $showSetup) { SetupSheet(chapter: chapter, sql: setup) }
            }
            fact(lang.t("Reading", "Leitura"), app.isRead(chapter.id) ? lang.t("read", "lido") : lang.t("in progress", "em andamento"))
        }
    }

    private func fact(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(name).font(Theme.scaled(12, scale: scale)).foregroundStyle(Theme.secondary)
            Spacer()
            Text(value).font(Theme.scaled(12, scale: scale, design: .monospaced)).foregroundStyle(Theme.text)
        }
    }

    private func setupNote(_ failure: String) -> some View {
        let lang = app.language
        return VStack(alignment: .leading, spacing: 6) {
            Label(lang.t("Chapter setup failed", "O setup do capítulo falhou"), systemImage: "exclamationmark.triangle.fill")
                .font(Theme.scaled(12, scale: scale, weight: .semibold))
                .foregroundStyle(Theme.warn)
            Text(lang.t(
                "This chapter's tables could not be created; examples and exercises that depend on them will fail.",
                "As tabelas próprias deste capítulo não foram criadas; exemplos e exercícios que dependem delas vão dar erro."
            ))
                .font(Theme.scaled(12, scale: scale))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(failure)
                .font(Theme.scaled(11, scale: scale, design: .monospaced))
                .foregroundStyle(Theme.secondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.warn.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    @ViewBuilder private var next: some View {
        let sequence = app.catalog.sequence
        if let i = sequence.firstIndex(of: .chapter(chapter.id)), i + 1 < sequence.count {
            let route = sequence[i + 1]
            VStack(alignment: .leading, spacing: 6) {
                LabelText(app.language.t("Up next", "A seguir"))
                Button { nav.go(route) } label: { Text(app.title(of: route)).multilineTextAlignment(.leading) }
                    .buttonStyle(.link)
                    .font(Theme.scaled(13, scale: scale))
            }
        }
    }
}

private extension Chapter {
    var labCount: Int {
        sections.reduce(0) { $0 + $1.blocks.filter { if case .lab = $0 { true } else { false } }.count }
    }

    /// "11 sections · 44 examples · 22 exercises · 4 questions · 1 lab"
    func summary(language lang: AppLanguage) -> String {
        func count(_ n: Int, _ en: String, _ enMany: String, _ pt: String, _ ptMany: String) -> String? {
            n == 0 ? nil : lang.many(n, en, enMany, pt, ptMany)
        }
        return [
            count(sections.count, "section", "sections", "seção", "seções"),
            count(exampleCount, "runnable example", "runnable examples", "exemplo executável", "exemplos executáveis"),
            count(exercises.count, "exercise", "exercises", "exercício", "exercícios"),
            count(quizzes.count, "question", "questions", "pergunta", "perguntas"),
            count(labCount, "lab", "labs", "laboratório", "laboratórios"),
        ].compactMap { $0 }.joined(separator: " · ")
    }
}
