import AppKit
import LearnCore
import LearnUI
import SwiftUI
import UniformTypeIdentifiers

/// File ▸ Export bookmarks and notes…: the `NotesExport` Markdown, saved where the learner chooses.
@MainActor
enum NotesExporter {
    static func run(_ library: Library) {
        let panel = NSSavePanel()
        let now = Date.now
        panel.nameFieldStringValue = NotesExport.fileName(language: library.language, date: now)
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.canCreateDirectories = true
        let save: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, let url = panel.url else { return }
            let text = NotesExport.markdown(library.notes.all, places: library.placeLists, courses: Courses.ids,
                                            language: library.language, date: now)
            do {
                try text.write(to: url, atomically: true, encoding: .utf8)
            } catch {
                NSAlert(error: error).runModal()
            }
        }
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window, completionHandler: save)
        } else {
            save(panel.runModal())
        }
    }
}

/// The courses' bookmarks and notes, by course, most recently edited first. A screen's bookmarked
/// sections come right below it.
struct NotesPage: View {
    enum Filter: Hashable, CaseIterable {
        case all, bookmarks, notes
    }

    /// A list row: the screen (bookmarked or annotated) or a section bookmarked on it.
    enum Row: Identifiable {
        case page(NotedPage)
        case section(NotedPage, String)

        var page: NotedPage {
            switch self { case .page(let page), .section(let page, _): page }
        }

        var id: String {
            switch self {
            case .page(let page): page.id
            case .section(let page, let anchor): page.id + "#" + anchor
            }
        }
    }

    static func rows(_ pages: [NotedPage], filter: Filter) -> [Row] {
        pages.flatMap { page -> [Row] in
            let note = page.note
            let shows = switch filter {
            case .all: note.bookmarked || note.hasText
            case .bookmarks: note.bookmarked
            case .notes: note.hasText
            }
            let sections = filter == .notes ? [] : note.sections.map { Row.section(page, $0) }
            return (shows ? [.page(page)] : []) + sections
        }
    }

    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    @State private var filter = Filter.all

    var body: some View {
        let lang = library.language
        let rows = Self.rows(library.notes.all, filter: filter)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(lang.t("Bookmarks and Notes", "Marcadores e notas"))
                        .font(Theme.pageTitle(scale))
                        .foregroundStyle(Theme.text)
                    Text(lang.t(
                        "The pages and sections you bookmarked and what you wrote about them, in every course. Your notes are yours: resetting a course keeps them.",
                        "As telas e seções que você marcou e o que escreveu sobre elas, em todos os cursos. As anotações são suas: zerar um curso não as apaga."))
                        .font(Theme.scaled(15, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if library.notes.pages.isEmpty {
                    ContentUnavailableView(
                        lang.t("No bookmarks or notes yet", "Nenhum marcador ou anotação ainda"),
                        systemImage: "bookmark",
                        description: Text(lang.t(
                            "In a course, press ⌘D to bookmark the page you're on, or ⌥⌘N to write a note about it. A section is bookmarked from the button next to its title.",
                            "Num curso, aperte ⌘D para marcar a tela em que está, ou ⌥⌘N para escrever uma anotação sobre ela. Uma seção se marca pelo botão ao lado do título dela."))
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)
                } else {
                    Picker(lang.t("Show", "Mostrar"), selection: $filter) {
                        Text(lang.t("All", "Tudo")).tag(Filter.all)
                        Text(lang.t("Bookmarks", "Marcadores")).tag(Filter.bookmarks)
                        Text(lang.t("Notes", "Anotações")).tag(Filter.notes)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    if rows.isEmpty {
                        Text(filter == .bookmarks
                             ? lang.t("Nothing bookmarked.", "Nada marcado.")
                             : lang.t("No notes written.", "Nenhuma anotação escrita."))
                            .font(Theme.scaled(14, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(Theme.secondary)
                    }
                    let counts = Courses.ids.map { course in (course: course, count: rows.count { $0.page.course == course }) }
                    CourseSections(counts: counts.filter { $0.count > 0 }) { course in
                        CardRows(items: rows.filter { $0.page.course == course }, inset: 16) { row in
                            switch row {
                            case .page(let page): NoteRow(page: page)
                            case .section(let page, let anchor): SectionRow(page: page, anchor: anchor)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .padding(.bottom, 32)
            .frame(maxWidth: Theme.overviewGridMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { NotesExporter.run(library) } label: {
                    Label(lang.t("Export…", "Exportar…"), systemImage: "square.and.arrow.up")
                }
                .help(lang.t("Export bookmarks and notes to a Markdown file (⇧⌘E)", "Exportar marcadores e notas num arquivo Markdown (⇧⌘E)"))
                .disabled(library.notes.pages.isEmpty)
            }
        }
    }
}

/// A bookmarked or annotated screen: opens the screen in the course; right-click removes the
/// bookmark or deletes the note. A screen the course no longer knows shows the route in gray and
/// doesn't open.
private struct NoteRow: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    @State private var hovered = false
    @State private var confirmingDelete = false
    let page: NotedPage

    /// "2 hours ago" within the last week; after that, the date, with the year only if it isn't this one.
    static func edited(_ date: Date, _ lang: AppLanguage, now: Date = .now) -> String {
        if now.timeIntervalSince(date) < 7 * 86_400 {
            return date.formatted(.relative(presentation: .named).locale(lang.locale))
        }
        let calendar = Calendar.current
        let style = Date.FormatStyle.dateTime.month(.abbreviated).day().locale(lang.locale)
        return date.formatted(calendar.isDate(date, equalTo: now, toGranularity: .year) ? style : style.year())
    }

    var body: some View {
        let lang = library.language
        let notes = library.notes
        let place = library.place(page.course, page.route)
        let opens = place != nil
        Button { if opens { library.open(page.course, route: page.route) } } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: page.note.bookmarked ? "bookmark.fill" : "note.text")
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(page.note.bookmarked ? Color.accentColor : Theme.tertiary)
                    .frame(width: 16)
                    .padding(.top, 2)
                    .accessibilityLabel(page.note.bookmarked ? lang.t("Bookmarked", "Marcada") : lang.t("Note", "Anotação"))
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(place?.title ?? page.route)
                            .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .medium))
                            .foregroundStyle(opens ? Theme.text : Theme.secondary)
                            .lineLimit(1)
                        if let where_ = place?.place {
                            Text(where_)
                                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                                .foregroundStyle(Theme.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 12)
                        Text(Self.edited(page.note.modified, lang))
                            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(Theme.tertiary)
                            .fixedSize()
                    }
                    if page.note.hasText {
                        Text(page.note.text.trimmingCharacters(in: .whitespacesAndNewlines))
                            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(Theme.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.tertiary)
                    .opacity(opens ? 1 : 0)
                    .padding(.top, 3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(hovered && opens ? Theme.selection : .clear, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
            .padding(.horizontal, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // No `disabled`: a screen the course no longer knows still needs the right-click.
        .onHover { hovered = $0 }
        .help(opens ? lang.t("Opens it in the \(page.course.title(lang)) course", "Abre no curso de \(page.course.title(lang))")
                    : lang.t("The course no longer has this page", "O curso não tem mais esta tela"))
        .accessibilityElement(children: .combine)
        .contextMenu {
            if page.note.bookmarked {
                Button(lang.t("Remove Bookmark", "Tirar marcador")) { notes.setBookmarked(false, page.course, page.route) }
            }
            if page.note.hasText {
                Button(lang.t("Delete Note…", "Apagar anotação…"), role: .destructive) { confirmingDelete = true }
            }
        }
        .confirmationDialog(lang.t("Delete this note?", "Apagar esta anotação?"), isPresented: $confirmingDelete) {
            Button(lang.t("Delete Note", "Apagar anotação"), role: .destructive) { notes.setText("", page.course, page.route) }
        } message: {
            Text(noteDeletionWarning(keepsBookmark: page.note.hasBookmark, lang))
        }
    }
}

/// A bookmarked section: its title, the screen as the place, and opens the screen scrolled to it. A
/// section the screen no longer has shows the anchor in gray and doesn't open.
private struct SectionRow: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    @State private var hovered = false
    let page: NotedPage
    let anchor: String

    var body: some View {
        let lang = library.language
        let place = library.place(page.course, page.route)
        let section = library.section(page.course, page.route, anchor)
        let opens = section != nil
        Button { if opens { library.open(page.course, route: page.route, section: anchor) } } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: "bookmark.fill")
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 16)
                    .accessibilityLabel(lang.t("Bookmarked section", "Seção marcada"))
                Text(section?.title ?? anchor)
                    .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .medium))
                    .foregroundStyle(opens ? Theme.text : Theme.secondary)
                    .lineLimit(1)
                Text(place?.title ?? page.route)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
                Spacer(minLength: 12)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.tertiary)
                    .opacity(opens ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(hovered && opens ? Theme.selection : .clear, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
            .padding(.horizontal, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(opens ? lang.t("Opens the section in the \(page.course.title(lang)) course", "Abre a seção no curso de \(page.course.title(lang))")
                    : lang.t("The page no longer has this section", "A tela não tem mais esta seção"))
        .accessibilityElement(children: .combine)
        .contextMenu {
            Button(lang.t("Remove Bookmark", "Tirar marcador")) { library.notes.toggleSection(anchor, page.course, page.route) }
        }
    }
}
