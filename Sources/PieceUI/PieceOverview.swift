import LearnCore
import LearnUI
import PieceCore
import SwiftUI

/// Where to go next in a piece course.
package enum PieceResume {
    /// A reading still missing, and the piece for whoever prefers to go straight to the code.
    case reading(Reading, skipTo: Checkpoint)
    case piece(Checkpoint)
}

extension PieceCourse {
    /// The pieces that count toward finishing the course: the ones off the path don't.
    package var requiredPieces: [Checkpoint] { parts.filter { !$0.isOptional }.flatMap(\.book.checkpoints) }

    /// The first item left to do in sidebar order, readings included: `nil` with all pieces solved.
    /// Whoever has already worked on the next piece stays on it, even with a reading left behind.
    package var resume: PieceResume? {
        guard let next = requiredPieces.first(where: { !progress.progress($0.id).solved }) else { return nil }
        guard status(next) == .reference else { return .piece(next) }
        for part in parts where !part.isOptional {
            if let reading = part.readings.first(where: { !progress.isRead($0.id) }) { return .reading(reading, skipTo: next) }
            if part.book.checkpoint(id: next.id) != nil { break }
        }
        return .piece(next)
    }

    /// The pieces the lab runs with the learner's code. The code is per language, and what was
    /// solved counts in both: the ones done only in the other are reported separately.
    package func ownership(of pieces: [Checkpoint]) -> (mine: Int, elsewhere: Int) {
        let mine = pieces.count { status($0).isMine }
        let elsewhere = pieces.count { status($0) == .reference && progress.progress($0.id).solved }
        return (mine, elsewhere)
    }
}

/// Which of the learner's pieces a lab is running. The ones solved in the other language stay in
/// that file, and the reference takes their place: without saying so, they looked lost.
package enum LabPieces {
    /// The course is done, and the code of `elsewhere` pieces is in the other language: nothing
    /// here is "yours" yet. `nil` with none there.
    package static func solved(all total: Int, elsewhere: Int, _ lang: AppLanguage) -> String? {
        switch elsewhere {
        case 0: nil
        case total: lang.t("You solved all \(total) pieces in Portuguese, and their code is saved there. Switch the app back to use it.",
                           "Você resolveu as \(total) peças em inglês, e o código delas ficou guardado lá. Volte o idioma do app para usá-lo.")
        case 1: lang.t("You solved all \(total) pieces, one of them in Portuguese. Its code is saved there: switch the app back to use it.",
                       "Você resolveu as \(total) peças, uma delas em inglês. O código dela ficou guardado lá: volte o idioma do app para usá-lo.")
        default: lang.t("You solved all \(total) pieces, \(elsewhere) of them in Portuguese. Their code is saved there: switch the app back to use it.",
                        "Você resolveu as \(total) peças, \(elsewhere) delas em inglês. O código delas ficou guardado lá: volte o idioma do app para usá-lo.")
        }
    }

    /// `lab` is what runs, with the article: "the editor", "the browser".
    /// `split` breaks down `elsewhere`, where the course has more than one count: "2 from the
    /// stack, 5 from HTTP".
    package static func note(mine: [String], of total: Int, elsewhere: Int, split: String? = nil, lab: String, _ lang: AppLanguage) -> String {
        if mine.isEmpty, elsewhere == 0 {
            return lang.t("None of your pieces passes every test yet: \(lab) runs on the reference.",
                          "Nenhuma peça sua passa em todos os testes ainda: \(lab) roda na referência.")
        }
        if mine.isEmpty {
            return elsewhere == 1
                ? lang.t("The piece you solved is saved in Portuguese, so \(lab) runs on the reference. Switch the app back to use it.",
                         "A peça que você resolveu está guardada em inglês, e \(lab) roda na referência. Volte o idioma do app para usá-la.")
                : lang.t("The \(elsewhere) pieces you solved\(split.map { " (\($0))" } ?? "") are saved in Portuguese, so \(lab) runs on the reference. Switch the app back to use them.",
                         "As \(elsewhere) peças que você resolveu\(split.map { " (\($0))" } ?? "") estão guardadas em inglês, e \(lab) roda na referência. Volte o idioma do app para usá-las.")
        }
        if mine.count == total {
            return lang.t("All \(total) pieces are yours: \(lab) runs entirely on your code.",
                          "As \(total) peças são suas: \(lab) inteiro roda no seu código.")
        }
        let used = lang.t("Your pieces in use: \(mine.joined(separator: ", ")). The rest is the reference.",
                          "Suas peças em uso: \(mine.joined(separator: ", ")). O resto é a referência.")
        return switch elsewhere {
        case 0: used
        case 1: used + lang.t(" One more is saved in Portuguese: switch the app back to use it.",
                              " Mais uma está guardada em inglês: volte o idioma do app para usá-la.")
        default: used + lang.t(" \(elsewhere) more are saved in Portuguese: switch the app back to use them.",
                               " Mais \(elsewhere) estão guardadas em inglês: volte o idioma do app para usá-las.")
        }
    }
}

/// The Overview's opening: the course name, what gets built and how many pieces have passed.
package struct PieceHero: View {
    @Environment(\.textScale) private var scale
    @Environment(\.colorScheme) private var scheme
    let app: any PieceCourse
    let tagline: String
    /// What the total is made of, when the course has more than one count ("6 from the stack, 7 from HTTP").
    let detail: String?

    package init(_ app: any PieceCourse, tagline: String, detail: String? = nil) {
        self.app = app
        self.tagline = tagline
        self.detail = detail
    }

    package var body: some View {
        let course = app.study.course
        let wash = scheme == .dark ? 0.22 : 0.14
        let all = app.requiredPieces
        let solved = all.count { app.progress.progress($0.id).solved }
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                stops: [
                    .init(color: course.color.opacity(wash), location: 0),
                    .init(color: course.color.opacity(wash * 0.45), location: 0.55),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .backgroundExtensionEffect()

            VStack(alignment: .leading, spacing: 10) {
                Text(course.title(app.language))
                    .font(Theme.display(scale))
                    .accessibilityAddTraits(.isHeader)
                    .tracking(-0.4)
                    .foregroundStyle(Theme.text)
                Text(tagline)
                    .font(Theme.scaled(16, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 12) {
                    ZeroSafeProgressBar(value: Double(solved), total: Double(max(all.count, 1)), tint: course.color, height: 6)
                        .frame(maxWidth: 220)
                        .accessibilityHidden(true)
                    Text(app.t("\(solved) of \(all.count) pieces built", "\(solved) de \(all.count) peças construídas") + (detail.map { ": " + $0 } ?? ""))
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
}

/// The card for moving on: the missing reading, with the piece as a second option, or the piece
/// itself. With everything solved, the course's `finished` card.
package struct ResumeCards<Finished: View>: View {
    let app: any PieceCourse
    let finished: Finished

    package init(_ app: any PieceCourse, @ViewBuilder finished: () -> Finished) {
        self.app = app
        self.finished = finished()
    }

    package var body: some View {
        let course = app.study.course
        switch app.resume {
        case .reading(let reading, let piece):
            VStack(spacing: 12) {
                ShortcutCard(course: course, symbol: "book.fill",
                             title: (app.progress.hasStarted ? app.t("Read: ", "Ler: ") : app.t("Start: ", "Começar: ")) + reading.title,
                             text: reading.summary, prominent: true) { app.openReading(reading.id) }
                ShortcutCard(course: course, symbol: "chevron.left.forwardslash.chevron.right",
                             title: app.t("Go straight to the piece: \(piece.title)", "Ir direto à peça: \(piece.title)"),
                             text: "\(piece.badge): \(Self.sentence(piece.concept))") { app.openCheckpoint(piece.id) }
            }
        case .piece(let piece):
            let saved = app.progress.progress(piece.id)
            let concept = Self.sentence(piece.concept.prefix(1).uppercased() + piece.concept.dropFirst())
            ShortcutCard(course: course, symbol: "arrow.right.circle.fill",
                         title: (app.progress.hasStarted ? app.t("Continue: ", "Continuar: ") : app.t("Start: ", "Começar: ")) + piece.title,
                         text: saved.total > 0
                             ? app.t("\(saved.passed) of \(saved.total) tests passing. \(concept)", "\(saved.passed) de \(saved.total) testes passando. \(concept)")
                             : "\(piece.badge): \(Self.sentence(piece.concept))",
                         prominent: true) { app.openCheckpoint(piece.id) }
        case nil:
            finished
        }
    }

    /// In the projection course each piece's concept is already a question.
    private static func sentence(_ concept: String) -> String { concept.hasSuffix("?") ? concept : concept + "." }
}

/// The finished course card. `title` and `text` apply when all pieces are the learner's in this language.
package struct FinishedCard: View {
    let app: any PieceCourse
    let title: String
    let text: String
    let action: () -> Void

    package init(_ app: any PieceCourse, title: String, text: String, action: @escaping () -> Void) {
        self.app = app
        self.title = title
        self.text = text
        self.action = action
    }

    package var body: some View {
        let all = app.requiredPieces
        let elsewhere = LabPieces.solved(all: all.count, elsewhere: app.ownership(of: all).elsewhere, app.language)
        ShortcutCard(course: app.study.course, symbol: "checkmark.seal.fill",
                     title: elsewhere == nil ? title : app.t("Every piece is solved", "Todas as peças resolvidas"),
                     text: elsewhere ?? text, prominent: true, action: action)
    }
}

/// The piece map's title and how many of them are the learner's in this language.
package struct PieceMapHeader: View {
    @Environment(\.textScale) private var scale
    let title: String
    let app: any PieceCourse
    let pieces: [Checkpoint]
    let noun: String

    /// `noun` says which pieces the map counts, when it isn't all of them ("stack pieces").
    package init(_ title: String, app: any PieceCourse, pieces: [Checkpoint], noun: String? = nil) {
        self.title = title
        self.app = app
        self.pieces = pieces
        self.noun = noun ?? app.t("pieces", "peças")
    }

    package var body: some View {
        let count = app.ownership(of: pieces)
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(Theme.scaled(16, scale: scale, maxFactor: 1.4, weight: .bold))
                .foregroundStyle(Theme.text)
            Spacer(minLength: 12)
            Text(Self.text(count, of: pieces.count, noun: noun, app.language))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold).monospacedDigit())
                .foregroundStyle(count.mine > 0 ? Theme.pass : Theme.secondary)
                .multilineTextAlignment(.trailing)
        }
    }

    static func text(_ count: (mine: Int, elsewhere: Int), of total: Int, noun: String, _ lang: AppLanguage) -> String {
        let mine = lang.t("\(count.mine) of \(total) \(noun) are yours", "\(count.mine) de \(total) \(noun) são suas")
        guard count.elsewhere > 0 else { return mine }
        return mine + lang.t(" · \(count.elsewhere) more in Portuguese", " · mais \(count.elsewhere) em inglês")
    }
}

/// The pieces by part, in the order the course builds them. Choosing one shows it in the panel.
package struct PieceMap: View {
    let title: String
    let app: any PieceCourse
    @Binding var selection: String

    package init(_ title: String, app: any PieceCourse, selection: Binding<String>) {
        self.title = title
        self.app = app
        _selection = selection
    }

    package var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PieceMapHeader(title, app: app, pieces: app.allCheckpoints)
            ForEach(Array(app.parts.enumerated()), id: \.offset) { i, part in
                PieceLayer(app.t("Part \(i + 1) · \(part.readingsTitle)", "Parte \(i + 1) · \(part.readingsTitle)"),
                           app: app, pieces: part.book.checkpoints, selection: $selection)
            }
        }
        .padding(18)
        .card()
    }
}

/// A part's pieces on the map, four, two or one per row.
package struct PieceLayer: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.textScale) private var scale
    @State private var width = CGFloat.infinity
    let title: String
    let app: any PieceCourse
    let pieces: [Checkpoint]
    @Binding var selection: String

    package init(_ title: String, app: any PieceCourse, pieces: [Checkpoint], selection: Binding<String>) {
        self.title = title
        self.app = app
        self.pieces = pieces
        _selection = selection
    }

    package var body: some View {
        let columns = PieceTitle.columns(for: pieces.map(\.title), in: width, scale: scale)
        let cell = (width - CGFloat(columns - 1) * 8) / CGFloat(columns)
        VStack(alignment: .leading, spacing: 6) {
            LabelText(title)
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(Array(stride(from: 0, to: pieces.count, by: columns)), id: \.self) { start in
                    GridRow {
                        ForEach(pieces[start..<min(start + columns, pieces.count)]) { piece in
                            PieceButton(piece: piece, status: app.status(piece), selected: selection == piece.id,
                                        titleSize: PieceTitle.size(piece.title, cell: cell, scale: scale)) {
                                withAnimation(reduceMotion ? nil : .smooth(duration: 0.2)) { selection = piece.id }
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

/// A piece's name on the map card. SwiftUI's text splits in the middle a word that doesn't fit the
/// line ("compartilhad/o"): the font shrinks a bit, and, if that isn't enough, the map uses fewer
/// columns.
package enum PieceTitle {
    static func natural(_ scale: CGFloat) -> CGFloat { 13 * min(scale, 1.35) }

    /// How much of the natural font size fits in the longest word, on a card of width `cell`.
    private static func fit(_ title: String, cell: CGFloat, scale: CGFloat) -> CGFloat {
        let font = NSFont.monospacedSystemFont(ofSize: natural(scale), weight: .semibold)
        let longest = title.split(separator: " ").map { (String($0) as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        // The card's margins, the number and the gap between the two.
        let room = cell - 24 - 4 - 18 * min(scale, 1.3)
        return longest > 0 ? min(1, room / (longest + 1)) : 1
    }

    package static func columns(for titles: [String], in width: CGFloat, scale: CGFloat) -> Int {
        [4, 2].first { count in
            (count == 2 || width >= 700)
                && titles.allSatisfy { fit($0, cell: (width - CGFloat(count - 1) * 8) / CGFloat(count), scale: scale) >= 0.85 }
        } ?? 1
    }

    package static func size(_ title: String, cell: CGFloat, scale: CGFloat) -> CGFloat {
        natural(scale) * fit(title, cell: cell, scale: scale)
    }
}

private struct PieceButton: View {
    @Environment(\.textScale) private var scale
    let piece: Checkpoint
    let status: PieceStatus
    let selected: Bool
    let titleSize: CGFloat
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(piece.title)
                        .font(.system(size: titleSize, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.text)
                    Spacer(minLength: 4)
                    Text("\(piece.number)")
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.3, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.tertiary)
                }
                Text(piece.role ?? piece.concept)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                StatusBadge(status: status)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Theme.fill, in: shape)
            .overlay(shape.strokeBorder(selected ? Theme.link : Theme.hairline, lineWidth: selected ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(piece.concept)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// What each map badge means: on one line, or one per line, with the sentences wrapping.
package struct StatusLegend: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    package init() {}

    package var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 18) { items }.fixedSize()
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
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            StatusBadge(status: status)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The Overview panel: the piece chosen on the map. `lab` opens the lab with it.
package struct PieceInspector: View {
    @Environment(\.textScale) private var scale
    let app: any PieceCourse
    let piece: Checkpoint?
    let lab: PieceAction?

    package init(_ app: any PieceCourse, piece: Checkpoint?, lab: PieceAction? = nil) {
        self.app = app
        self.piece = piece
        self.lab = lab
    }

    package var body: some View {
        ScrollView {
            if let piece {
                let saved = app.progress.progress(piece.id)
                let status = app.status(piece)
                VStack(alignment: .leading, spacing: 14) {
                    LabelText(app.t("Selected piece", "Peça selecionada"))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(piece.title)
                            .font(Theme.panelTitle(scale).monospaced())
                            .accessibilityAddTraits(.isHeader)
                            .foregroundStyle(Theme.text)
                        Text("\(piece.badge) · \(piece.role ?? piece.concept)")
                            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(Theme.secondary)
                        Text(app.t("You write ", "Você escreve ") + piece.pieces.joined(separator: ", "))
                            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                            .foregroundStyle(Theme.secondary)
                    }
                    MarkdownText(text: firstParagraph(piece), size: 13)
                    if let chapter = app.parts.flatMap(\.readings).first(where: { $0.id == piece.chapter }) {
                        Button { app.openReading(chapter.id) } label: {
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
                        Button { app.openCheckpoint(piece.id) } label: {
                            Label(status == .reference ? app.t("Start this piece", "Começar esta peça") : app.t("Open checkpoint", "Abrir o checkpoint"),
                                  systemImage: "chevron.left.forwardslash.chevron.right")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        if let lab {
                            Button(action: lab.perform) {
                                Label(lab.title, systemImage: lab.symbol).frame(maxWidth: .infinity)
                            }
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

    private func firstParagraph(_ piece: Checkpoint) -> String {
        let text = piece.reading?.text ?? piece.summary
        return text.components(separatedBy: "\n\n").first ?? text
    }
}

/// A course part in the shortcuts: opens the first missing reading or the first unsolved piece.
package struct PartCard: View {
    let app: any PieceCourse
    let part: PiecePart
    let number: Int
    let symbol: String
    let text: String

    package init(_ app: any PieceCourse, part: PiecePart, number: Int, symbol: String, text: String) {
        self.app = app
        self.part = part
        self.number = number
        self.symbol = symbol
        self.text = text
    }

    package var body: some View {
        let pieces = part.book.checkpoints
        let solved = pieces.count { app.progress.progress($0.id).solved }
        ShortcutCard(course: app.study.course, symbol: symbol,
                     title: app.t("Part \(number): \(part.readingsTitle) · \(solved) of \(pieces.count)",
                                  "Parte \(number): \(part.readingsTitle) · \(solved) de \(pieces.count)"),
                     text: text) {
            if let next = part.readings.first(where: { !app.progress.isRead($0.id) }) {
                app.openReading(next.id)
            } else if let piece = pieces.first(where: { !app.progress.progress($0.id).solved }) ?? pieces.first {
                app.openCheckpoint(piece.id)
            }
        }
    }
}
