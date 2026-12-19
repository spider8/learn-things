import DatabaseCore
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI

/// Visão geral: as oito peças em duas camadas, quais já são suas, e por onde seguir.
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
        .ignoresSafeArea(edges: .top)
        .scrollEdgeEffectHidden(true, for: .top)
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
                title: app.t("Continue: \(next.title)", "Continuar: \(next.title)"),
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
                    "All \(app.allCheckpoints.count) pieces passed every test. Turn on My pieces in the Pocket Database and check the file with SQLite.",
                    "As \(app.allCheckpoints.count) peças passaram em todos os testes. Ligue Minhas peças no Banco de bolso e confira o arquivo com o SQLite."
                ),
                prominent: true
            ) {
                app.lab.myPieces = true
                app.route = .pocket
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
                ShortcutCard(
                    course: .database,
                    symbol: "cylinder.split.1x2",
                    title: app.t("Pocket Database", "Banco de bolso"),
                    text: app.t(
                        "Run SQL on a real file and watch which pages each command reads, writes and splits.",
                        "Rode SQL num arquivo de verdade e veja que páginas cada comando lê, grava e divide."
                    )
                ) { app.route = .pocket }
                .gridCellColumns(2)
            }
        }
    }

    private func partCard(_ part: DatabasePart) -> some View {
        let file = part == .file
        let readings = file ? app.fileReadings : app.treeReadings
        let pieces = (file ? app.fileBook : app.treeBook).checkpoints
        let solved = pieces.filter { app.progress.progress($0.id).solved }.count
        let next = readings.first { !app.progress.isRead($0.id) }
        return ShortcutCard(
            course: .database,
            symbol: file ? "doc.text" : "point.3.filled.connected.trianglepath.dotted",
            title: file
                ? app.t("Part 1: The File · \(solved) of \(pieces.count)", "Parte 1: O arquivo · \(solved) de \(pieces.count)")
                : app.t("Part 2: The Tree · \(solved) of \(pieces.count)", "Parte 2: A árvore · \(solved) de \(pieces.count)"),
            text: file
                ? app.t("Varints, records and pages in SQLite's format, and the pager that keeps them in memory.",
                        "Varints, registros e páginas no formato do SQLite, e o pager que os guarda na memória.")
                : app.t("The B-tree on those pages: walk it, insert and split, delete, and an index next to the table.",
                        "A árvore B sobre essas páginas: percorrer, inserir e dividir, remover, e um índice ao lado da tabela.")
        ) {
            if let next {
                app.route = .reading(next.id)
            } else if let piece = pieces.first(where: { !app.progress.progress($0.id).solved }) ?? pieces.first {
                app.route = .checkpoint(piece.id)
            }
        }
    }
}

/// As peças em camadas: o arquivo embaixo, a árvore em cima, como uma depende da outra.
private struct PieceMap: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.textScale) private var scale
    @State private var width = CGFloat.infinity

    var body: some View {
        let all = app.allCheckpoints
        let mine = all.filter { app.status($0) == .mine }.count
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
            layer(app.t("The tree · part 2", "A árvore · parte 2"), app.treeBook.checkpoints)
            Image(systemName: "arrow.down")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.tertiary)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            layer(app.t("The file · part 1", "O arquivo · parte 1"), app.fileBook.checkpoints)
            HStack(spacing: 8) {
                Image(systemName: "internaldrive").foregroundStyle(Theme.tertiary)
                Text(app.t("4096-byte pages on disk, readable by /usr/bin/sqlite3",
                           "páginas de 4096 bytes no disco, legíveis pelo /usr/bin/sqlite3"))
                    .foregroundStyle(Theme.secondary)
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
            .frame(maxWidth: .infinity)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .padding(18)
        .card()
    }

    private func layer(_ title: String, _ checkpoints: [Checkpoint]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(title)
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
                    .lineLimit(2, reservesSpace: true)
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
                let readings = app.fileReadings + app.treeReadings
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
                            if status == .mine { app.lab.myPieces = true }
                            app.route = .pocket
                        } label: {
                            Label(app.t("Open Pocket Database", "Abrir o Banco de bolso"), systemImage: "cylinder.split.1x2")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .controlSize(.large)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }

    private func firstParagraph(_ checkpoint: Checkpoint) -> String {
        let text = checkpoint.reading?.text ?? checkpoint.summary
        return text.components(separatedBy: "\n\n").first ?? text
    }
}
