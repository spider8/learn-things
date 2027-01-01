import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

/// Challenges: the entire stack, with the student's pieces, under harsher conditions than unit tests.
struct ChallengesView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @State private var width: CGFloat = 0

    private static let cardWidth: CGFloat = 340
    private static let spacing: CGFloat = 14

    var body: some View {
        let board = app.challenges
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(
                    title: app.t("Challenges", "Desafios"),
                    subtitle: app.t(
                        "The whole stack under harsher conditions than unit tests, with a virtual-clock deadline.",
                        "A pilha inteira sob condições piores que as dos testes, com prazo no relógio virtual."
                    )
                ) {
                    Button { Task { await board.runAll() } } label: {
                        Label(app.t("Run all", "Rodar todos"), systemImage: "play.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!board.running.isEmpty)
                }
                piecesNote
                cards
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 20)
            .frame(maxWidth: Theme.labMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        // Back from changing a piece, the results on screen are from the previous version.
        .task(id: board.piecesVersion) { await board.refresh() }
    }

    /// A `Grid` rather than `LazyVGrid` so every card in a row shares height.
    private var cards: some View {
        let all = app.challenges.challenges
        let fitting = max(1, Int((width + Self.spacing) / (Self.cardWidth + Self.spacing)))
        // A last row with a single card would leave the rest of it empty.
        let columns = fitting > 2 && all.count % fitting == 1 ? fitting - 1 : fitting
        let rows = stride(from: 0, to: all.count, by: columns).map {
            Array(all[$0..<min($0 + columns, all.count)])
        }
        return Grid(horizontalSpacing: Self.spacing, verticalSpacing: Self.spacing) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                GridRow {
                    ForEach(row) { ChallengeCard(challenge: $0) }
                }
            }
        }
    }

    private var piecesNote: some View {
        let passing = app.lab.passing.filter { $0.part == Part.tcp.rawValue }
        let elsewhere = app.ownership(of: app.allCheckpoints.filter { $0.part == Part.tcp.rawValue }).elsewhere
        let text = Self.note(mine: passing.map(\.title), elsewhere: elsewhere,
                             wonElsewhere: passing.isEmpty && elsewhere > 0 && app.progress.hasChallengesInOtherLanguage, app.language)
        return Label(text, systemImage: passing.isEmpty ? "info.circle" : "person.crop.circle.badge.checkmark")
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Which pieces go into the challenges. The code and the beaten challenges are per language:
    /// without saying where the pieces solved in the other one are, 0 of 4 looked like lost
    /// progress.
    static func note(mine: [String], elsewhere: Int, wonElsewhere: Bool = false, _ lang: AppLanguage) -> String {
        if mine.isEmpty, elsewhere == 0 {
            return lang.t("None of your pieces passes its tests yet: challenges run with the reference stack and do not count as won.",
                          "Nenhuma peça sua passou nos testes ainda: os desafios rodam só com a referência e não contam como vencidos.")
        }
        if mine.isEmpty {
            let wins = !wonElsewhere ? "" : elsewhere == 1
                ? lang.t(", along with the challenges you won with it", ", com os desafios que venceu com ela")
                : lang.t(", along with the challenges you won with them", ", com os desafios que venceu com elas")
            return elsewhere == 1
                ? lang.t("The piece you solved is saved in Portuguese\(wins). Here the challenges run with the reference stack and do not count as won. Switch the app back to use your piece.",
                         "A peça que você resolveu está guardada em inglês\(wins). Aqui os desafios rodam só com a referência e não contam como vencidos. Volte o idioma do app para usar a sua peça.")
                : lang.t("The \(elsewhere) pieces you solved are saved in Portuguese\(wins). Here the challenges run with the reference stack and do not count as won. Switch the app back to use your pieces.",
                         "As \(elsewhere) peças que você resolveu estão guardadas em inglês\(wins). Aqui os desafios rodam só com a referência e não contam como vencidos. Volte o idioma do app para usar as suas peças.")
        }
        let used = lang.t("Using your pieces that pass their tests: \(mine.joined(separator: ", ")). The rest uses the reference stack.",
                          "Entram as suas peças que passam nos testes: \(mine.joined(separator: ", ")). O resto é a referência.")
        return switch elsewhere {
        case 0: used
        case 1: used + lang.t(" One more is saved in Portuguese: switch the app back to use it.",
                              " Mais uma está guardada em inglês: volte o idioma do app para usá-la.")
        default: used + lang.t(" \(elsewhere) more are saved in Portuguese: switch the app back to use them.",
                               " Mais \(elsewhere) estão guardadas em inglês: volte o idioma do app para usá-las.")
        }
    }
}

private struct ChallengeCard: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let challenge: Challenge

    var body: some View {
        let board = app.challenges
        let outcome = board.outcome(challenge)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(challenge.title).font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .bold))
                Spacer()
                if board.won(challenge) {
                    Label(app.t("won", "vencido"), systemImage: "checkmark.seal.fill")
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35, weight: .bold))
                        .foregroundStyle(Theme.pass)
                }
            }
            Text(challenge.summary)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.45))
                .foregroundStyle(Theme.prose)
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 14) {
                fact(app.t("Deadline", "Prazo"), Challenge.seconds(challenge.deadline, language: app.language))
                fact(app.t("Stresses", "Põe à prova"), challenge.stresses)
            }
            TimeBar(challenge: challenge, reference: board.reference[challenge.id], outcome: outcome,
                    mine: board.ranWithMine.contains(challenge.id))
            result(outcome)
            Spacer(minLength: 0)
            HStack {
                Button { Task { await board.run(challenge) } } label: {
                    Label(
                        outcome == nil ? app.t("Run", "Rodar") : app.t("Run again", "Rodar de novo"),
                        systemImage: "play.fill"
                    )
                }
                .disabled(board.running.contains(challenge.id))
                if board.running.contains(challenge.id) {
                    ProgressView().controlSize(.small).accessibilityLabel(app.t("Running", "Rodando"))
                }
                Spacer()
                Button {
                    if let scenario = NetworkLab.Scenario(rawValue: challenge.id) {
                        app.lab.choose(scenario)
                        app.route = .network
                    }
                } label: {
                    Label(app.t("View in network", "Ver na rede"), systemImage: "point.3.connected.trianglepath.dotted")
                }
            }
            .figureControls()
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
        .overlay {
            if board.won(challenge) {
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).strokeBorder(Theme.pass.opacity(0.4))
            }
        }
        .announcesResult(board.running.contains(challenge.id) ? nil : outcome?.text)
    }

    private func fact(_ name: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            LabelText(name)
            Text(value)
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private func result(_ outcome: ChallengeBoard.Outcome?) -> some View {
        switch outcome {
        case nil:
            Text(app.challenges.running.contains(challenge.id)
                 ? app.t("Running…", "Rodando…")
                 : app.challenges.won(challenge)
                 ? app.t("Won in an earlier session.", "Vencido numa sessão anterior.")
                 : app.t("Not run yet.", "Ainda não rodou."))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
        case .problem(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.fail)
                .fixedSize(horizontal: false, vertical: true)
        case .verdict(let verdict):
            VStack(alignment: .leading, spacing: 4) {
                Label(verdict.reason, systemImage: verdict.passed ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .medium))
                    .foregroundStyle(verdict.passed ? Theme.pass : Theme.fail)
                    .fixedSize(horizontal: false, vertical: true)
                Text(app.language.many(verdict.retransmissions, "retransmission along the way.", "retransmissions along the way.", "retransmissão no caminho.", "retransmissões no caminho."))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4).monospacedDigit())
                    .foregroundStyle(Theme.secondary)
            }
        }
    }
}

/// Your stack's elapsed time against the deadline, with the reference time marked.
private struct TimeBar: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var textScale
    let challenge: Challenge
    let reference: Challenge.Verdict?
    let outcome: ChallengeBoard.Outcome?
    /// Run included at least one student piece; otherwise the whole stack was the reference.
    let mine: Bool

    private var who: String {
        mine ? lang.t("yours", "a sua") : lang.t("no custom pieces", "sem peça sua")
    }

    var body: some View {
        let total = Double(challenge.deadline) * 1.25
        let elapsed: Double = if case .verdict(let v) = outcome { Double(v.endedAt) } else { 0 }
        let barTint: Color = if case .verdict(let v) = outcome { v.passed ? Theme.pass : Theme.fail } else { Theme.pass }
        VStack(alignment: .leading, spacing: 5) {
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    ZeroSafeProgressBar(value: elapsed, total: total, tint: barTint, height: 10)
                        .overlay(Capsule().strokeBorder(Theme.hairline))
                    Rectangle().fill(Theme.text).frame(width: 2, height: 16)
                        .offset(x: w * Double(challenge.deadline) / total - 1)
                    if let reference {
                        Rectangle().fill(SegmentPalette.color(.ack)).frame(width: 2, height: 16)
                            .offset(x: w * min(1, Double(reference.endedAt) / total) - 1)
                    }
                }
                .frame(height: 16)
            }
            .frame(height: 16)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { deadlineKeys; resultKeys }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 12) { deadlineKeys }
                    HStack(spacing: 12) { resultKeys }
                }
            }
            .font(Theme.scaled(11.5, scale: textScale, maxFactor: 1.35).monospacedDigit())
            .foregroundStyle(Theme.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Time against deadline", "Tempo contra o prazo"))
        .accessibilityValue(summary)
    }

    private var summary: String {
        var parts = [lang.t("deadline ", "prazo de ") + Challenge.seconds(challenge.deadline, language: lang)]
        if let reference {
            parts.append(lang.t("reference in ", "referência em ") + Challenge.seconds(reference.endedAt, language: lang))
        }
        if case .verdict(let v) = outcome {
            let status = v.passed ? lang.t("won", "venceu") : lang.t("failed", "não venceu")
            parts.append(lang.t("\(who) in \(Challenge.seconds(v.endedAt, language: lang)), \(status)",
                                "\(who) em \(Challenge.seconds(v.endedAt, language: lang)), \(status)"))
        }
        return parts.joined(separator: "; ")
    }

    @ViewBuilder private var deadlineKeys: some View {
        Text("0 s")
            .font(Theme.scaled(10.5, scale: textScale, maxFactor: 1.3, design: .monospaced))
            .foregroundStyle(Theme.tertiary)
        key(Theme.text, lang.t("deadline, ", "prazo, ") + Challenge.seconds(challenge.deadline, language: lang))
    }

    @ViewBuilder private var resultKeys: some View {
        if let reference {
            key(SegmentPalette.color(.ack), lang.t("reference, ", "referência, ") + Challenge.seconds(reference.endedAt, language: lang))
        }
        if case .verdict(let v) = outcome {
            key(v.passed ? Theme.pass : Theme.fail, "\(who), \(Challenge.seconds(v.endedAt, language: lang))")
        }
    }

    private func key(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            Rectangle().fill(color).frame(width: 2, height: 10)
            Text(text).lineLimit(1)
        }
    }
}

/// Challenges inspector: how to read results.
struct ChallengesInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                LabelText(app.t("Lab", "Laboratório"))
                Text(app.t("Challenges", "Desafios")).font(Theme.panelTitle(scale)).accessibilityAddTraits(.isHeader)
                MarkdownText(text: app.texts.challenges.guide, size: 13)
                TipBox(
                    title: app.t(
                        "\(app.challenges.wonCount) of \(app.challenges.challenges.count) won",
                        "\(app.challenges.wonCount) de \(app.challenges.challenges.count) vencidos"
                    ),
                    text: app.texts.challenges.tip
                )
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
    }
}
