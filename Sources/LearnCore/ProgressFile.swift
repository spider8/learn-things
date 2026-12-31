import Foundation

/// The JSON file with a course's progress. It saves with a small delay, so that typing doesn't
/// write to disk on every keystroke; `flush` writes right away whatever is pending, and the course
/// calls it when switching language and when the app is about to quit.
@MainActor
public final class ProgressFile<State: Codable> {
    public private(set) var url: URL
    private let course: CourseID?
    private var pending: State?
    private var timer: Task<Void, Never>?
    /// Called after each save, with what was saved.
    var didWrite: ((State) -> Void)?

    /// With `course`, code from before the English names is renamed on open (`CodeRenames`).
    public init(url: URL, course: CourseID? = nil) {
        self.url = url
        self.course = course
    }

    /// A course's file in a language. Portuguese kept the usual name, `progresso.json`, and English
    /// is `progress-en.json`.
    nonisolated public static func url(for course: CourseID, language: AppLanguage) -> URL {
        LearnResources.supportDirectory(for: course).appendingPathComponent(language.t("progress-en.json", "progresso.json"))
    }

    /// The same progress in the other language, next to this one. A file with another name (the one
    /// for `-test`) has no twin.
    nonisolated static func twin(of url: URL) -> URL? {
        let names = ["progresso.json": "progress-en.json", "progress-en.json": "progresso.json"]
        return names[url.lastPathComponent].map { url.deletingLastPathComponent().appendingPathComponent($0) }
    }

    /// What is saved, or `nil` if there is no file yet. A file that doesn't decode is renamed
    /// before the course starts over from zero: the first save doesn't erase progress someone may
    /// still recover by hand.
    public func load() -> State? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let state = try? JSONDecoder().decode(State.self, from: data) { return withEnglishNames(state, from: data) }
        let stamp = Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false))
            .replacingOccurrences(of: ":", with: "")
        let aside = url.deletingPathExtension().appendingPathExtension("unreadable-\(stamp).json")
        try? FileManager.default.moveItem(at: url, to: aside)
        return nil
    }

    /// Portuguese stays in `progresso.json`, and so does SQL in both languages. The file as it was
    /// stays beside it, in `progresso.before-english-names.json`.
    private func withEnglishNames(_ state: State, from data: Data) -> State {
        guard let course, url.lastPathComponent == "progresso.json", var old = state as? any RenamableProgress, !old.hasEnglishNames,
              let renames = CodeRenames(for: course) else { return state }
        var changed = false
        old.renameCode { code, item in
            let new = renames.rename(code, in: item)
            if new != code { changed = true }
            return new
        }
        old.hasEnglishNames = true
        guard let state = old as? State else { return state }
        let backup = url.deletingPathExtension().appendingPathExtension("before-english-names.json")
        if changed, !FileManager.default.fileExists(atPath: backup.path) { try? data.write(to: backup) }
        save(state)
        return state
    }

    public func save(_ state: State) {
        pending = state
        timer?.cancel()
        timer = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            self?.flush()
        }
    }

    public func flush() {
        timer?.cancel()
        timer = nil
        guard let state = pending else { return }
        pending = nil
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: url, options: .atomic)
            didWrite?(state)
        }
    }

    /// Writes whatever is pending to the current file and switches to another.
    public func move(to next: URL) {
        flush()
        url = next
    }
}
