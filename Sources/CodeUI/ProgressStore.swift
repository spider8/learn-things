import Foundation
import LearnCore
import LearnUI
import Observation
import CodeCore

/// O que fica salvo de cada exercício.
struct ExerciseProgress: Codable, Equatable {
    /// O código do aluno; sem ele, vale o código inicial.
    var code: String?
    var solved = false
    var passed = 0
    var total = 0
    var hintsShown = 0
    var sawSolution = false
    /// Nos exercícios de previsão, o `id` da opção respondida.
    var prediction: String?

    init() {}

    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = try c.decodeIfPresent(String.self, forKey: .code)
        solved = try c.decodeIfPresent(Bool.self, forKey: .solved) ?? false
        passed = try c.decodeIfPresent(Int.self, forKey: .passed) ?? 0
        total = try c.decodeIfPresent(Int.self, forKey: .total) ?? 0
        hintsShown = try c.decodeIfPresent(Int.self, forKey: .hintsShown) ?? 0
        sawSolution = try c.decodeIfPresent(Bool.self, forKey: .sawSolution) ?? false
        prediction = try c.decodeIfPresent(String.self, forKey: .prediction)
    }
}

struct SavedState: Codable {
    var exercises: [String: ExerciseProgress] = [:]
    var lastRoute: String?
    /// Os capítulos lidos até o fim.
    var chapters: Set<String> = []
    /// O código do Rascunho; no Shell, também a entrada padrão e os argumentos dele.
    var playground: String?
    var playgroundInput: String?
    var playgroundArguments: String?
    /// O projeto inteiro do Rascunho do Rust (vários arquivos, stdin, Cargo), guardado como veio:
    /// só o Rascunho do Rust sabe ler.
    var playgroundWorkspace: JSONValue?

    init() {}

    /// Campo que falta no arquivo fica com o valor padrão: o progresso de uma versão anterior
    /// do app continua valendo quando o estado ganha campos novos.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        exercises = try c.decodeIfPresent([String: ExerciseProgress].self, forKey: .exercises) ?? [:]
        lastRoute = try c.decodeIfPresent(String.self, forKey: .lastRoute)
        chapters = try c.decodeIfPresent(Set<String>.self, forKey: .chapters) ?? []
        playground = try c.decodeIfPresent(String.self, forKey: .playground)
        playgroundInput = try c.decodeIfPresent(String.self, forKey: .playgroundInput)
        playgroundArguments = try c.decodeIfPresent(String.self, forKey: .playgroundArguments)
        playgroundWorkspace = try c.decodeIfPresent(JSONValue.self, forKey: .playgroundWorkspace)
    }
}

/// Progresso em ~/Library/Application Support/LearnThings/<curso>/, um arquivo por idioma: o
/// código do aluno é escrito sobre o arquivo inicial daquele idioma, com os nomes dele. O
/// português ficou com o nome de sempre, `progresso.json`, e o inglês é `progress-en.json`.
@MainActor
@Observable
package final class ProgressStore {
    private(set) var state: SavedState
    private var url: URL
    @ObservationIgnored private var saveTask: Task<Void, Never>?

    init(url: URL) {
        self.url = url
        state = Self.read(url)
    }

    static func defaultURL(for course: CourseID, language: AppLanguage) -> URL {
        LearnResources.supportDirectory(for: course).appendingPathComponent(language.t("progress-en.json", "progresso.json"))
    }

    private static func read(_ url: URL) -> SavedState {
        guard let data = try? Data(contentsOf: url), let saved = try? JSONDecoder().decode(SavedState.self, from: data) else {
            return SavedState()
        }
        return saved
    }

    /// Troca de arquivo na troca de idioma. O que estava para ser gravado no arquivo anterior é
    /// gravado agora: a gravação adiada seria cancelada pela primeira do arquivo novo.
    func switchFile(to next: URL) {
        guard next != url else { return }
        if saveTask != nil {
            saveTask?.cancel()
            saveTask = nil
            Self.write(state, to: url)
        }
        url = next
        state = Self.read(next)
    }

    func progress(_ id: String) -> ExerciseProgress { state.exercises[id] ?? ExerciseProgress() }

    func update(_ id: String, _ change: (inout ExerciseProgress) -> Void) {
        var p = progress(id)
        change(&p)
        guard p != state.exercises[id] else { return }
        state.exercises[id] = p
        scheduleSave()
    }

    var lastRoute: String? {
        get { state.lastRoute }
        set {
            guard newValue != state.lastRoute else { return }
            state.lastRoute = newValue
            scheduleSave()
        }
    }

    package var playground: String? {
        get { state.playground }
        set {
            guard newValue != state.playground else { return }
            state.playground = newValue
            scheduleSave()
        }
    }

    var playgroundInput: String? {
        get { state.playgroundInput }
        set {
            guard newValue != state.playgroundInput else { return }
            state.playgroundInput = newValue
            scheduleSave()
        }
    }

    var playgroundArguments: String? {
        get { state.playgroundArguments }
        set {
            guard newValue != state.playgroundArguments else { return }
            state.playgroundArguments = newValue
            scheduleSave()
        }
    }

    /// O projeto do Rascunho do Rust e, junto, o código do `main.rs` dele em `playground`, que é
    /// o que as versões antigas liam.
    package func setPlaygroundWorkspace(_ workspace: JSONValue?, mainCode: String?) {
        guard workspace != state.playgroundWorkspace else { return }
        state.playgroundWorkspace = workspace
        state.playground = mainCode
        scheduleSave()
    }

    package var playgroundWorkspace: JSONValue? { state.playgroundWorkspace }

    func isRead(_ chapter: String) -> Bool { state.chapters.contains(chapter) }

    func markRead(_ chapter: String) {
        guard state.chapters.insert(chapter).inserted else { return }
        scheduleSave()
    }

    func resetAll() {
        state = SavedState()
        scheduleSave()
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [state, url] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            Self.write(state, to: url)
            self.saveTask = nil
        }
    }

    private static func write(_ state: SavedState, to url: URL) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(state) { try? data.write(to: url, options: .atomic) }
    }
}
