import AppKit
import LearnCore
import LearnUI
import SwiftUI
import UniformTypeIdentifiers

/// Arquivo ▸ Exportar marcadores e notas…: o Markdown de `NotesExport`, salvo onde o aluno
/// escolher.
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

/// Os marcadores e as anotações dos seis cursos, por curso, a editada mais recentemente primeiro.
/// As seções marcadas de uma tela vêm logo abaixo dela.
struct NotesPage: View {
    enum Filter: Hashable, CaseIterable {
        case all, bookmarks, notes
    }

    /// Uma linha da lista: a tela (marcada ou anotada) ou uma seção marcada nela.
    enum Row: Identifiable {
        case page(NotedPage)
        case section(NotedPage, String)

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
                    ForEach(Courses.ids) { course in
                        let mine = rows.filter {
                            switch $0 { case .page(let page), .section(let page, _): page.course == course }
                        }
                        if !mine.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 8) {
                                    CourseBadge(course, size: 20)
                                    Text(course.title(lang))
                                        .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .semibold))
                                    Text("\(mine.count)")
                                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                                        .monospacedDigit()
                                        .foregroundStyle(Theme.secondary)
                                }
                                NoteList(rows: mine)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .padding(.bottom, 32)
            .frame(maxWidth: Theme.overviewMaxWidth, alignment: .leading)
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

private struct NoteList: View {
    let rows: [NotesPage.Row]

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 { Divider().padding(.leading, 16) }
                switch row {
                case .page(let page): NoteRow(page: page)
                case .section(let page, let anchor): SectionRow(page: page, anchor: anchor)
                }
            }
        }
        .padding(.vertical, 4)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(Theme.hairline))
    }
}

/// Uma tela marcada ou anotada: abre a tela no curso; o clique direito tira o marcador ou apaga a
/// anotação. Uma tela que o curso não conhece mais mostra a rota em cinza e não abre.
private struct NoteRow: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    @State private var hovered = false
    @State private var confirmingDelete = false
    let page: NotedPage

    /// "há 2 horas" na última semana; depois, a data, com o ano só se não for este.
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
        // Sem `disabled`: uma tela que o curso não conhece mais ainda precisa do clique direito.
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
            Text(lang.t("The text can't be recovered.", "O texto não volta."))
        }
    }
}

/// Uma seção marcada: o título dela, a tela como lugar, e abre a tela rolada até ela. Uma seção
/// que a tela não tem mais mostra a âncora em cinza e não abre.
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
