import Foundation
import Observation

/// O marcador e a anotação de uma tela de curso, e as seções marcadas nela. Qualquer um pode
/// faltar; sem nenhum, a tela some do arquivo.
public struct PageNote: Codable, Equatable, Sendable {
    public var bookmarked: Bool
    /// As âncoras das seções marcadas (`CourseSection.id`), na ordem em que foram marcadas.
    public var sections: [String]
    public var text: String
    public var created: Date
    public var modified: Date

    /// A anotação conta como escrita quando tem algo além de espaços.
    public var hasText: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var isEmpty: Bool { !bookmarked && sections.isEmpty && !hasText }
    /// A tela ou alguma seção dela tem marcador: é o que a barra lateral do curso mostra.
    public var hasBookmark: Bool { bookmarked || !sections.isEmpty }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        bookmarked = try c.decodeIfPresent(Bool.self, forKey: .bookmarked) ?? false
        sections = try c.decodeIfPresent([String].self, forKey: .sections) ?? []
        text = try c.decodeIfPresent(String.self, forKey: .text) ?? ""
        created = try c.decodeIfPresent(Date.self, forKey: .created) ?? .distantPast
        modified = try c.decodeIfPresent(Date.self, forKey: .modified) ?? created
    }

    init(at date: Date) {
        bookmarked = false
        sections = []
        text = ""
        created = date
        modified = date
    }
}

/// Uma tela com marcador ou anotação, para as listas.
public struct NotedPage: Sendable, Equatable, Identifiable {
    public let course: CourseID
    public let route: String
    public let note: PageNote

    public var id: String { StudyLog.key(course, route) }
}

/// Os marcadores e as anotações dos nove cursos: `Application Support/LearnThings/notes.json`,
/// um arquivo só para os dois idiomas, porque as rotas são as mesmas. Zerar um curso não apaga
/// nada daqui.
@MainActor
@Observable
public final class PageNotes {
    struct State: Codable {
        var pages: [String: PageNote] = [:]

        init() {}

        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            pages = try c.decodeIfPresent([String: PageNote].self, forKey: .pages) ?? [:]
        }
    }

    /// Pela chave do diário: "sql/chapter:c20".
    public private(set) var pages: [String: PageNote]
    @ObservationIgnored private let file: ProgressFile<State>
    @ObservationIgnored private let now: () -> Date

    public init(url: URL, now: @escaping () -> Date = Date.init) {
        file = ProgressFile(url: url)
        pages = (file.load() ?? State()).pages.filter { !$0.value.isEmpty }
        self.now = now
    }

    nonisolated public static var defaultURL: URL {
        LearnResources.applicationSupport.appendingPathComponent("LearnThings/notes.json")
    }

    public func note(_ course: CourseID, _ route: String) -> PageNote? {
        pages[StudyLog.key(course, route)]
    }

    public func toggleBookmark(_ course: CourseID, _ route: String) {
        change(course, route) { $0.bookmarked.toggle() }
    }

    public func setBookmarked(_ bookmarked: Bool, _ course: CourseID, _ route: String) {
        guard note(course, route)?.bookmarked ?? false != bookmarked else { return }
        change(course, route) { $0.bookmarked = bookmarked }
    }

    public func toggleSection(_ anchor: String, _ course: CourseID, _ route: String) {
        change(course, route) { note in
            if let index = note.sections.firstIndex(of: anchor) { note.sections.remove(at: index) } else { note.sections.append(anchor) }
        }
    }

    /// As telas do curso com marcador na tela ou numa seção, pela rota.
    public func bookmarkedRoutes(_ course: CourseID) -> Set<String> {
        let prefix = course.rawValue + "/"
        return Set(pages.compactMap { key, note in
            key.hasPrefix(prefix) && note.hasBookmark ? String(key.dropFirst(prefix.count)) : nil
        })
    }

    /// O texto como foi digitado; só espaços conta como apagado.
    public func setText(_ text: String, _ course: CourseID, _ route: String) {
        guard note(course, route)?.text ?? "" != text else { return }
        change(course, route) { $0.text = text }
    }

    /// Quantas linhas a página Marcadores e notas tem: cada tela marcada ou anotada, e cada seção
    /// marcada.
    public var itemCount: Int {
        pages.values.reduce(0) { $0 + ($1.bookmarked || $1.hasText ? 1 : 0) + $1.sections.count }
    }

    /// As telas com marcador ou anotação, a editada mais recentemente primeiro.
    public var all: [NotedPage] {
        pages.compactMap { key, note in
            guard let slash = key.firstIndex(of: "/"), let course = CourseID(rawValue: String(key[..<slash])) else { return nil }
            return NotedPage(course: course, route: String(key[key.index(after: slash)...]), note: note)
        }
        .sorted { $0.note.modified != $1.note.modified ? $0.note.modified > $1.note.modified : $0.id < $1.id }
    }

    public func flush() { file.flush() }

    private func change(_ course: CourseID, _ route: String, _ edit: (inout PageNote) -> Void) {
        let key = StudyLog.key(course, route)
        let date = now()
        var note = pages[key] ?? PageNote(at: date)
        edit(&note)
        note.modified = date
        pages[key] = note.isEmpty ? nil : note
        var state = State()
        state.pages = pages
        file.save(state)
    }
}
