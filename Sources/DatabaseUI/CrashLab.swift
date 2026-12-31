import DatabaseCore
import Foundation
import LearnCore
import Observation

/// The Power failure lab: a script recorded disk operation by disk operation, cut at a chosen
/// point, and the files reopened with the pieces in use.
@MainActor
@Observable
final class CrashLab {
    /// What happens to the writes that were still in the disk cache when the power goes out.
    enum Cache: String, CaseIterable, Hashable {
        case kept, lost, torn
        var lose: Bool { self == .lost }
        var torn: Bool { self == .torn }
    }

    enum Check: Hashable {
        case running
        case done(SQLiteCheck.Report)
        case failed(String)
    }

    let pocket: PocketLab
    var scenario = CrashScenario.transfer {
        didSet { if scenario != oldValue { launchPoint = nil; Task { await record() } } }
    }
    var mode = JournalMode.wal {
        didSet { if mode != oldValue { launchPoint = nil; Task { await record() } } }
    }
    var cache = Cache.kept {
        didSet { if cache != oldValue { Task { await cut() } } }
    }
    /// How many operations of the script got to happen before the cut.
    var point = 0 {
        didSet { if point != oldValue { Task { await cut() } } }
    }
    private(set) var recording = CrashRecording.empty
    private(set) var verdict: CrashVerdict?
    private(set) var summary: CrashSummary?
    private(set) var check: Check?
    private(set) var busy = false
    private(set) var runningAll = false
    /// The tally of "Cut at every point" while it runs.
    private(set) var partial: CrashSummary?

    /// What the recording on show used: the script, the mode, the engine's opening, and the
    /// verdict's language.
    private var recorded: (scenario: CrashScenario, mode: JournalMode, generation: Int, language: AppLanguage)?
    /// Each cut takes a number; only the last request changes the screen.
    private var ticket = 0
    /// `-step` applies to the script opened by `-scenario` until someone switches script or mode:
    /// the engine opens and reopens on start, and each opening records again.
    private var launchPoint: Int?
    private var launchView: String?

    init(pocket: PocketLab, launch: LaunchOptions) {
        self.pocket = pocket
        // `-scenario inserts` or `-scenario inserts:off`; `-step 40` is the cut point; `-view all`
        // runs every point, `-view sqlite` checks the cut with sqlite3, `-view lost` and `-view
        // torn` choose what the disk cache loses.
        if let name = launch.scenario?.split(separator: ":").first, let found = CrashScenario(rawValue: String(name)) {
            scenario = found
            if launch.scenario?.hasSuffix(":off") == true { mode = .off }
        }
        launchPoint = launch.step
        launchView = launch.view
        if let view = launch.view, let found = Cache(rawValue: view) { cache = found }
    }

    var commits: Int { recording.commits.count }

    /// The operation the power didn't let happen: the first after the cut.
    var nextOp: DiskOp? { point < recording.ops.count ? recording.ops[point] : nil }

    /// Records again when the script, the mode, or the pieces have changed since the last time. The
    /// screen calls it twice in a row on opening (before and after the engine opens), and the two
    /// can cross: `record` marks what it is recording before waiting, and the second call doesn't
    /// record again.
    func sync() async {
        await pocket.loadIfNeeded()
        if recorded?.scenario != scenario || recorded?.mode != mode || recorded?.generation != pocket.generation || recorded?.language != pocket.language {
            await record()
        }
        if let view = launchView, !recording.ops.isEmpty {
            launchView = nil
            switch view {
            case "all": await runAll()
            case "sqlite": await checkWithSQLite()
            default: break
            }
        }
    }

    func record() async {
        // The same script with other pieces or in another language stays cut at the same point.
        let same = recorded?.scenario == scenario && recorded?.mode == mode && !recording.ops.isEmpty
        let counted = same && recorded?.language != pocket.language && summary != nil
        recorded = (scenario, mode, pocket.generation, pocket.language)
        busy = true
        defer { busy = false }
        summary = nil
        check = nil
        recording = await pocket.engine.crashRecord(scenario, mode: mode, language: pocket.language) ?? .empty
        let fallback = recording.commits.first.map { max($0.after - 1, 0) } ?? 0
        let clamped = min(max(launchPoint ?? (same ? point : fallback), 0), recording.ops.count)
        if point != clamped {
            point = clamped
        } else {
            await cut()
        }
        if counted { await runAll() }
    }

    func cut() async {
        ticket += 1
        let mine = ticket
        check = nil
        var result = await pocket.engine.crashCut(point, lose: cache.lose, torn: cache.torn, language: pocket.language)
        if result == nil, !recording.ops.isEmpty {
            // The Challenges run the same scripts and erase the recording along the way: record again.
            _ = await pocket.engine.crashRecord(scenario, mode: mode, language: pocket.language)
            result = await pocket.engine.crashCut(point, lose: cache.lose, torn: cache.torn, language: pocket.language)
        }
        guard mine == ticket else { return }
        verdict = result
    }

    /// Every cut point, with the cache reaching the disk, lost, and with the last write half done.
    func runAll() async {
        runningAll = true
        summary = nil
        defer {
            runningAll = false
            partial = nil
        }
        var result = await pocket.engine.crashAll(language: pocket.language) { self.partial = $0 }
        if result == nil {
            _ = await pocket.engine.crashRecord(scenario, mode: mode, language: pocket.language)
            result = await pocket.engine.crashAll(language: pocket.language) { self.partial = $0 }
        }
        summary = result
    }

    func go(to failure: CrashFailure) {
        cache = failure.torn ? .torn : failure.lose ? .lost : .kept
        point = failure.point
    }

    func checkWithSQLite() async {
        check = .running
        var files = await pocket.engine.crashFiles()
        if files == nil {
            await cut()
            files = await pocket.engine.crashFiles()
        }
        guard let files else {
            check = .failed(pocket.t("There is no cut to check yet.", "Ainda não há um corte para conferir."))
            return
        }
        let table = scenario == .inserts ? "note" : "account"
        switch await SQLiteCheck.run(bytes: files.db, wal: files.wal, tables: [table]) {
        case .success(let report): check = .done(report)
        case .failure(.missingTool): check = .failed(pocket.t("/usr/bin/sqlite3 was not found on this Mac.", "O /usr/bin/sqlite3 não foi encontrado neste Mac."))
        case .failure(.failed(let message)): check = .failed(message)
        }
    }
}
