import DatabaseCore
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI

/// Visão geral: as peças em camadas, quais já são suas, e por onde seguir.
struct OverviewView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero
                VStack(alignment: .leading, spacing: 20) {
                    continueCard
                    LayerMap()
                    StatusLegend()
                    shortcuts
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: Theme.overviewGridMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .heroUnderToolbar()
    }

    private var hero: some View {
        PieceHero(app, tagline: app.t(
            "A relational database, from the bytes up. You write the pieces in TypeScript, and the file they make opens in the real SQLite.",
            "Um banco relacional, a partir dos bytes. Você escreve as peças em TypeScript, e o arquivo que elas fazem abre no SQLite de verdade."
        ))
    }

    private var continueCard: some View {
        let all = app.allCheckpoints.count, mine = app.ownership(of: app.allCheckpoints).mine
        return ResumeCards(app) {
            ShortcutCard(
                course: .database,
                symbol: "checkmark.seal.fill",
                title: mine == all ? app.t("The database is yours", "O banco é seu") : app.t("All \(all) pieces are done", "As \(all) peças estão prontas"),
                text: mine == all
                    ? app.t("All \(all) pieces passed every test. Run the Challenges with your pieces: the last one cuts the power at every point.",
                            "As \(all) peças passaram em todos os testes. Rode os Desafios com as suas peças: o último corta a energia em todo ponto.")
                    // O código é de cada idioma: o laboratório daqui só roda as peças escritas neste.
                    : app.t("You wrote \(mine) of them in English. The others are saved in Portuguese, and in this language the labs run the reference in their place.",
                            "Em português você escreveu \(mine). As outras estão guardadas em inglês, e neste idioma os laboratórios rodam a referência no lugar delas."),
                prominent: true
            ) {
                app.lab.myPieces = mine > 0
                app.route = .challenges
            }
        }
    }

    private var shortcuts: some View {
        Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                partCard(.file)
                partCard(.tree)
            }
            GridRow {
                partCard(.query)
                partCard(.crash)
            }
            GridRow {
                partCard(.closer)
                ShortcutCard(
                    course: .database,
                    symbol: "square.on.square.dashed",
                    title: app.t("Two Processes", "Dois processos"),
                    text: app.t(
                        "This database and /usr/bin/sqlite3 on one file at once: locks, read marks and the -shm, step by step.",
                        "Este banco e o /usr/bin/sqlite3 num arquivo só ao mesmo tempo: travas, marcas de leitura e o -shm, passo a passo."
                    )
                ) { app.route = .processes }
            }
            GridRow {
                ShortcutCard(
                    course: .database,
                    symbol: "cylinder.split.1x2",
                    title: app.t("Pocket Database", "Banco de bolso"),
                    text: app.t(
                        "Run SQL on a real file and watch which pages each command reads, writes and splits, with its plan and its log.",
                        "Rode SQL num arquivo de verdade e veja que páginas cada comando lê, grava e divide, com o plano e o log."
                    )
                ) { app.route = .pocket }
                .gridCellColumns(2)
            }
            GridRow {
                ShortcutCard(
                    course: .database,
                    symbol: "bolt.slash",
                    title: app.t("Power Failure", "Queda de energia"),
                    text: app.t(
                        "Cut the power after any write or sync, with the log off and on, and see what survives.",
                        "Corte a energia depois de qualquer gravação ou sync, com o log desligado e ligado, e veja o que sobrevive."
                    )
                ) { app.route = .crash }
                ShortcutCard(
                    course: .database,
                    symbol: "flag.checkered",
                    title: app.t("Challenges", "Desafios"),
                    text: app.t(
                        "The whole database on 100,000 rows, against a budget of pages read.",
                        "O banco inteiro sobre 100.000 linhas, contra um limite de páginas lidas."
                    )
                ) { app.route = .challenges }
            }
        }
    }

    private func partCard(_ part: DatabasePart) -> some View {
        let number = (DatabasePart.allCases.firstIndex(of: part) ?? 0) + 1
        let (symbol, text): (String, String) = switch part {
        case .file: ("doc.text", app.t(
            "Varints, records and pages in SQLite's format, and the pager that keeps them in memory.",
            "Varints, registros e páginas no formato do SQLite, e o pager que os guarda na memória."))
        case .tree: ("point.3.filled.connected.trianglepath.dotted", app.t(
            "The B-tree on those pages: walk it, insert and split, delete, and an index next to the table.",
            "A árvore B sobre essas páginas: percorrer, inserir e dividir, remover, e um índice ao lado da tabela."))
        case .query: ("text.magnifyingglass", app.t(
            "SQL on the trees: the catalog, operators that pull rows, joins and grouping, and a planner that picks the index.",
            "SQL sobre as árvores: o catálogo, operadores que puxam linhas, junções e agrupamento, e um planner que escolhe o índice."))
        case .crash: ("bolt.shield", app.t(
            "SQLite's write-ahead log: frames and checksums, recovery after a crash, the checkpoint and snapshots.",
            "O log de escrita antecipada do SQLite: quadros e somas, recuperação depois de uma queda, o checkpoint e os snapshots."))
        case .closer: ("tablecells", app.t(
            "SQLite's type affinity, its ALTER TABLE by editing the stored schema, and the -shm that lets separate processes share the log.",
            "A afinidade de tipo do SQLite, o ALTER TABLE dele editando o esquema guardado, e o -shm que deixa processos separados dividirem o log."))
        }
        return PartCard(app, part: app.parts[number - 1], number: number, symbol: symbol, text: text)
    }
}

/// As peças em camadas, como uma depende da outra: o que fica mais perto do SQLite (tipos, esquema e
/// -shm) em cima da consulta, a consulta em cima da árvore, a árvore em cima do arquivo, e o log
/// entre o pager e o disco.
private struct LayerMap: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PieceMapHeader(app.t("Your database", "O seu banco"), app: app, pieces: app.allCheckpoints)
            ForEach(Array([DatabasePart.closer, .query, .tree, .file, .crash].enumerated()), id: \.element) { index, part in
                if index > 0 { arrow }
                layer(part)
            }
            arrow
            HStack(spacing: 8) {
                Image(systemName: "internaldrive").foregroundStyle(Theme.tertiary)
                Text(app.t("4,096-byte pages and a -wal on disk, readable by /usr/bin/sqlite3",
                           "páginas de 4.096 bytes e um -wal no disco, legíveis pelo /usr/bin/sqlite3"))
                    .foregroundStyle(Theme.secondary)
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
            .frame(maxWidth: .infinity)
        }
        .padding(18)
        .card()
    }

    private var arrow: some View {
        Image(systemName: "arrow.down")
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.tertiary)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }

    private func layer(_ part: DatabasePart) -> some View {
        let number = (DatabasePart.allCases.firstIndex(of: part) ?? 0) + 1
        return PieceLayer(app.t("\(part.title(.en)) · part \(number)", "\(part.title(.pt)) · parte \(number)"),
                          app: app, pieces: app.content(part).book.checkpoints, selection: Bindable(app).mapPiece)
    }
}

/// O inspector da Visão geral: a peça escolhida no mapa.
struct OverviewInspector: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        let piece = app.checkpoint(id: app.mapPiece)
        PieceInspector(app, piece: piece, lab: piece.map(lab))
    }

    /// O laboratório em que a peça aparece: o log na queda de energia, o -shm nos dois processos.
    private func lab(_ piece: Checkpoint) -> PieceAction {
        let (title, symbol, route): (String, String, Route) = if piece.part == DatabasePart.crash.rawValue {
            (app.t("Open Power Failure", "Abrir a Queda de energia"), "bolt.slash", .crash)
        } else if app.opensProcesses(piece) {
            (app.t("Open Two Processes", "Abrir Dois processos"), "square.on.square.dashed", .processes)
        } else {
            (app.t("Open Pocket Database", "Abrir o Banco de bolso"), "cylinder.split.1x2", .pocket)
        }
        return PieceAction(title: title, symbol: symbol) {
            if app.status(piece).isMine { app.lab.myPieces = true }
            app.route = route
        }
    }
}
