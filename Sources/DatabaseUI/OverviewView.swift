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
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                heroHeader
                VStack(alignment: .leading, spacing: 20) {
                    continueCard
                    PieceMap()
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

    private var heroHeader: some View {
        let washOpacity = scheme == .dark ? 0.22 : 0.14
        let all = app.allCheckpoints
        let solved = all.filter { app.progress.progress($0.id).solved }.count
        return ZStack(alignment: .bottomLeading) {
            LinearGradient(
                stops: [
                    .init(color: CourseID.database.color.opacity(washOpacity), location: 0),
                    .init(color: CourseID.database.color.opacity(washOpacity * 0.45), location: 0.55),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .backgroundExtensionEffect()

            VStack(alignment: .leading, spacing: 10) {
                Text(CourseID.database.title(app.language))
                    .font(Theme.display(min(scale, 1.45)))
                    .tracking(-0.4)
                    .foregroundStyle(Theme.text)
                Text(app.t(
                    "A relational database, from the bytes up. You write the pieces in TypeScript, and the file they make opens in the real SQLite.",
                    "Um banco relacional, a partir dos bytes. Você escreve as peças em TypeScript, e o arquivo que elas fazem abre no SQLite de verdade."
                ))
                    .font(Theme.scaled(16, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 12) {
                    ZeroSafeProgressBar(value: Double(solved), total: Double(max(all.count, 1)), tint: CourseID.database.color, height: 6)
                        .frame(maxWidth: 220)
                    Text(app.t("\(solved) of \(all.count) pieces built", "\(solved) de \(all.count) peças construídas"))
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, 28)
            .padding(.top, 74)
            .padding(.bottom, 20)
            .frame(maxWidth: Theme.overviewGridMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private var continueCard: some View {
        if let next = app.nextCheckpoint {
            let saved = app.progress.progress(next.id)
            let concept = next.concept.prefix(1).uppercased() + next.concept.dropFirst()
            ShortcutCard(
                course: .database,
                symbol: "arrow.right.circle.fill",
                title: app.progress.hasStarted
                    ? app.t("Continue: \(next.title)", "Continuar: \(next.title)")
                    : app.t("Start: \(next.title)", "Começar: \(next.title)"),
                text: saved.total > 0 && !saved.solved
                    ? app.t("\(saved.passed) of \(saved.total) tests passing. \(concept).", "\(saved.passed) de \(saved.total) testes passando. \(concept).")
                    : "Checkpoint \(next.number): \(next.concept).",
                prominent: true
            ) { app.route = .checkpoint(next.id) }
        } else {
            ShortcutCard(
                course: .database,
                symbol: "checkmark.seal.fill",
                title: app.t("The database is yours", "O banco é seu"),
                text: app.t(
                    "All \(app.allCheckpoints.count) pieces passed every test. Run the Challenges with your pieces: the last one cuts the power at every point.",
                    "As \(app.allCheckpoints.count) peças passaram em todos os testes. Rode os Desafios com as suas peças: o último corta a energia em todo ponto."
                ),
                prominent: true
            ) {
                app.lab.myPieces = true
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
        let content = app.content(part)
        let pieces = content.book.checkpoints
        let solved = pieces.filter { app.progress.progress($0.id).solved }.count
        let next = content.readings.first { !app.progress.isRead($0.id) }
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
        return ShortcutCard(
            course: .database,
            symbol: symbol,
            title: app.t("Part \(number): \(part.title(.en)) · \(solved) of \(pieces.count)",
                         "Parte \(number): \(part.title(.pt)) · \(solved) de \(pieces.count)"),
            text: text
        ) {
            if let next {
                app.route = .reading(next.id)
            } else if let piece = pieces.first(where: { !app.progress.progress($0.id).solved }) ?? pieces.first {
                app.route = .checkpoint(piece.id)
            }
        }
    }
}

/// As peças em camadas, como uma depende da outra: o que fica mais perto do SQLite (tipos, esquema e
/// -shm) em cima da consulta, a consulta em cima da árvore, a árvore em cima do arquivo, e o log
/// entre o pager e o disco.
private struct PieceMap: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.textScale) private var scale
    @State private var width = CGFloat.infinity

    var body: some View {
        let all = app.allCheckpoints
        let mine = all.filter { app.status($0).isMine }.count
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(app.t("Your database", "O seu banco"))
                    .font(Theme.scaled(16, scale: scale, maxFactor: 1.4, weight: .bold))
                    .foregroundStyle(Theme.text)
                Spacer()
                Text(app.t("\(mine) of \(all.count) pieces are yours", "\(mine) de \(all.count) peças são suas"))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold).monospacedDigit())
                    .foregroundStyle(mine > 0 ? Theme.pass : Theme.secondary)
            }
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
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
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
        let checkpoints = app.content(part).book.checkpoints
        let number = (DatabasePart.allCases.firstIndex(of: part) ?? 0) + 1
        return VStack(alignment: .leading, spacing: 6) {
            LabelText(app.t("\(part.title(.en)) · part \(number)", "\(part.title(.pt)) · parte \(number)"))
            let columns = width >= 700 ? 4 : 2
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(Array(stride(from: 0, to: checkpoints.count, by: columns)), id: \.self) { start in
                    GridRow {
                        ForEach(checkpoints[start..<min(start + columns, checkpoints.count)]) { checkpoint in
                            PieceButton(checkpoint: checkpoint, status: app.status(checkpoint), selected: app.mapPiece == checkpoint.id) {
                                withAnimation(reduceMotion ? nil : .smooth(duration: 0.2)) { app.mapPiece = checkpoint.id }
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct PieceButton: View {
    @Environment(\.textScale) private var scale
    let checkpoint: Checkpoint
    let status: PieceStatus
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(checkpoint.title)
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.35, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.text)
                    Spacer(minLength: 4)
                    Text("\(checkpoint.number)")
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.3, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.tertiary)
                }
                Text(checkpoint.role ?? checkpoint.concept)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                StatusBadge(status: status)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
                    .strokeBorder(selected ? Theme.link : Theme.hairline, lineWidth: selected ? 2 : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(checkpoint.concept)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct StatusLegend: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 18) { items }
            VStack(alignment: .leading, spacing: 6) { items }
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
        .foregroundStyle(Theme.secondary)
    }

    @ViewBuilder private var items: some View {
        item(.mine, lang.t("passes every test", "passa em todos os testes"))
        item(.mineEarlier, lang.t("your last version that passed; the code changed since", "a sua última versão que passou; o código mudou depois"))
        item(.building, lang.t("started; some tests still fail", "começada; algum teste ainda falha"))
        item(.reference, lang.t("the built-in piece, until you write your own", "a do curso, até você escrever a sua"))
    }

    private func item(_ status: PieceStatus, _ text: String) -> some View {
        HStack(spacing: 6) {
            StatusBadge(status: status)
            Text(text).fixedSize()
        }
    }
}

/// O inspector da Visão geral: a peça escolhida no mapa.
struct OverviewInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            if let checkpoint = app.checkpoint(id: app.mapPiece) {
                let saved = app.progress.progress(checkpoint.id)
                let status = app.status(checkpoint)
                let readings = app.allReadings
                let crash = checkpoint.part == DatabasePart.crash.rawValue
                let closer = app.opensProcesses(checkpoint)
                VStack(alignment: .leading, spacing: 14) {
                    LabelText(app.t("Selected piece", "Peça selecionada"))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(checkpoint.title)
                            .font(Theme.panelTitle(scale).monospaced())
                            .foregroundStyle(Theme.text)
                        Text("Checkpoint \(checkpoint.number) · \(checkpoint.role ?? checkpoint.concept)")
                            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(Theme.secondary)
                        Text(app.t("You write ", "Você escreve ") + checkpoint.pieces.joined(separator: ", "))
                            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                            .foregroundStyle(Theme.secondary)
                    }
                    MarkdownText(text: firstParagraph(checkpoint), size: 13)
                    if let chapter = readings.first(where: { $0.id == checkpoint.chapter }) {
                        Button { app.route = .reading(chapter.id) } label: {
                            Label(app.t("Chapter: \(chapter.title)", "Capítulo: \(chapter.title)"), systemImage: "book")
                        }
                        .buttonStyle(.link)
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                    }
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                        GridRow {
                            Text(app.t("Tests", "Testes")).foregroundStyle(Theme.secondary)
                            Text(saved.total > 0
                                 ? app.t("\(saved.passed) of \(saved.total)", "\(saved.passed) de \(saved.total)")
                                 : app.t("not run yet", "ainda não rodou")).fontWeight(.semibold)
                        }
                        GridRow {
                            Text(app.t("Status", "Situação")).foregroundStyle(Theme.secondary)
                            StatusBadge(status: status)
                        }
                    }
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4).monospacedDigit())
                    VStack(alignment: .leading, spacing: 8) {
                        Button { app.route = .checkpoint(checkpoint.id) } label: {
                            Label(status == .reference ? app.t("Start this piece", "Começar esta peça") : app.t("Open checkpoint", "Abrir o checkpoint"),
                                  systemImage: "chevron.left.forwardslash.chevron.right")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        Button {
                            if status.isMine { app.lab.myPieces = true }
                            app.route = crash ? .crash : closer ? .processes : .pocket
                        } label: {
                            Label(crash ? app.t("Open Power Failure", "Abrir a Queda de energia")
                                  : closer ? app.t("Open Two Processes", "Abrir Dois processos")
                                  : app.t("Open Pocket Database", "Abrir o Banco de bolso"),
                                  systemImage: crash ? "bolt.slash" : closer ? "square.on.square.dashed" : "cylinder.split.1x2")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .controlSize(.large)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
    }

    private func firstParagraph(_ checkpoint: Checkpoint) -> String {
        let text = checkpoint.reading?.text ?? checkpoint.summary
        return text.components(separatedBy: "\n\n").first ?? text
    }
}
