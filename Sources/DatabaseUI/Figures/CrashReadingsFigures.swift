import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum CrashReadingsFigures: String, FigureGroup {
    case powerCutOutcomes = "power-cut-outcomes"
    case commitOrder = "commit-order"

    var body: some View {
        switch self {
        case .powerCutOutcomes: PowerCutOutcomesFigure()
        case .commitOrder: CommitOrderFigure()
        }
    }
}

/// As mesmas gravações, na mesma ordem, e o que o disco tem delas em cada desfecho do corte, com os
/// nomes que a tela Queda de energia dá a eles.
private struct PowerCutOutcomesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    private enum Page { case new, old, torn }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            row(lang.t("The program wrote", "O programa gravou"), lang.t("three pages of the same file, with one sync", "três páginas do mesmo arquivo, com um sync")) {
                asked(2)
                mark("arrow.down.to.line", "sync", Theme.warn)
                asked(7)
                asked(3)
                mark("bolt.fill", lang.t("cut", "corte"), Theme.fail)
            }
            Divider()
            outcome(
                lang.t("Reaches the disk", "Chega ao disco"),
                lang.t("every write before the cut reached the disk", "toda gravação antes do corte chegou ao disco"),
                [.new, .new, .new])
            outcome(
                lang.t("Is lost", "Se perde"),
                lang.t("what was written after the file's last sync is gone", "o que foi gravado depois do último sync do arquivo some"),
                [.new, .old, .old])
            outcome(
                lang.t("Last write torn", "Última pela metade"),
                lang.t("the last write reached the disk only halfway", "a última gravação chegou ao disco só até a metade"),
                [.new, .new, .torn])
        }
    }

    private func outcome(_ name: String, _ note: String, _ pages: [Page]) -> some View {
        row(name, note) {
            onDisk(pages[0], number: 2)
            thread(Theme.warn)
            onDisk(pages[1], number: 7)
            onDisk(pages[2], number: 3)
            thread(Theme.fail)
        }
    }

    /// O nome ao lado das páginas, ou em cima delas quando a largura é pouca.
    private func row(_ name: String, _ note: String, @ViewBuilder cells: () -> some View) -> some View {
        let words = VStack(alignment: .leading, spacing: 2) {
            FigureTitle(name)
            FigureNote(note)
        }
        let strip = HStack(spacing: 6) { cells() }.fixedSize(horizontal: false, vertical: true)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 18) {
                words.frame(width: 220 * scale.figureScale, alignment: .leading)
                strip.frame(minWidth: 380 * scale.figureScale)
            }
            VStack(alignment: .leading, spacing: 7) {
                words
                strip
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func asked(_ page: Int) -> some View {
        label(lang.t("page \(page)", "página \(page)"), color: TokenPalette.identifier)
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity, minHeight: 44 * scale.figureScale)
    }

    @ViewBuilder private func onDisk(_ page: Page, number: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let blue = TokenPalette.identifier
        Group {
            switch page {
            case .new:
                newLabel.frame(maxWidth: .infinity, maxHeight: .infinity).background(blue.opacity(0.2))
                    .overlay(shape.strokeBorder(blue.opacity(0.6)))
            case .old:
                oldLabel.frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(shape.strokeBorder(Theme.tertiary, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
            case .torn:
                VStack(spacing: 0) {
                    newLabel.frame(maxWidth: .infinity, maxHeight: .infinity).background(blue.opacity(0.2))
                    Rectangle().fill(Theme.fail).frame(height: 2)
                    oldLabel.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .overlay(shape.strokeBorder(Theme.fail.opacity(0.7)))
            }
        }
        .clipShape(shape)
        .frame(height: 44 * scale.figureScale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("page \(number)", "página \(number)") + " " + spoken(page))
    }

    private func spoken(_ page: Page) -> String {
        switch page {
        case .new: lang.t("new", "nova")
        case .old: lang.t("old", "velha")
        case .torn: lang.t("half new, half old", "metade nova, metade velha")
        }
    }

    private var newLabel: some View { label(lang.t("new", "nova"), color: TokenPalette.identifier) }
    private var oldLabel: some View { label(lang.t("old", "velha"), color: Theme.secondary) }

    private func label(_ text: String, color: Color) -> some View {
        Text(text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            .foregroundStyle(color)
            .lineLimit(1)
    }

    private func mark(_ symbol: String, _ name: String, _ color: Color) -> some View {
        VStack(spacing: 3) {
            Image(systemName: symbol).font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold)).accessibilityHidden(true)
            label(name, color: color)
        }
        .foregroundStyle(color)
        .frame(width: 40 * scale.figureScale)
    }

    /// A continuação, em cada desfecho, da coluna do sync ou do corte.
    private func thread(_ color: Color) -> some View {
        Rectangle().fill(color.opacity(0.6)).frame(width: 2).frame(width: 40 * scale.figureScale)
            .accessibilityHidden(true)
    }
}

/// Os dois modos passo a passo, de cima para baixo, com cada passo na coluna do arquivo que ele toca.
private struct CommitOrderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    private enum Step {
        case aside(String, symbol: String)
        case database(String, symbol: String)
        case asideSync(String)
        case databaseSync(String)
        case commit
        case later
    }

    var body: some View {
        // Mais longe um modo do outro do que os dois arquivos do mesmo modo.
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 320 * scale.figureScale), spacing: 26, alignment: .top)], spacing: 24) {
            mode(
                "rollback", lang.t("at least 2 syncs before the commit", "pelo menos 2 syncs antes do commit"),
                file: "-journal", tint: TokenPalette.keyword,
                [
                    .aside(lang.t("copy the old pages", "copiar as páginas velhas"), symbol: "doc.on.doc"),
                    .asideSync(lang.t("sync the journal", "sync do journal")),
                    .database(lang.t("write the new pages", "gravar as páginas novas"), symbol: "square.and.pencil"),
                    .databaseSync(lang.t("sync the database", "sync do banco")),
                    .aside(lang.t("delete the journal", "apagar o journal"), symbol: "trash"),
                    .commit,
                ])
            mode(
                "WAL", lang.t("1 sync, and it is the commit", "1 sync, e ele é o commit"),
                file: "-wal", tint: TokenPalette.type,
                [
                    .aside(lang.t("append the new pages", "acrescentar as páginas novas"), symbol: "text.append"),
                    .asideSync(lang.t("sync the log", "sync do log")),
                    .commit,
                    .later,
                    .database(lang.t("copy the pages back", "copiar as páginas de volta"), symbol: "square.and.pencil"),
                    .databaseSync(lang.t("sync the database", "sync do banco")),
                ])
        }
    }

    private func mode(_ name: String, _ cost: String, file: String, tint: Color, _ steps: [Step]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                FigureTitle(name)
                FigureNote(cost)
            }
            VStack(spacing: 7) {
                HStack(spacing: 3) {
                    header(file, tint, mono: true)
                    header(lang.t("database", "banco"), TokenPalette.identifier)
                }
                ForEach(Array(steps.enumerated()), id: \.offset) { _, step in row(step, file, tint) }
            }
            .padding(.vertical, 8)
            .background {
                HStack(spacing: 3) {
                    lane(tint)
                    lane(TokenPalette.identifier)
                }
            }
        }
    }

    private func lane(_ tint: Color) -> some View {
        RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).fill(tint.opacity(0.07))
    }

    private func header(_ text: String, _ tint: Color, mono: Bool = false) -> some View {
        FigureTitle(text, color: tint, mono: mono).frame(maxWidth: .infinity)
    }

    @ViewBuilder private func row(_ step: Step, _ file: String, _ tint: Color) -> some View {
        switch step {
        case .aside(let text, let symbol): cells(left: chip(text, symbol, tint).accessibilityLabel("\(file): \(text)"))
        case .asideSync(let text): cells(left: chip(text, "arrow.down.to.line", Theme.warn))
        case .database(let text, let symbol): cells(right: chip(text, symbol, TokenPalette.identifier).accessibilityLabel(lang.t("database: \(text)", "banco: \(text)")))
        case .databaseSync(let text): cells(right: chip(text, "arrow.down.to.line", Theme.warn))
        case .commit: rule("commit", Theme.pass, dash: [])
        case .later: rule(lang.t("later, in a checkpoint", "mais tarde, num checkpoint"), Theme.secondary, dash: [4, 3])
        }
    }

    private func cells(left: some View = Color.clear.frame(height: 1), right: some View = Color.clear.frame(height: 1)) -> some View {
        HStack(spacing: 3) {
            left.frame(maxWidth: .infinity)
            right.frame(maxWidth: .infinity)
        }
    }

    private func chip(_ text: String, _ symbol: String, _ tint: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return HStack(spacing: 7) {
            Image(systemName: symbol)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 17 * scale.figureScale)
                .accessibilityHidden(true)
            FigureNote(text, color: Theme.text)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 6)
        .frame(minHeight: 44 * scale.figureScale)
        .background(tint.opacity(0.14), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.5)))
        .padding(.horizontal, 6)
        .accessibilityElement(children: .combine)
    }

    /// Uma linha de um lado a outro: o que está acima dela já aconteceu quando ela chega.
    private func rule(_ text: String, _ tint: Color, dash: [CGFloat]) -> some View {
        HStack(spacing: 8) {
            line(tint, dash)
            Text(text)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(tint)
                .fixedSize()
            line(tint, dash)
        }
        .padding(.horizontal, 6)
        .frame(minHeight: 26 * scale.figureScale)
    }

    private func line(_ tint: Color, _ dash: [CGFloat]) -> some View {
        HorizontalLine().stroke(tint, style: StrokeStyle(lineWidth: 1.5, dash: dash)).frame(height: 2)
    }
}

private struct HorizontalLine: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}
