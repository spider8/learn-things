import CryptoKit
import Foundation
import LearnCore
import LearnUI
import Observation
import PieceCore
import PieceUI
import TCPCore

/// Challenge results: each runs with the student's passing pieces and once with the reference stack
/// for comparison.
@MainActor
@Observable
final class ChallengeBoard {
    enum Outcome: Hashable {
        case verdict(Challenge.Verdict)
        /// Could not run: compile error, infinite loop, engine defect.
        case problem(String)

        var passed: Bool {
            if case .verdict(let v) = self { v.passed } else { false }
        }

        var text: String {
            switch self {
            case .verdict(let verdict): verdict.reason
            case .problem(let message): message
            }
        }
    }

    private(set) var language: AppLanguage
    private(set) var mine: [String: Outcome] = [:]
    /// The version of the student's pieces behind each outcome in `mine`.
    private var ranPieces: [String: String] = [:]
    /// Challenges whose last run included at least one student piece.
    private(set) var ranWithMine: Set<String> = []
    private(set) var reference: [String: Challenge.Verdict] = [:]
    private(set) var running: Set<String> = []

    private let runner: NetworkRunner
    private let lab: NetworkLab
    private let progress: PieceProgressStore

    init(runner: NetworkRunner, lab: NetworkLab, progress: PieceProgressStore, language: AppLanguage = .en) {
        self.runner = runner
        self.lab = lab
        self.progress = progress
        self.language = language
    }

    var challenges: [Challenge] { lab.challenges }

    /// Won by the student's current pieces, in this session or a previous one. A win saved before
    /// the pieces were recorded counts until the screen checks it.
    func won(_ challenge: Challenge) -> Bool {
        guard progress.challenges.contains(challenge.id) else { return false }
        return progress.challengePieces[challenge.id].map { $0 == piecesVersion } ?? true
    }

    /// The result of the last run, while the pieces it ran are still the current ones.
    func outcome(_ challenge: Challenge) -> Outcome? {
        ranPieces[challenge.id] == piecesVersion ? mine[challenge.id] : nil
    }

    /// Identifies the student's pieces that enter a run; stable across launches.
    var piecesVersion: String { Self.version(of: lab.mineInTCP.map(\.file)) }

    private static func version(of files: [SourceFile]) -> String {
        let text = files.map { "\($0.name)\n\($0.code)" }.joined(separator: "\n\n")
        return SHA256.hash(data: Data(text.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    /// Runs again the challenges whose result came from other versions of the pieces.
    func refresh() async {
        for challenge in challenges where !Task.isCancelled {
            let id = challenge.id
            let ranBefore = mine[id] != nil && ranPieces[id] != piecesVersion
            let wonBefore = progress.challenges.contains(id) && progress.challengePieces[id] != piecesVersion
            if ranBefore || wonBefore { await run(challenge) }
        }
    }

    var wonCount: Int {
        challenges.filter(won).count
    }

    func reload(language: AppLanguage) {
        self.language = language
        let ran = Set(mine.keys)
        mine.removeAll()
        ranPieces.removeAll()
        ranWithMine.removeAll()
        reference.removeAll()
        // Verdicts are text: the ones that were on screen come back in the other language.
        Task { for challenge in challenges where ran.contains(challenge.id) { await run(challenge) } }
    }

    func run(_ challenge: Challenge) async {
        guard !running.contains(challenge.id) else { return }
        running.insert(challenge.id)
        defer { running.remove(challenge.id) }

        let lang = language
        if reference[challenge.id] == nil, case .finished(let sim) = await runner.run(scenario: challenge.id, language: lang) {
            reference[challenge.id] = challenge.verdict(sim, language: lang)
        }
        let files = lab.mineInTCP.map(\.file)
        let version = Self.version(of: files)
        let outcome: Outcome = switch await runner.run(scenario: challenge.id, files: files, language: lang) {
        case .finished(let sim):
            .verdict(challenge.verdict(sim, language: lang))
        case .compileFailed(let error):
            .problem("\(error.file).ts\(error.line.map { lang.t(", line \($0)", ", linha \($0)") } ?? ""): \(error.message)")
        case .timeout(let piece):
            .problem(NetworkRunner.timeoutMessage(piece: piece, language: lang))
        case .failed(let message):
            .problem(message)
        }
        mine[challenge.id] = outcome
        ranPieces[challenge.id] = version
        if files.isEmpty { ranWithMine.remove(challenge.id) } else { ranWithMine.insert(challenge.id) }
        if !files.isEmpty { progress.setChallenge(challenge.id, won: outcome.passed, pieces: version) }
    }

    /// Forgets results with student pieces; reference results do not depend on student progress.
    func forgetMine() {
        mine.removeAll()
        ranPieces.removeAll()
        ranWithMine.removeAll()
    }

    func runAll() async {
        for challenge in challenges { await run(challenge) }
    }
}
