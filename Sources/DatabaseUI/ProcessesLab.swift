import DatabaseCore
import Foundation
import LearnCore
import Observation
import PieceCore

/// Two processes: this engine and /usr/bin/sqlite3 on the same file, a script step by step, and the
/// `-shm`, the `-wal` and each process's locks after each step.
@MainActor
@Observable
final class ProcessesLab {
    /// What the open run used. Another script, other pieces or another language start another one.
    struct Opened: Equatable {
        let scenario: String
        let mine: [MinePiece]
        let language: AppLanguage
    }

    let pocket: PocketLab
    private let sources: DatabaseSources
    private(set) var script: ProcessScript?
    /// The chosen script. The screen calls `sync()` when it changes, and the other script starts
    /// from scratch.
    var scenarioID = "readers"
    /// The script's steps that have run, in order.
    private(set) var records: [ProcessRecord] = []
    /// The commands the learner ran after the script.
    private(set) var extra: [ProcessRecord] = []
    /// The files before the first step.
    private(set) var initial: SharedState?
    private(set) var busy = false
    private(set) var failure: String?
    private(set) var refused: CompileError?
    private(set) var version = ""
    private(set) var sqlitePID: Int32?
    var input = ""
    var who = ProcessActor.engine

    private var session: ProcessSession?
    private var opened: Opened?
    /// Each run takes a number; only the last one changes the screen.
    private var ticket = 0
    private var launchStep: Int?

    init(pocket: PocketLab, sources: DatabaseSources, launch: LaunchOptions) {
        self.pocket = pocket
        self.sources = sources
        // `-scenario writers -step 3`: the script and how many steps have already run on opening.
        if let name = launch.scenario, ["readers", "writers", "restart"].contains(name) { scenarioID = name }
        launchStep = launch.step
    }

    var language: AppLanguage { pocket.language }
    /// The script of the open run: until the other one opens, the screen keeps showing what ran.
    var scenario: ProcessScenario? { script?.scenarios.first { $0.id == (opened?.scenario ?? scenarioID) } }
    var step: Int { records.count }
    var total: Int { scenario?.steps.count ?? 0 }
    /// The files after the last step that ran.
    var state: SharedState? { (extra.last ?? records.last)?.state ?? initial }
    var wanted: Opened { Opened(scenario: scenarioID, mine: pocket.minePieces, language: language) }

    /// Opens the run if the screen asks for something other than the open one: the first time at
    /// the `-step` step, after switching scripts at the start, and otherwise at the same step it
    /// was on.
    func sync() async {
        guard opened != wanted || session == nil else { return }
        let same = opened == nil || opened?.scenario == scenarioID
        let at = launchStep ?? (same ? step : 0)
        launchStep = nil
        await start(at: at, then: same ? extra.map(\.step) : [])
    }

    /// Closes the two processes and deletes the folder. The next visit repeats the steps up to
    /// where it was, and the learner's commands.
    func suspend() async {
        ticket += 1
        let open = session
        session = nil
        opened = nil
        busy = false
        await open?.close()
    }

    func go(to target: Int) async {
        let target = min(max(target, 0), total)
        guard !busy, target != step || !extra.isEmpty else { return }
        if target > step && extra.isEmpty {
            await forward(to: target)
        } else {
            await start(at: target)
        }
    }

    func next() async { await go(to: step + 1) }
    func previous() async { await go(to: step - 1) }
    func restart() async { await start(at: 0) }

    /// Runs the learner's command in the chosen process, after the script.
    func runInput() async {
        let sql = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sql.isEmpty, !busy, let session else { return }
        busy = true
        let record = await session.run(ProcessStep(who: who, sql: sql))
        extra.append(record)
        sqlitePID = session.sqlitePID
        input = ""
        busy = false
    }

    /// A new run: folder, database, the two processes, the first `count` steps and the learner's commands.
    private func start(at count: Int, then own: [ProcessStep] = []) async {
        ticket += 1
        let mine = ticket
        let want = wanted
        busy = true
        failure = nil
        let old = session
        session = nil
        await old?.close()
        guard mine == ticket else { return }
        do {
            let script = try ProcessScript.load(from: DatabaseSources.resourceDirectory, language: want.language)
            self.script = script
            let open = try await ProcessSession.start(sources: sources, setup: script.setup, mine: want.mine, language: want.language)
            guard mine == ticket else { await open.close(); return }
            session = open
            opened = want
            refused = open.refused
            version = open.version
            sqlitePID = open.sqlitePID
            records = []
            extra = []
            initial = await open.state()
            busy = false
            await forward(to: count)
            for step in own where mine == ticket {
                busy = true
                let record = await open.run(step)
                guard mine == ticket else { return }
                extra.append(record)
                sqlitePID = open.sqlitePID
                busy = false
            }
        } catch {
            guard mine == ticket else { return }
            records = []
            extra = []
            initial = nil
            failure = language.t("The two processes did not start: \(error)", "Os dois processos não começaram: \(error)")
            busy = false
        }
    }

    private func forward(to target: Int) async {
        guard let session, let steps = scenario?.steps else { return }
        let mine = ticket
        busy = true
        while records.count < min(target, steps.count) {
            let record = await session.run(steps[records.count])
            guard mine == ticket else { return }
            records.append(record)
            sqlitePID = session.sqlitePID
        }
        busy = false
    }
}
