import AppKit
import LearnCore
import LearnUI
import SwiftUI

/// The global search panel, floating at the top of the window: the field, and below it the results
/// or, with the field empty, the recent searches. ↑ and ↓ move through the list, Return opens, Esc
/// closes.
struct SearchPanel: View {
    @FocusState private var focused: Bool
    @State private var arrows: Any?
    let search: GlobalSearch
    let lang: AppLanguage
    /// The window size, which determines how much of the panel fits without scrolling.
    let window: CGSize
    let openHit: (SearchHit) -> Void

    private var isEmpty: Bool { search.query.trimmingCharacters(in: .whitespaces).isEmpty }
    private var parsed: SearchQuery { SearchQuery(search.query) }
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 18, style: .continuous) }

    var body: some View {
        @Bindable var search = search
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Theme.secondary)
                    .accessibilityHidden(true)
                if let course = parsed.course {
                    CourseBadge(course, size: 22)
                        .help(lang.t("Searching \(course.title(lang)) only", "Buscando só em \(course.title(lang))"))
                }
                TextField(lang.t("Search all courses", "Buscar em todos os cursos"), text: $search.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 20))
                    .focused($focused)
                    .takesFocus($focused)
                    .onSubmit(openSelection)
                    .onExitCommand { search.dismiss() }
                    .accessibilityLabel(lang.t("Search all courses", "Buscar em todos os cursos"))
                if search.isBuilding || (search.isSearching && search.hits.isEmpty), !isEmpty {
                    ProgressView().controlSize(.small)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)

            if showsList {
                Divider()
                list
            }
            footer
        }
        .frame(width: min(max(window.width * 0.36, 640), 800))
        // Glass alone lets the page title show through the field.
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.85), in: shape)
        .glassEffect(.regular, in: shape)
        .shadow(color: .black.opacity(0.18), radius: 24, y: 10)
        .onAppear {
            // The text field's editor consumes ↑ and ↓ before `onKeyPress` gets to see them.
            arrows = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                switch event.keyCode {
                case 126: move(-1); return nil
                case 125: move(1); return nil
                default: return event
                }
            }
        }
        .onDisappear {
            if let arrows { NSEvent.removeMonitor(arrows) }
        }
    }

    private var listHeight: CGFloat { min(max(window.height * 0.65, 300), 760) }
    private var showsList: Bool { !isEmpty || !search.recents.isEmpty }

    @ViewBuilder
    private var list: some View {
        if isEmpty {
            SearchRows(header: lang.t("Recent Searches", "Buscas recentes"), recents: search.recents, hits: [],
                       selection: search.selection, maxHeight: listHeight, choose: { search.query = $0 }, open: open)
        } else if let course = parsed.course, parsed.isEmpty {
            message(lang.t("Type to search \(course.title(lang)) only.", "Digite para buscar só em \(course.title(lang))."))
        } else if search.isBuilding, search.hits.isEmpty {
            message(lang.t("Building the index…", "Montando o índice…"))
        } else if search.isSearching, search.hits.isEmpty {
            message(lang.t("Searching…", "Buscando…"))
        } else if search.hits.isEmpty, let course = parsed.course {
            message(lang.t("Nothing found in \(course.title(lang)). Remove the prefix to search all courses.",
                           "Nada encontrado em \(course.title(lang)). Tire o prefixo para buscar em todos os cursos."))
        } else if search.hits.isEmpty {
            message(lang.t("Nothing found for “\(search.query.trimmingCharacters(in: .whitespaces))”.",
                           "Nada encontrado para “\(search.query.trimmingCharacters(in: .whitespaces))”."))
        } else {
            SearchRows(header: nil, recents: [], hits: search.hits, selection: search.selection,
                       maxHeight: listHeight, choose: { search.query = $0 }, open: open)
        }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(Theme.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
    }

    private var footer: some View {
        Text(lang.t("↑↓ to move · Return to open · Esc to close · start with sql: to search one course",
                    "↑↓ para andar · Return para abrir · Esc para fechar · comece com sql: para buscar num curso só"))
            .font(.caption)
            .foregroundStyle(Theme.tertiary)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .overlay(alignment: .top) { Divider() }
    }

    /// The keyboard stays in the field, and VoiceOver wouldn't say which row the arrow reached.
    private func move(_ delta: Int) {
        search.move(delta)
        let row = isEmpty
            ? search.recents.indices.contains(search.selection) ? search.recents[search.selection] : nil
            : search.hits.indices.contains(search.selection) ? search.hits[search.selection].spoken(lang) : nil
        if let row { AccessibilityNotification.Announcement(row).post() }
    }

    private func openSelection() {
        if isEmpty {
            if search.recents.indices.contains(search.selection) { search.query = search.recents[search.selection] }
        } else if search.hits.indices.contains(search.selection) {
            open(search.hits[search.selection])
        }
    }

    private func open(_ hit: SearchHit) {
        search.remember(search.query)
        openHit(hit)
    }
}

/// The panel rows: the recent searches or the results. It takes everything by value, so that each
/// key that changes the results or the selection reaches the rows.
private struct SearchRows: View {
    let header: String?
    let recents: [String]
    let hits: [SearchHit]
    let selection: Int
    let maxHeight: CGFloat
    let choose: (String) -> Void
    let open: (SearchHit) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    if let header {
                        Text(header)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.secondary)
                            .padding(.horizontal, 10)
                            .padding(.top, 4)
                            .padding(.bottom, 2)
                    }
                    ForEach(Array(recents.enumerated()), id: \.offset) { i, recent in
                        RecentRow(text: recent, selected: i == selection) { choose(recent) }
                            .id(i)
                    }
                    ForEach(Array(hits.enumerated()), id: \.offset) { i, hit in
                        SearchHitRow(hit: hit, selected: i == selection) { open(hit) }
                            .id(i)
                    }
                }
                .padding(6)
            }
            .frame(maxHeight: maxHeight)
            .fixedSize(horizontal: false, vertical: true)
            .onChange(of: selection) { _, row in
                proxy.scrollTo(row)
            }
        }
    }
}

private struct SearchHitRow: View {
    @Environment(\.appLanguage) private var lang
    let hit: SearchHit
    let selected: Bool
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(alignment: .top, spacing: 12) {
                CourseBadge(hit.course, size: 22)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Image(systemName: hit.document.kind.symbol)
                            .font(.caption)
                            .foregroundStyle(Theme.secondary)
                            .accessibilityLabel(hit.document.kind.label(lang))
                        Text(hit.document.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.text)
                            .lineLimit(1)
                    }
                    Text(hit.place(lang))
                        .font(.caption)
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(1)
                    if !hit.snippet.isEmpty {
                        Text(snippet)
                            .font(.callout)
                            .foregroundStyle(Theme.secondary)
                            .lineLimit(2)
                            .padding(.top, 2)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Theme.selection : .clear, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// The passage with the search words in bold.
    private var snippet: AttributedString {
        var text = AttributedString(hit.snippet)
        for mark in hit.marks {
            guard let lower = AttributedString.Index(mark.lowerBound, within: text),
                  let upper = AttributedString.Index(mark.upperBound, within: text) else { continue }
            text[lower..<upper].font = .callout.weight(.semibold)
            text[lower..<upper].foregroundColor = Theme.text
        }
        return text
    }
}

private struct RecentRow: View {
    let text: String
    let selected: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack(spacing: 10) {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(Theme.secondary)
                    .accessibilityHidden(true)
                Text(text)
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .font(.system(size: 14))
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(selected ? Theme.selection : .clear, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private extension SearchHit {
    func place(_ lang: AppLanguage) -> String {
        let kind = document.kind
        // A course's title is already its name.
        if kind == .course { return kind.label(lang) }
        return ([course.title(lang)] + [document.place].compactMap { $0 }).joined(separator: " · ")
    }

    func spoken(_ lang: AppLanguage) -> String {
        ([document.kind.label(lang), document.title] + (document.kind == .course ? [] : [place(lang)])).joined(separator: ", ")
    }
}

extension SearchDocument.Kind {
    var symbol: String {
        switch self {
        case .section: "text.alignleft"
        case .exercise: "chevron.left.forwardslash.chevron.right"
        case .question: "questionmark.circle"
        case .glossary: "character.book.closed"
        case .reading: "book"
        case .checkpoint: "flag.checkered"
        case .note: "note.text"
        case .course: "square.grid.2x2"
        case .overview: "house"
        case .tool: "wrench.and.screwdriver"
        }
    }

    func label(_ lang: AppLanguage) -> String {
        switch self {
        case .section: lang.t("Section", "Seção")
        case .exercise: lang.t("Exercise", "Exercício")
        case .question: lang.t("Question", "Pergunta")
        case .glossary: lang.t("Glossary", "Glossário")
        case .reading: lang.t("Reading", "Leitura")
        case .checkpoint: lang.t("Checkpoint", "Checkpoint")
        case .note: lang.t("Note", "Anotação")
        case .course: lang.t("Course", "Curso")
        case .overview: lang.t("Screen", "Tela")
        case .tool: lang.t("Lab", "Laboratório")
        }
    }
}
