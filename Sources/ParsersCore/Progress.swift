import Foundation
import LearnCore
import Observation

/// O que fica salvo de cada exercício.
package struct ExerciseProgress: Codable, Equatable {
    package var code: String?
    package var solved = false
    package var passed = 0
    package var total = 0
    package var hintsShown = 0
    package var tryInput: String?
    package var sawSolution = false
    /// O rascunho da revisão pendente. Opcional: um progresso de antes dele continua abrindo.
    package var review: ReviewDraft?

    package init() {}
}

package struct SavedState: Codable {
    package var exercises: [String: ExerciseProgress] = [:]
    package var visitedChapters: Set<String> = []
    package var autoRun = true
    package var lastRoute: String?
    /// O calc.gram editado na tela Gramática; nil é o original.
    package var grammar: String?
    /// Telas abertas por último, a mais recente primeiro.
    package var recent: [Visit] = []
    package var hasEnglishNames = true

    package struct Visit: Codable, Equatable {
        package let route: String
        package let at: Date
    }

    package init() {}

    /// Campo que falta no arquivo fica com o valor padrão: um progresso salvo por uma versão
    /// anterior do app continua valendo quando o estado ganha campos novos.
    package init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        exercises = try c.decodeIfPresent([String: ExerciseProgress].self, forKey: .exercises) ?? [:]
        visitedChapters = try c.decodeIfPresent(Set<String>.self, forKey: .visitedChapters) ?? []
        autoRun = try c.decodeIfPresent(Bool.self, forKey: .autoRun) ?? true
        lastRoute = try c.decodeIfPresent(String.self, forKey: .lastRoute)
        grammar = try c.decodeIfPresent(String.self, forKey: .grammar)
        recent = try c.decodeIfPresent([Visit].self, forKey: .recent) ?? []
        hasEnglishNames = try c.decodeIfPresent(Bool.self, forKey: .hasEnglishNames) ?? false
    }
}

extension SavedState: RenamableProgress {
    package mutating func renameCode(_ rename: (_ code: String, _ item: String) -> String) {
        for (id, saved) in exercises {
            exercises[id]?.code = saved.code.map { rename($0, id) }
            if let draft = saved.review { exercises[id]?.review?.code = rename(draft.code, id) }
        }
    }
}

extension SavedState: BilingualProgress {
    package func hasCode(_ id: String) -> Bool { exercises[id]?.code != nil }

    package var shared: SharedProgress {
        get {
            SharedProgress(items: exercises.mapValues {
                .init(solved: $0.solved, hintsShown: $0.hintsShown, sawSolution: $0.sawSolution)
            }, read: visitedChapters)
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
                exercises[id] = entry
            }
            visitedChapters = newValue.read
        }
    }
}

/// Progresso em ~/Library/Application Support/LearnThings/parsers/, um arquivo por idioma. O que
/// foi resolvido e lido vale nos dois (`SharedProgress`).
///
/// Com `-test`, os arquivos dos dois idiomas ficam numa pasta temporária desta execução: o
/// progresso do aluno não é lido nem gravado.
@MainActor
@Observable
package final class ProgressStore {
    package private(set) var state: SavedState
    package private(set) var language: AppLanguage
    @ObservationIgnored private let directory: URL
    @ObservationIgnored private let file: BilingualProgressFile<SavedState>

    /// `directory` é a pasta do progresso de verdade; só os testes passam outra.
    package init(language: AppLanguage, launch: LaunchOptions, directory: URL = LearnResources.supportDirectory(for: .parsers)) {
        self.directory = launch.test == nil ? directory : LearnResources.temporary("parsers-progress-\(UUID().uuidString)")
        self.language = language
        file = BilingualProgressFile(url: Self.url(in: self.directory, language: language), course: .parsers)
        state = file.load(orElse: SavedState())
    }

    /// O mesmo nome de arquivo por idioma que `ProgressFile.url(for:language:)` usa.
    private static func url(in directory: URL, language: AppLanguage) -> URL {
        directory.appendingPathComponent(ProgressFile<SavedState>.url(for: .parsers, language: language).lastPathComponent)
    }

    /// O arquivo que está sendo gravado agora.
    package var fileURL: URL { file.url }

    /// Troca de arquivo na troca de idioma, gravando antes o que estava pendente no anterior.
    package func switchLanguage(to newLanguage: AppLanguage) {
        guard newLanguage != language else { return }
        language = newLanguage
        file.move(to: Self.url(in: directory, language: newLanguage))
        state = file.load(orElse: SavedState())
    }

    package func flush() { file.flush() }

    package func hasCodeInOtherLanguage(_ id: String) -> Bool { file.hasCodeInOtherLanguage(id) }

    package func progress(_ id: String) -> ExerciseProgress { state.exercises[id] ?? ExerciseProgress() }

    package func update(_ id: String, _ change: (inout ExerciseProgress) -> Void) {
        var p = progress(id)
        change(&p)
        guard p != state.exercises[id] else { return }
        state.exercises[id] = p
        scheduleSave()
    }

    package var autoRun: Bool {
        get { state.autoRun }
        set { state.autoRun = newValue; scheduleSave() }
    }

    /// Saves the active screen to reopen there; `recent` also lists it on the Overview.
    package func visit(_ routeKey: String, recent: Bool, at date: Date = .now) {
        state.lastRoute = routeKey
        if recent {
            state.recent.removeAll { $0.route == routeKey }
            state.recent.insert(SavedState.Visit(route: routeKey, at: date), at: 0)
            if state.recent.count > 6 { state.recent.removeLast(state.recent.count - 6) }
        }
        scheduleSave()
    }

    /// The calc.gram text; restoring the default stores nil.
    package var grammar: String {
        get { state.grammar ?? CalcGrammar.source(for: language) }
        set { state.grammar = newValue == CalcGrammar.source(for: language) ? nil : newValue; scheduleSave() }
    }

    package func setRead(_ chapter: String, _ read: Bool) {
        guard state.visitedChapters.contains(chapter) != read else { return }
        if read { state.visitedChapters.insert(chapter) } else { state.visitedChapters.remove(chapter) }
        scheduleSave()
    }

    package func resetAll() {
        state = SavedState()
        scheduleSave()
    }

    private func scheduleSave() { file.save(state) }
}
