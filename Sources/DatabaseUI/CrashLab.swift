import DatabaseCore
import Foundation
import LearnCore
import Observation

/// A Queda de energia: um roteiro gravado operação por operação de disco, cortado num ponto
/// escolhido, e os arquivos reabertos com as peças em uso.
@MainActor
@Observable
final class CrashLab {
    /// O que acontece com as gravações que ainda estavam no cache do disco quando a energia acaba.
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
    /// Quantas operações do roteiro chegaram a acontecer antes do corte.
    var point = 0 {
        didSet { if point != oldValue { Task { await cut() } } }
    }
    private(set) var recording = CrashRecording.empty
    private(set) var verdict: CrashVerdict?
    private(set) var summary: CrashSummary?
    private(set) var check: Check?
    private(set) var busy = false
    private(set) var runningAll = false
    /// A conta de "Cortar em todo ponto" enquanto ela roda.
    private(set) var partial: CrashSummary?

    /// O que a gravação à mostra usou: o roteiro, o modo, a abertura do motor e o idioma do veredito.
    private var recorded: (scenario: CrashScenario, mode: JournalMode, generation: Int, language: AppLanguage)?
    /// Cada corte pede um número; só o último pedido muda a tela.
    private var ticket = 0
    /// O `-step` vale para o roteiro aberto pelo `-scenario` até alguém trocar de roteiro ou de modo:
    /// o motor abre e reabre ao começar, e cada abertura grava de novo.
    private var launchPoint: Int?
    private var launchView: String?

    init(pocket: PocketLab, launch: LaunchOptions) {
        self.pocket = pocket
        // `-scenario inserts` ou `-scenario inserts:off`; `-step 40` é o ponto de corte; `-view all`
        // roda todo ponto, `-view sqlite` confere o corte com o sqlite3, `-view lost` e `-view torn`
        // escolhem o que o cache do disco perde.
        if let name = launch.scenario?.split(separator: ":").first, let found = CrashScenario(rawValue: String(name)) {
            scenario = found
            if launch.scenario?.hasSuffix(":off") == true { mode = .off }
        }
        launchPoint = launch.step
        launchView = launch.view
        if let view = launch.view, let found = Cache(rawValue: view) { cache = found }
    }

    var commits: Int { recording.commits.count }

    /// A operação que a energia não deixou acontecer: a primeira depois do corte.
    var nextOp: DiskOp? { point < recording.ops.count ? recording.ops[point] : nil }

    /// Grava de novo quando o roteiro, o modo ou as peças mudaram desde a última vez. A tela chama
    /// duas vezes seguidas ao abrir (antes e depois de o motor abrir), e as duas podem se cruzar:
    /// o `record` marca o que grava antes de esperar, e a segunda chamada não grava outra vez.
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
        // O mesmo roteiro com outras peças ou noutro idioma segue cortado no mesmo ponto.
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
            // Os Desafios rodam os mesmos roteiros e apagam a gravação no caminho: grava de novo.
            _ = await pocket.engine.crashRecord(scenario, mode: mode, language: pocket.language)
            result = await pocket.engine.crashCut(point, lose: cache.lose, torn: cache.torn, language: pocket.language)
        }
        guard mine == ticket else { return }
        verdict = result
    }

    /// Todo ponto de corte, com o cache chegando ao disco, perdido e com a última gravação pela
    /// metade.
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
