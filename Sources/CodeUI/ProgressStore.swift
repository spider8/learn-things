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
    /// O que o aluno escreveu refazendo o exercício na revisão, enquanto ela não tem resultado.
    var review: ReviewDraft?

    /// O conceito do exercício conta o que há para descobrir ("a variável do laço é nova a cada
    /// volta"): só aparece depois que o aluno respondeu.
    var showsConcept: Bool { solved || sawSolution || prediction != nil }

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
        review = try c.decodeIfPresent(ReviewDraft.self, forKey: .review)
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
    /// O Rascunho que o outro idioma tinha na última troca que o trouxe para cá, resumido: se ele continua assim lá,
    /// ninguém mexeu, e na volta o de lá acompanha o daqui.
    var playgroundCarried: String?
    /// O aluno confirmou que o que tinha escrito no Rascunho dava lugar a um exemplo: ele vale como escolha dele, e o
    /// código do outro idioma não o cobre.
    var playgroundChosen: Bool?
    var hasEnglishNames = true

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
        playgroundCarried = try c.decodeIfPresent(String.self, forKey: .playgroundCarried)
        playgroundChosen = try c.decodeIfPresent(Bool.self, forKey: .playgroundChosen)
        hasEnglishNames = try c.decodeIfPresent(Bool.self, forKey: .hasEnglishNames) ?? false
    }
}

extension SavedState: RenamableProgress {
    mutating func renameCode(_ rename: (_ code: String, _ item: String) -> String) {
        for (id, saved) in exercises {
            exercises[id]?.code = saved.code.map { rename($0, id) }
            if let draft = saved.review { exercises[id]?.review?.code = rename(draft.code, id) }
        }
    }
}

extension SavedState: BilingualProgress {
    func hasCode(_ id: String) -> Bool { exercises[id]?.code != nil }

    var shared: SharedProgress {
        get {
            SharedProgress(items: exercises.mapValues {
                .init(solved: $0.solved, hintsShown: $0.hintsShown, sawSolution: $0.sawSolution, prediction: $0.prediction)
            }, read: chapters)
        }
        set {
            for id in Set(exercises.keys).union(newValue.items.keys) {
                let new = newValue.items[id] ?? .init()
                var entry = exercises[id] ?? ExerciseProgress()
                // Zerado no outro idioma: a contagem de testes daqui também recomeça.
                if entry.solved, !new.solved { (entry.passed, entry.total) = (0, 0) }
                entry.solved = new.solved
                entry.hintsShown = new.hintsShown
                entry.sawSolution = new.sawSolution
                entry.prediction = new.prediction
                exercises[id] = entry
            }
            chapters = newValue.read
        }
    }
}

/// Progresso em ~/Library/Application Support/LearnThings/<curso>/, um arquivo por idioma: o
/// código do aluno é escrito sobre o arquivo inicial daquele idioma, com os nomes dele. O que foi
/// resolvido e lido vale nos dois (`SharedProgress`).
@MainActor
@Observable
package final class ProgressStore {
    private(set) var state: SavedState
    @ObservationIgnored private let file: BilingualProgressFile<SavedState>

    init(url: URL, course: CourseID? = nil) {
        file = BilingualProgressFile(url: url, course: course)
        state = file.load(orElse: SavedState())
    }

    nonisolated static func defaultURL(for course: CourseID, language: AppLanguage) -> URL {
        ProgressFile<SavedState>.url(for: course, language: language)
    }

    /// Troca de arquivo na troca de idioma, gravando antes o que estava pendente no anterior.
    func switchFile(to next: URL) {
        guard next != file.url else { return }
        file.move(to: next)
        state = file.load(orElse: SavedState())
    }

    func flush() { file.flush() }

    func hasCodeInOtherLanguage(_ id: String) -> Bool { file.hasCodeInOtherLanguage(id) }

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

    /// O projeto do Rascunho do Rust.
    package func setPlaygroundWorkspace(_ workspace: JSONValue?) {
        guard workspace != state.playgroundWorkspace else { return }
        state.playgroundWorkspace = workspace
        scheduleSave()
    }

    package var playgroundWorkspace: JSONValue? { state.playgroundWorkspace }

    package var playgroundCarried: String? {
        get { state.playgroundCarried }
        set {
            guard newValue != state.playgroundCarried else { return }
            state.playgroundCarried = newValue
            scheduleSave()
        }
    }

    package var playgroundChosen: Bool {
        get { state.playgroundChosen ?? false }
        set {
            guard newValue != playgroundChosen else { return }
            state.playgroundChosen = newValue
            scheduleSave()
        }
    }

    func isRead(_ chapter: String) -> Bool { state.chapters.contains(chapter) }

    func markRead(_ chapter: String) {
        guard state.chapters.insert(chapter).inserted else { return }
        scheduleSave()
    }

    func toggleRead(_ chapter: String) {
        if state.chapters.contains(chapter) {
            state.chapters.remove(chapter)
        } else {
            state.chapters.insert(chapter)
        }
        scheduleSave()
    }

    func resetAll() {
        state = SavedState()
        scheduleSave()
    }

    private func scheduleSave() { file.save(state) }
}
