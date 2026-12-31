import Foundation
import LearnCore

/// The measured RTO of RFC 6298, sample by sample, in ms.
package struct RetransmissionTimeout: Hashable, Sendable {
    package struct Step: Hashable, Sendable {
        package let sample: Double
        /// The RTO in effect when this sample's segment left.
        package let before: Double
        package let smoothed: Double
        package let variation: Double
        package let timeout: Double
        /// The ack arrived after the RTO: the segment was retransmitted for nothing.
        package var spurious: Bool { sample > before }
        /// Karn: the sample of a retransmitted segment stayed out of the computation, and the RTO doubled.
        package let discarded: Bool
        /// The computation gave less than the minimum, and the minimum applies.
        package var held: Bool { !discarded && smoothed + 4 * variation < timeout }
    }

    package let steps: [Step]

    /// - floor: the smallest RTO; - karn: discards the sample of what was retransmitted.
    package init(samples: [Double], floor: Double = 0, karn: Bool = true, initial: Double = 1000) {
        var smoothed: Double?, variation = 0.0, timeout = initial
        steps = samples.map { sample in
            let before = timeout
            if karn, sample > before {
                timeout = before * 2
                return Step(sample: sample, before: before, smoothed: smoothed ?? 0, variation: variation, timeout: timeout, discarded: true)
            }
            if let old = smoothed {
                variation = 0.75 * variation + 0.25 * abs(old - sample)
                smoothed = 0.875 * old + 0.125 * sample
            } else {
                smoothed = sample
                variation = sample / 2
            }
            timeout = max(smoothed! + 4 * variation, floor)
            return Step(sample: sample, before: before, smoothed: smoothed!, variation: variation, timeout: timeout, discarded: false)
        }
    }

    /// What a sample did to the computation. The minimum may hold the RTO, and a sample close to
    /// the mean only shrinks the variation if it is larger than the sample's distance from it.
    package func note(at now: Int, _ lang: AppLanguage) -> String {
        let current = steps[now], before = now > 0 ? steps[now - 1] : nil
        func number(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(0...2)).locale(lang.locale)) }
        let late = lang.t("The ack took \(number(current.sample)) ms and the RTO was \(number(current.before)): the segment was resent **for nothing**. ",
                          "O ack levou \(number(current.sample)) ms e o RTO era \(number(current.before)): o segmento foi reenviado **à toa**. ")
        if current.discarded {
            return late + lang.t("Karn throws the sample out, because nobody knows which copy the ack answers, and the RTO doubles.",
                                 "Karn descarta a amostra, porque não se sabe a qual cópia o ack responde, e o RTO dobra.")
        }
        if current.spurious { return late + lang.t("The variation jumps, and the RTO with it.", "A variação salta, e o RTO com ela.") }
        guard let before, before.smoothed > 0 else {
            return lang.t("The first sample. There is no history, so half of it stands in for the variation.", "A primeira amostra. Não há história, e metade dela faz as vezes da variação.")
        }
        let distance = current.sample - before.smoothed
        if abs(distance) < 5 {
            let alike = lang.t("One more sample like the average. ", "Mais uma amostra parecida com a média. ")
            if current.variation < before.variation, current.held {
                return alike + lang.t("The variation shrinks, but the floor holds the RTO at \(number(current.timeout)) ms.", "A variação encolhe, mas o mínimo segura o RTO em \(number(current.timeout)) ms.")
            }
            if current.variation < before.variation, current.timeout < before.timeout {
                return alike + lang.t("The variation shrinks, and the RTO comes down toward the round trip.", "A variação encolhe, e o RTO desce em direção à ida e volta.")
            }
            return alike + lang.t("The variation is already small, and the RTO hardly moves.", "A variação já é pequena, e o RTO quase não se mexe.")
        }
        if distance < 0 {
            return lang.t("The ack came back **fast**, and it still counts as variation: for the formula, a drop is as much a surprise as a rise.", "O ack voltou **rápido**, e isso também conta como variação: para a fórmula, cair é tanta surpresa quanto subir.")
        }
        return lang.t("The average moves only one eighth of the way. The variation reacts faster, and it weighs four times as much.", "A média anda só um oitavo do caminho. A variação reage mais depressa, e pesa quatro vezes mais.")
    }
}
