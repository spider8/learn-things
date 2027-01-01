import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The challenge: tap the stage where the query will stop, before letting it go.
struct StageGuessFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var current = 0
    @State private var guesses: [Int: Guess] = [:]

    private enum Guess: Equatable { case stop(QueryJourney.Station), end }

    private var question: StageGuess { StageGuess.all[current] }
    private var answer: Guess { question.stop.map { .stop($0) } ?? .end }

    var body: some View {
        let guess = guesses[current]
        VStack(spacing: 14) {
            rounds
            FigureSQL(question.sql, size: 13)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            StationStrip(marks: marks(guess), choose: { station in if guess == nil { choose(.stop(station)) } })
            FlowLayout(spacing: 8) {
                Button(lang.t("It gets to the end", "Chega ao fim")) { choose(.end) }
                    .disabled(guess != nil)
                Button(current == StageGuess.all.count - 1 ? lang.t("Start over", "Recomeçar") : lang.t("Next query", "Próxima consulta")) { advance() }
                    .disabled(guess == nil)
            }
            .buttonStyle(.bordered)
            .figureControls()
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            VStack(spacing: 6) {
                verdict(guess).opacity(guess == nil ? 0 : 1)
                FigureNote(guess == nil ? opening : why(current), reserving: [opening] + StageGuess.all.indices.map(why), lines: .center)
                    .frame(maxWidth: 560)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
    }

    private func choose(_ guess: Guess) { withAnimation(still ? nil : .smooth(duration: 0.4)) { guesses[current] = guess } }

    private func advance() {
        withAnimation(still ? nil : .smooth(duration: 0.3)) {
            if current == StageGuess.all.count - 1 { guesses = [:] }
            current = (current + 1) % StageGuess.all.count
        }
    }

    private func marks(_ guess: Guess?) -> [StationStrip.Mark] {
        QueryJourney.Station.allCases.map { station in
            guard guess != nil else { return .ahead }
            guard let stop = question.stop else { return .passed }
            return station == stop ? .failed : station.rawValue < stop.rawValue ? .passed : .ahead
        }
    }

    // MARK: as rodadas

    private var rounds: some View {
        HStack(spacing: 5) {
            ForEach(StageGuess.all.indices, id: \.self) { i in
                let right = guesses[i].map { guess in guess == (StageGuess.all[i].stop.map { .stop($0) } ?? .end) }
                Button { current = i } label: {
                    Text("\(i + 1)")
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                        .foregroundStyle(right == nil ? Theme.text : right! ? Theme.pass : Theme.fail)
                        .frame(width: 24 * scale.figureScale, height: 24 * scale.figureScale)
                        .background((right == nil ? Theme.fill : (right! ? Theme.pass : Theme.fail).opacity(0.18)), in: .circle)
                        .overlay(Circle().strokeBorder(i == current ? accent : .clear, lineWidth: 2))
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(lang.t("Query \(i + 1)", "Consulta \(i + 1)"))
                .accessibilityValue(right == nil ? lang.t("not answered", "sem resposta") : right! ? lang.t("right", "certa") : lang.t("wrong", "errada"))
                .accessibilityAddTraits(i == current ? .isSelected : [])
            }
        }
    }

    private func verdict(_ guess: Guess?) -> some View {
        let right = guess == answer
        let place = question.stop.map { "\($0.name), `\(question.state)`" } ?? lang.t("it gets to the end", "chega ao fim")
        return Label {
            Text(MarkdownText.attributed((right ? lang.t("Right: ", "Certo: ") : lang.t("Not there. The answer: ", "Não é aí. A resposta: ")) + place, size: 13 * min(scale, 1.4)))
        } icon: {
            Image(systemName: right ? "checkmark.circle.fill" : "xmark.circle.fill").accessibilityRemoveTraits(.isSelected)
        }
        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold))
        .foregroundStyle(right ? Theme.pass : Theme.fail)
    }

    // MARK: text

    private var opening: String {
        lang.t("Tap the stage where this query stops, or say that it gets to the end.", "Toque na etapa em que esta consulta para, ou diga que ela chega ao fim.")
    }

    private func why(_ question: Int) -> String {
        switch question {
        case 0: lang.t("The syntax is right. It is the analyzer that knows `name` is a loose column next to an aggregate, with no `GROUP BY`.",
                       "A sintaxe está certa. Quem sabe que `name` é uma coluna solta ao lado de um agregado, sem `GROUP BY`, é o analyzer.")
        case 1: lang.t("The cast from `text` to `int` exists, and the plan is made. The conversion only fails when the first name comes up from the table.",
                       "O cast de `text` para `int` existe, e o plano é feito. A conversão só falha quando o primeiro nome sobe da tabela.")
        case 2: lang.t("After `AND` the grammar expects another condition, and the text ends.",
                       "Depois do `AND` a gramática espera outra condição, e o texto acaba.")
        case 3: lang.t("`'3'` has no type of its own: the analyzer makes it an `integer`, like `id`, and the query runs.",
                       "`'3'` não tem tipo próprio: o analyzer o faz `integer`, como o `id`, e a consulta roda.")
        case 4: lang.t("The same path as the previous one, but `'x'` doesn't become an integer. It is the same `22P02` as query 2, at another stage: there it was data, here it is a constant.",
                       "O mesmo caminho da anterior, mas `'x'` não vira inteiro. É o mesmo `22P02` da consulta 2, em outra etapa: lá era um dado, aqui é uma constante.")
        case 5: lang.t("`CASE` protects against what depends on the row. `1 / 0` doesn't depend on it, and the planner does the math ahead of time.",
                       "O `CASE` protege do que depende da linha. `1 / 0` não depende, e o planner faz a conta antes da hora.")
        case 6: lang.t("Only product 1 has `stock` 12, and the filter discards it before the division. If the table had been read without the `WHERE`, it would fail in the executor.",
                       "Só o produto 1 tem `stock` 12, e o filtro o descarta antes da divisão. Sem o `WHERE`, falharia no executor.")
        default: lang.t("Knowing whether `id` 1 already exists takes looking in the index, and that is work for the executor.",
                        "Saber se o `id` 1 já existe pede uma busca no índice, e isso é trabalho do executor.")
        }
    }
}
