import LearnCore
import LearnUI
import Observation
import PieceCore
import PieceUI
import SwiftUI
import TCPCore

/// State for the full path: one exchange of ana's computer, from the application to the cable, on the
/// simulated card.
@MainActor
@Observable
final class PathLab {
    private let runner: NetworkRunner
    private let progress: PieceProgressStore
    /// The pieces that run here: every part but the optional arithmetic, which the path does not use.
    private var checkpoints: [Checkpoint]
    private(set) var language: AppLanguage

    var scenario = PathScenario.ping
    var faults: Set<PathFault> = []
    private(set) var run: PathRun?
    /// Why there is no run: compile error, infinite loop, engine failure.
    private(set) var problem: String?
    let player = StepPlayer()
    /// A frame picked on the rings or in the list; without it, the bytes shown are those of the step.
    var pickedFrame: Int?
    /// The first byte of the field chosen in the frame.
    var chosenByte: Int?

    private var loadedKey: String?
    private var pendingKey: String?
    private var launchStep: Int?

    /// `-scenario dns -step 12` opens the path on that scenario and 1-based step.
    init(runner: NetworkRunner, checkpoints: [Checkpoint], progress: PieceProgressStore, language: AppLanguage, launch: LaunchOptions) {
        self.runner = runner
        self.checkpoints = checkpoints
        self.progress = progress
        self.language = language
        if let scenario = launch.scenario.flatMap(PathScenario.init(rawValue:)) { self.scenario = scenario }
        launchStep = launch.step.map { $0 - 1 }
        player.moved = { [weak self] in self?.pickedFrame = nil }
    }

    func reload(checkpoints: [Checkpoint], language: AppLanguage) {
        if run != nil { launchStep = player.step }
        self.checkpoints = checkpoints
        self.language = language
    }

    // MARK: Pieces

    var passing: [Checkpoint] { checkpoints.filter { $0.minePiece(progress.progress($0.id)) != nil } }
    var files: [SourceFile] { progress.myPieces ? progress.minePieces(checkpoints).map(\.file) : [] }

    // MARK: Runs

    /// What the run on screen depends on: the screen runs again when it changes.
    var key: String {
        ([language.rawValue, scenario.rawValue] + faults.map(\.rawValue).sorted() + files.map { $0.name + ":" + String($0.code.hashValue) }).joined(separator: "|")
    }

    var loading: Bool { pendingKey != nil }

    func loadIfStale() async {
        let key = key
        guard key != loadedKey, key != pendingKey else { return }
        player.stop()
        pendingKey = key
        let outcome = await runner.runPath(scenario, faults: faults, files: files, language: language)
        // Another scenario was chosen meanwhile: only the latest run gets to the screen.
        guard pendingKey == key else { return }
        pendingKey = nil
        loadedKey = key
        problem = outcome.problem(language)
        if case .finished(let run) = outcome { self.run = run } else { run = nil }
        pickedFrame = nil
        chosenByte = nil
        player.restart(count: run?.events.count ?? 0)
        if let launchStep {
            player.go(launchStep)
            self.launchStep = nil
        }
    }

    // MARK: The current step

    var event: PathRun.Event? {
        guard let run, run.events.indices.contains(player.step) else { return nil }
        return run.events[player.step]
    }

    /// The frame on screen: the picked one, the one of the step, or the last one before it.
    var frame: Int? {
        pickedFrame ?? run?.events.prefix(player.step + 1).last { $0.frame != nil }?.frame
    }

    var decoded: DecodedFrame? {
        guard let run, let frame, run.frames.indices.contains(frame) else { return nil }
        return DecodedFrame(run.frames[frame], language: language)
    }
}

extension EngineOutcome {
    /// Why a run did not finish, in words for the screen.
    func problem(_ lang: AppLanguage) -> String? {
        switch self {
        case .finished: nil
        case .compileFailed(let error):
            (error.line.map { lang.t("\(error.file).ts, line \($0)", "\(error.file).ts, linha \($0)") } ?? "\(error.file).ts") + ": \(error.message)"
        case .timeout(let piece):
            NetworkRunner.timeoutMessage(piece: piece, language: lang) + " " + lang.t(
                "Switch to Reference to see the network run without your pieces.",
                "Troque para Referência para ver a rede rodar sem as suas peças."
            )
        case .failed(let message): message
        }
    }
}
