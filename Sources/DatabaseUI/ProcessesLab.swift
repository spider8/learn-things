import DatabaseCore
import Foundation
import LearnCore
import Observation
import PieceCore

/// Dois processos: este motor e o /usr/bin/sqlite3 no mesmo arquivo, um roteiro passo a passo, e o
/// `-shm`, o `-wal` e as travas de cada processo depois de cada passo.
@MainActor
@Observable
final class ProcessesLab {
    /// O que a rodada aberta usou. Outro roteiro, outras peças ou outro idioma começam outra.
    struct Opened: Equatable {
        let scenario: String
        let mine: [MinePiece]
        let language: AppLanguage
    }

    let pocket: PocketLab
    private let sources: DatabaseSources
    private(set) var script: ProcessScript?
    /// O roteiro escolhido. A tela chama `sync()` quando ele muda, e o outro roteiro começa do zero.
    var scenarioID = "readers"
    /// Os passos do roteiro que já rodaram, em ordem.
    private(set) var records: [ProcessRecord] = []
    /// Os comandos que o aluno rodou depois do roteiro.
    private(set) var extra: [ProcessRecord] = []
    /// Os arquivos antes do primeiro passo.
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
    /// Cada rodada pede um número; só a última muda a tela.
    private var ticket = 0
    private var launchStep: Int?

    init(pocket: PocketLab, sources: DatabaseSources, launch: LaunchOptions) {
        self.pocket = pocket
        self.sources = sources
        // `-scenario writers -step 3`: o roteiro e quantos passos já rodaram ao abrir.
        if let name = launch.scenario, ["readers", "writers", "restart"].contains(name) { scenarioID = name }
        launchStep = launch.step
    }

    var language: AppLanguage { pocket.language }
    /// O roteiro da rodada aberta: até a outra abrir, a tela segue mostrando o que rodou.
    var scenario: ProcessScenario? { script?.scenarios.first { $0.id == (opened?.scenario ?? scenarioID) } }
    var step: Int { records.count }
    var total: Int { scenario?.steps.count ?? 0 }
    /// Os arquivos depois do último passo que rodou.
    var state: SharedState? { (extra.last ?? records.last)?.state ?? initial }
    var wanted: Opened { Opened(scenario: scenarioID, mine: pocket.minePieces, language: language) }

    /// Abre a rodada se a tela pede outra coisa que a aberta: na primeira vez no passo do `-step`,
    /// depois de trocar de roteiro no começo, e nos outros casos no mesmo passo em que estava.
    func sync() async {
        guard opened != wanted || session == nil else { return }
        let same = opened == nil || opened?.scenario == scenarioID
        let at = launchStep ?? (same ? step : 0)
        launchStep = nil
        await start(at: at, then: same ? extra.map(\.step) : [])
    }

    /// Fecha os dois processos e apaga a pasta. A próxima visita repete os passos até onde estava, e os
    /// comandos do aluno.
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

    /// Roda o comando do aluno no processo escolhido, depois do roteiro.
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

    /// Uma rodada nova: pasta, banco, os dois processos, os primeiros `count` passos e os comandos do aluno.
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
