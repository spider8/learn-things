import DatabaseCore
import LearnCore
import LearnUI
import Observation
import PieceUI
import SwiftUI

/// Os Desafios: o banco inteiro, com as peças em uso, contra um limite de páginas lidas do disco.
@MainActor
@Observable
final class ChallengesLab {
    let pocket: PocketLab
    private(set) var results: [ChallengeID: ChallengeResult] = [:]
    private(set) var running: Set<ChallengeID> = []
    var selected: ChallengeID = .row
    /// Os resultados valem para uma abertura do motor: outras peças, outros resultados.
    private var generation = -1
    private var runAtLaunch: Bool

    init(pocket: PocketLab, launch: LaunchOptions) {
        self.pocket = pocket
        runAtLaunch = launch.view == "all"
        if let id = launch.scenario.flatMap(ChallengeID.init(rawValue:)) { selected = id }
    }

    var busy: Bool { !running.isEmpty }

    func sync() async {
        await pocket.loadIfNeeded()
        if generation != pocket.generation {
            generation = pocket.generation
            results = [:]
        }
        if runAtLaunch {
            runAtLaunch = false
            await runAll()
        }
    }

    func run(_ id: ChallengeID) async {
        guard !running.contains(id) else { return }
        running.insert(id)
        defer { running.remove(id) }
        let started = generation
        let result = await pocket.engine.challenge(id, language: pocket.language)
        guard started == generation else { return }
        results[id] = result
    }

    func runAll() async {
        for id in ChallengeID.allCases { await run(id) }
    }
}

extension ChallengeID {
    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .row: lang.t("One row by its key", "Uma linha pela chave")
        case .name: lang.t("One row by its name", "Uma linha pelo nome")
        case .first: lang.t("The first ten", "As dez primeiras")
        case .join: lang.t("Visits and stores", "Visitas e lojas")
        case .crash: lang.t("Survive every cut", "Sobreviver a todo corte")
        }
    }

    func task(_ lang: AppLanguage) -> String {
        switch self {
        case .row: lang.t(
            "The rowid leads straight down the table's tree: one page per level, and nothing else.",
            "O rowid desce direto pela árvore da tabela: uma página por nível, e mais nada.")
        case .name: lang.t(
            "The index on name finds the rowid, and the table gives the row: two descents, no scan.",
            "O índice no nome acha o rowid, e a tabela entrega a linha: duas descidas, nenhuma varredura.")
        case .first: lang.t(
            "ORDER BY id is the table's own order: no sort, and the cursor stops after ten rows.",
            "ORDER BY id é a ordem da própria tabela: nada de ordenar, e o cursor para depois de dez linhas.")
        case .join: lang.t(
            "There is no index on city: each table is read once, and one side goes into a hash table.",
            "Não há índice em city: cada tabela é lida uma vez, e um lado vai para uma tabela de hash.")
        case .crash: lang.t(
            "The three Power Failure scripts with the log on, cut after every operation, with the cache reaching the disk, lost and torn.",
            "Os três roteiros da Queda de energia com o log ligado, cortados depois de cada operação, com o cache chegando ao disco, perdido e pela metade.")
        }
    }

    var symbol: String {
        switch self {
        case .row: "key"
        case .name: "text.magnifyingglass"
        case .first: "list.number"
        case .join: "arrow.triangle.merge"
        case .crash: "bolt.shield"
        }
    }
}

struct ChallengesView: View {
    @Environment(ChallengesLab.self) private var challenges
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang

    var body: some View {
        GeometryReader { geo in
            let columns = min(geo.size.width, Theme.labMaxWidth) - 48 >= 720 ? 2 : 1
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ScreenHeader(
                        title: lang.t("Challenges", "Desafios"),
                        subtitle: lang.t(
                            "The whole database on 100,000 customers, with a cold cache: the right rows, without reading more pages than the budget.",
                            "O banco inteiro sobre 100.000 clientes, com o cache frio: as linhas certas, sem ler mais páginas que o limite."
                        ),
                        stacksBelow: 700
                    ) {
                        HStack(spacing: 8) {
                            PiecesPicker()
                            Button {
                                Task { await challenges.runAll() }
                            } label: {
                                Label(lang.t("Run All", "Rodar todos"), systemImage: "play.fill")
                            }
                            .buttonStyle(.glassProminent)
                            .disabled(challenges.busy)
                            .help(lang.t("Run the five challenges with the pieces in use", "Rodar os cinco desafios com as peças em uso"))
                        }
                    }
                    Notices(showCheck: false)
                    Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                        ForEach(rows(columns), id: \.self) { row in
                            GridRow {
                                ForEach(row) { id in
                                    ChallengeCard(id: id)
                                        .gridCellColumns(row.count == 1 ? columns : 1)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 16)
                .frame(maxWidth: Theme.labMaxWidth, alignment: .top)
                .frame(maxWidth: .infinity, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .task(id: lab.generation) { await challenges.sync() }
    }

    private func rows(_ columns: Int) -> [[ChallengeID]] {
        stride(from: 0, to: ChallengeID.allCases.count, by: columns).map {
            Array(ChallengeID.allCases[$0..<min($0 + columns, ChallengeID.allCases.count)])
        }
    }
}

private struct ChallengeCard: View {
    @Environment(ChallengesLab.self) private var challenges
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let id: ChallengeID

    var body: some View {
        let result = challenges.results[id]
        let running = challenges.running.contains(id)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: id.symbol).foregroundStyle(Theme.secondary)
                Text(id.title(lang))
                    .font(Theme.cardTitle(scale))
                    .foregroundStyle(Theme.text)
                Spacer(minLength: 8)
                badge(result, running: running)
            }
            Text(id.task(lang))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let sql = result?.sql ?? Self.sql[id] {
                Text(sql)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35).monospaced())
                    .foregroundStyle(Theme.text)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let result { Meter(id: id, result: result) }
            HStack {
                Spacer()
                Button {
                    challenges.selected = id
                    Task { await challenges.run(id) }
                } label: {
                    if running {
                        ProgressView().controlSize(.small)
                    } else {
                        Label(result == nil ? lang.t("Run", "Rodar") : lang.t("Run Again", "Rodar de novo"), systemImage: "play")
                    }
                }
                .controlSize(.small)
                .disabled(running)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .strokeBorder(challenges.selected == id ? Theme.link.opacity(0.7) : Color.clear, lineWidth: 1.5)
        )
        .contentShape(Rectangle())
        .onTapGesture { challenges.selected = id }
    }

    /// As consultas antes da primeira rodada, como o laboratório as roda.
    static let sql: [ChallengeID: String] = [
        .row: "SELECT * FROM customer WHERE id = 77777",
        .name: "SELECT id, city FROM customer WHERE name = 'client 31337'",
        .first: "SELECT * FROM customer ORDER BY id LIMIT 10",
        .join: "SELECT v.id, s.id FROM visit v JOIN store s ON s.city = v.city",
    ]

    @ViewBuilder private func badge(_ result: ChallengeResult?, running: Bool) -> some View {
        let (text, color): (String, Color) = {
            if running { return (lang.t("running", "rodando"), Theme.secondary) }
            guard let result else { return (lang.t("not run", "não rodou"), Theme.tertiary) }
            if result.passed { return (lang.t("passed", "passou"), Theme.pass) }
            if result.error != nil || !result.correct { return (lang.t("wrong answer", "resposta errada"), Theme.fail) }
            return (id == .crash ? lang.t("broke", "quebrou") : lang.t("over the budget", "passou do limite"), Theme.warn)
        }()
        Text(text)
            .font(Theme.label(10, scale: scale))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color.opacity(0.12), in: Capsule())
    }
}

/// As páginas lidas contra o limite, ou os cortes que sobreviveram.
private struct Meter: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let id: ChallengeID
    let result: ChallengeResult

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(caption)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                .foregroundStyle(result.passed ? Theme.pass : Theme.text)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.progressTrack.opacity(0.6))
                    Capsule().fill(result.passed ? Theme.pass : Theme.warn)
                        .frame(width: proxy.size.width * fraction)
                }
            }
            .frame(height: 5)
            if let error = result.error {
                Text(error)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.fail)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            } else if id != .crash, !result.correct {
                Text(lang.count(result.rows ?? 0, "row", "rows", "linha", "linhas")
                     + lang.t(", and the reference returns \(lang.number(result.expectedRows ?? 0)).", ", e a referência devolve \(lang.number(result.expectedRows ?? 0))."))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.fail)
            }
        }
    }

    private var fraction: CGFloat {
        if id == .crash, let total = result.total, total > 0 { return CGFloat(result.survived ?? 0) / CGFloat(total) }
        guard result.budget > 0 else { return 0 }
        return min(CGFloat(result.reads) / CGFloat(result.budget), 1)
    }

    private var caption: String {
        if id == .crash {
            return lang.t("\(lang.number(result.survived ?? 0)) of \(lang.number(result.total ?? 0)) cuts survived", "\(lang.number(result.survived ?? 0)) de \(lang.number(result.total ?? 0)) cortes sobreviveram")
        }
        return lang.t("\(lang.number(result.reads)) of \(lang.number(result.budget)) pages read", "\(lang.number(result.reads)) de \(lang.number(result.budget)) páginas lidas")
            + " · " + lang.count(result.rows ?? 0, "row", "rows", "linha", "linhas")
    }
}

struct ChallengesInspector: View {
    @Environment(ChallengesLab.self) private var challenges
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let id = challenges.selected
        let result = challenges.results[id]
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                LabelText(id.title(lang))
                if let plan = result?.plan, !plan.isEmpty {
                    Text(queryPlanText(plan))
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced())
                        .foregroundStyle(TokenPalette.type)
                        .textSelection(.enabled)
                } else if id != .crash {
                    Text(lang.t("Run it to see the plan your planner picked.", "Rode para ver o plano que o seu planner escolheu."))
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.tertiary)
                }
                LabelText(lang.t("The data", "Os dados"))
                Text(lang.t(
                    "customer: 100,000 rows (id, name, city), with an index on name. visit: 300 rows (id, city, note). store: 3,000 rows (id, city, name). The file is built once with the reference and opened with an empty cache for each run, so every page counts.\n\nThe budget of the join is one page more than both tables together: a nested loop that reads the stores once per visit goes far over it.",
                    "customer: 100.000 linhas (id, name, city), com índice em name. visit: 300 linhas (id, city, note). store: 3.000 linhas (id, city, name). O arquivo é montado uma vez com a referência e aberto com o cache vazio a cada rodada, então toda página conta.\n\nO limite da junção é uma página a mais que as duas tabelas juntas: um laço aninhado que lê as lojas uma vez por visita passa muito dele."
                ))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }
}
