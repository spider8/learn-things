import Foundation

/// O RTO medido da RFC 6298, amostra por amostra, em ms.
package struct RetransmissionTimeout: Hashable, Sendable {
    package struct Step: Hashable, Sendable {
        package let sample: Double
        /// O RTO que valia quando o segmento desta amostra saiu.
        package let before: Double
        package let smoothed: Double
        package let variation: Double
        package let timeout: Double
        /// O ack chegou depois do RTO: o segmento foi retransmitido à toa.
        package var spurious: Bool { sample > before }
        /// Karn: a amostra de um segmento retransmitido ficou fora da conta, e o RTO dobrou.
        package let discarded: Bool
    }

    package let steps: [Step]

    /// - floor: o menor RTO; - karn: descarta a amostra do que foi retransmitido.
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
}
