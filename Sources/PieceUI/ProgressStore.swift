import Foundation
import LearnCore
import Observation
import PieceCore

/// O progresso de um curso de peças, um arquivo por idioma em
/// `~/Library/Application Support/LearnThings/<curso>/`: `progress-en.json` em inglês e
/// `progresso.json` em português. O que foi resolvido e lido vale nos dois (`SharedProgress`).
///
/// O curso guarda o que é só dele em `extras`, com chaves próprias e um valor inicial para cada
/// uma (`defaults`), e lê pelo nome numa extensão desta classe.
@MainActor
@Observable
package final class PieceProgressStore {
    private(set) var state: PieceState
    @ObservationIgnored private let file: BilingualProgressFile<PieceState>
    @ObservationIgnored private let defaults: [String: JSONValue]

    package init(url: URL, defaults: [String: JSONValue] = [:]) {
        file = BilingualProgressFile(url: url)
        self.defaults = defaults
        state = Self.loaded(from: file, defaults: defaults)
    }

    nonisolated package static func defaultURL(for course: CourseID, language: AppLanguage) -> URL {
        ProgressFile<PieceState>.url(for: course, language: language)
    }

    /// O que falta no arquivo fica com o valor inicial, e assim toda gravação tem as mesmas chaves.
    private static func loaded(from file: BilingualProgressFile<PieceState>, defaults: [String: JSONValue]) -> PieceState {
        var state = file.load(orElse: PieceState())
        state.extras.merge(defaults) { saved, _ in saved }
        return state
    }

    /// Grava o que estiver pendente e passa a usar outro arquivo de progresso. `keeping` são os campos que não
    /// são de um idioma, como as peças em uso e a página aberta: valem como estão na tela.
    package func switchFile(to nextURL: URL, keeping keys: [String] = []) {
        let kept = state.extras.filter { keys.contains($0.key) }
        file.move(to: nextURL)
        state = Self.loaded(from: file, defaults: defaults)
        kept.forEach(setExtra)
    }

    package func flush() { file.flush() }

    func hasCodeInOtherLanguage(_ id: String) -> Bool { file.hasCodeInOtherLanguage(id) }

    package func progress(_ id: String) -> CheckpointProgress { state.checkpoints[id] ?? CheckpointProgress() }

    package func update(_ id: String, _ change: (inout CheckpointProgress) -> Void) {
        var p = progress(id)
        change(&p)
        guard p != state.checkpoints[id] else { return }
        state.checkpoints[id] = p
        scheduleSave()
    }

    /// As peças do aluno que o laboratório usa em Minhas peças, na ordem dos checkpoints: a última
    /// versão de cada uma que passou em todos os testes.
    package func minePieces(_ checkpoints: [Checkpoint]) -> [MinePiece] {
        checkpoints.compactMap { $0.minePiece(progress($0.id)) }
    }

    /// Já há algo feito no curso: uma peça mexida ou uma leitura terminada.
    package var hasStarted: Bool { !state.checkpoints.isEmpty || !state.readings.isEmpty }

    package var lastRoute: String? {
        get { state.lastRoute }
        set {
            guard newValue != state.lastRoute else { return }
            state.lastRoute = newValue
            scheduleSave()
        }
    }

    package func isRead(_ reading: String) -> Bool { state.readings.contains(reading) }

    package func markRead(_ reading: String) {
        guard state.readings.insert(reading).inserted else { return }
        scheduleSave()
    }

    package func toggleRead(_ reading: String) {
        if state.readings.contains(reading) {
            state.readings.remove(reading)
        } else {
            state.readings.insert(reading)
        }
        scheduleSave()
    }

    /// Um campo do curso, pelo nome.
    package func extra(_ key: String) -> JSONValue? { state.extras[key] }

    /// O mesmo campo no arquivo do outro idioma.
    package func extraInOtherLanguage(_ key: String) -> JSONValue? { file.inOtherLanguage?.extras[key] }

    package func setExtra(_ key: String, _ value: JSONValue) {
        guard state.extras[key] != value else { return }
        state.extras[key] = value
        scheduleSave()
    }

    package func resetAll() {
        state = PieceState(extras: defaults)
        scheduleSave()
    }

    private func scheduleSave() { file.save(state) }
}
