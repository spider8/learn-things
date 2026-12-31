import Foundation
import LearnCore
import Observation
import PieceCore

/// A piece course's progress, one file per language in `~/Library/Application
/// Support/LearnThings/<curso>/`: `progress-en.json` in English and `progresso.json` in Portuguese.
/// What was solved and read counts in both (`SharedProgress`).
///
/// The course keeps what's only its own in `extras`, with its own keys and an initial value for
/// each (`defaults`), and reads it by name in an extension of this class.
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

    /// Whatever is missing in the file keeps the initial value, so every save has the same keys.
    private static func loaded(from file: BilingualProgressFile<PieceState>, defaults: [String: JSONValue]) -> PieceState {
        var state = file.load(orElse: PieceState())
        state.extras.merge(defaults) { saved, _ in saved }
        return state
    }

    /// Writes whatever is pending and switches to another progress file. `keeping` are the fields
    /// that don't belong to a language, like the pieces in use and the open page: they stay as they
    /// are on screen.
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

    /// The learner's pieces that the lab uses in My pieces, in checkpoint order: the last version
    /// of each one that passed all tests.
    package func minePieces(_ checkpoints: [Checkpoint]) -> [MinePiece] {
        checkpoints.compactMap { $0.minePiece(progress($0.id)) }
    }

    /// Something has already been done in the course: a piece worked on or a reading finished.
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

    /// A course field, by name.
    package func extra(_ key: String) -> JSONValue? { state.extras[key] }

    /// The same field in the other language's file.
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
