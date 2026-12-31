import LearnCore
import LearnUI
import SwiftUI

/// The open screen's bookmark and note, in the course toolbar. Clicking opens the popover; the
/// filled symbol says the screen has a bookmark, the dot, that it has a note.
struct NoteButton: View {
    @Environment(Library.self) private var library
    let course: CourseID
    let route: String

    var body: some View {
        @Bindable var library = library
        let lang = library.language
        let note = library.notes.note(course, route)
        let bookmarked = note?.bookmarked == true
        let written = note?.hasText == true
        Button { library.editingNote.toggle() } label: {
            Label(lang.t("Bookmark and Note", "Marcador e anotação"), systemImage: bookmarked ? "bookmark.fill" : "bookmark")
                .overlay(alignment: .topTrailing) {
                    if written {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 6, height: 6)
                            .offset(x: 4, y: -2)
                            .accessibilityHidden(true)
                    }
                }
        }
        .labelStyle(.iconOnly)
        .help(lang.t("Bookmark and note for this page (⌥⌘N)", "Marcador e anotação desta tela (⌥⌘N)"))
        .accessibilityValue([bookmarked ? lang.t("bookmarked", "marcada") : nil, written ? lang.t("has a note", "tem anotação") : nil]
            .compactMap { $0 }.joined(separator: ", "))
        .popover(isPresented: $library.editingNote, arrowEdge: .bottom) {
            NoteEditor(course: course, route: route)
                .environment(library)
        }
    }
}

/// The popover: the screen title, the bookmark, the sections bookmarked on it and the text, saved
/// as you type.
private struct NoteEditor: View {
    @Environment(Library.self) private var library
    @State private var text = ""
    @State private var confirmingDelete = false
    @FocusState private var editing: Bool
    let course: CourseID
    let route: String

    var body: some View {
        let lang = library.language
        let notes = library.notes
        let note = notes.note(course, route)
        let place = library.place(course, route)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(place?.title ?? route)
                        .font(.headline)
                        .lineLimit(2)
                    if let where_ = place?.place {
                        Text(where_)
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondary)
                    }
                }
                Spacer(minLength: 8)
                CourseBadge(course, size: 20)
            }
            Toggle(lang.t("Bookmark", "Marcador"), isOn: Binding(
                get: { notes.note(course, route)?.bookmarked == true },
                set: { notes.setBookmarked($0, course, route) }
            ))
            .toggleStyle(.checkbox)
            if let sections = note?.sections, !sections.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(lang.t("Bookmarked sections", "Seções marcadas"))
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondary)
                    ForEach(sections, id: \.self) { anchor in
                        let section = library.section(course, route, anchor)
                        Button {
                            library.editingNote = false
                            library.open(course, route: route, section: anchor)
                        } label: {
                            Label(section?.title ?? anchor, systemImage: "bookmark.fill")
                                .lineLimit(1)
                        }
                        .buttonStyle(.link)
                        .disabled(section == nil)
                        .help(lang.t("Scroll to this section", "Rolar até esta seção"))
                    }
                }
            }
            // The box grows with the text: the invisible copy is what measures, with the same
            // margin as the editor.
            Text(text + "\n")
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 140, maxHeight: 420, alignment: .topLeading)
                .hidden()
                .overlay {
                    TextEditor(text: $text)
                        .font(.body)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .focused($editing)
                        .accessibilityLabel(lang.t("Note", "Anotação"))
                }
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
                .overlay(alignment: .topLeading) {
                    if text.isEmpty {
                        Text(lang.t("A note for yourself about this page", "Uma anotação sua sobre esta tela"))
                            .foregroundStyle(Theme.tertiary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .allowsHitTesting(false)
                    }
                }
                .onChange(of: text) { _, next in notes.setText(next, course, route) }
            HStack {
                if let note, note.hasText {
                    Text(lang.t("Edited ", "Editada ") + note.modified.formatted(.relative(presentation: .named).locale(lang.locale)))
                        .font(.caption)
                        .foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 8)
                Button(lang.t("Delete Note", "Apagar anotação"), role: .destructive) { confirmingDelete = true }
                    .disabled(note?.hasText != true)
            }
        }
        .padding(16)
        .frame(width: 340)
        .onAppear {
            text = note?.text ?? ""
            editing = true
        }
        .confirmationDialog(lang.t("Delete this note?", "Apagar esta anotação?"), isPresented: $confirmingDelete) {
            Button(lang.t("Delete Note", "Apagar anotação"), role: .destructive) { text = "" }
        } message: {
            Text(noteDeletionWarning(keepsBookmark: note?.hasBookmark == true, lang))
        }
    }
}

/// What the note deletion dialog says, in the popover and in Bookmarks and notes.
func noteDeletionWarning(keepsBookmark: Bool, _ lang: AppLanguage) -> String {
    let lost = lang.t("The text can't be recovered.", "O texto não volta.")
    return keepsBookmark ? lost + " " + lang.t("The bookmark stays.", "O marcador fica.") : lost
}
