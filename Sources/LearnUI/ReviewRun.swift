import LearnCore
import Observation
import SwiftUI

/// Um exercício refeito na revisão do dia. O curso conta o que aconteceu (abriu uma dica, abriu
/// a solução, passou nos testes) e a revisão decide como foi: sem ajuda acertou, com dicas foi
/// difícil, com a solução ou desistindo errou. A primeira conclusão vale.
@MainActor
@Observable
public final class ReviewRun {
    public let item: String
    public private(set) var usedHints = false
    public private(set) var outcome: ReviewOutcome?
    @ObservationIgnored private let finish: (ReviewOutcome) -> Void
    @ObservationIgnored private let back: () -> Void

    /// `finish` grava o resultado; `back` volta para a revisão.
    public init(item: String, finish: @escaping (ReviewOutcome) -> Void, back: @escaping () -> Void) {
        self.item = item
        self.finish = finish
        self.back = back
    }

    public func hintShown() { usedHints = true }
    public func solutionOpened() { settle(.wrong) }
    public func passed() { settle(usedHints ? .hard : .right) }
    public func giveUp() { settle(.wrong) }
    public func returnToReview() { back() }

    /// O rascunho a guardar para quem sai sem responder; com o resultado, não há mais nenhum.
    public func draft(code: String, hintsShown: Int) -> ReviewDraft? {
        outcome == nil ? ReviewDraft(code: code, hintsShown: hintsShown, usedHints: usedHints) : nil
    }

    /// Continua de um rascunho: as dicas vistas antes ainda contam.
    public func resume(_ draft: ReviewDraft?) {
        if draft?.usedHints == true { hintShown() }
    }

    private func settle(_ next: ReviewOutcome) {
        guard outcome == nil else { return }
        outcome = next
        finish(next)
    }
}

public extension AppLanguage {
    /// No lugar do conselho do "Ver a solução?", com o exercício aberto pela revisão.
    var solutionInReview: String {
        t("In the review, seeing the solution counts as a miss: the exercise comes back tomorrow. A hint only makes it count as hard.",
          "Na revisão, ver a solução conta como erro: o exercício volta amanhã. Uma dica só faz contar como difícil.")
    }

    /// O fim do diálogo de zerar um curso: o que acontece nas páginas do app.
    var resetInAppPages: String {
        t(" The course leaves Review and Weak Spots, and History keeps what you studied.",
          " O curso sai da Revisão e dos Pontos fracos, e o Histórico guarda o que você estudou.")
    }
}

/// A faixa no alto de um exercício refeito na revisão: avisa que o código salvo não muda e,
/// depois do resultado, leva de volta à revisão. `leave` tira o curso do modo revisão.
public struct ReviewBanner: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let run: ReviewRun
    let leave: () -> Void

    public init(run: ReviewRun, leave: @escaping () -> Void) {
        self.run = run
        self.leave = leave
    }

    public var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: max(17 * min(scale, 1.35), 15), weight: .medium))
                .foregroundStyle(color)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text(detail)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if run.outcome == nil {
                Button(lang.t("Give Up", "Desistir")) {
                    run.giveUp()
                    leave()
                    run.returnToReview()
                }
                .help(lang.t("Counts as a miss: the exercise comes back tomorrow", "Conta como erro: o exercício volta amanhã"))
                Button(lang.t("Back to Review", "Voltar à revisão")) {
                    leave()
                    run.returnToReview()
                }
                .help(lang.t("Leaves without an answer: the exercise stays in today's review",
                             "Sai sem resposta: o exercício continua na revisão de hoje"))
            } else {
                Button(lang.t("Back to Review", "Voltar à revisão")) {
                    leave()
                    run.returnToReview()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(color.opacity(0.1))
        .accessibilityElement(children: .contain)
    }

    private var symbol: String {
        switch run.outcome {
        case nil: "clock.arrow.trianglehead.counterclockwise.rotate.90"
        case .right: "checkmark.seal.fill"
        case .hard: "checkmark.circle"
        case .wrong: "xmark.circle.fill"
        }
    }

    private var color: Color {
        switch run.outcome {
        case nil: Theme.link
        case .right: Theme.pass
        case .hard: Theme.warn
        case .wrong: Theme.fail
        }
    }

    private var title: String {
        switch run.outcome {
        case nil: lang.t("Review: redo it from scratch", "Revisão: refaça do zero")
        case .right: lang.t("Review: right.", "Revisão: acertou.")
        case .hard: lang.t("Review: right, with hints.", "Revisão: acertou, com dicas.")
        case .wrong: lang.t("Review: missed.", "Revisão: não foi dessa vez.")
        }
    }

    private var detail: String {
        switch run.outcome {
        case nil: lang.t("Your saved code stays as it was. Hints make it count as hard; the solution, as a miss.",
                         "O código que você salvou continua como estava. Dicas fazem contar como difícil; a solução, como erro.")
        case .right: lang.t("It comes back later than last time.", "Volta mais tarde do que da última vez.")
        case .hard: lang.t("It comes back at the same interval as last time.", "Volta no mesmo intervalo da última vez.")
        case .wrong: lang.t("It comes back tomorrow.", "Volta amanhã.")
        }
    }
}
