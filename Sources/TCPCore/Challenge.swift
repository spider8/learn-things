import Foundation
import LearnCore

/// A challenge: a tougher scenario than the Pocket Network lessons, which the stack must complete
/// within a virtual-clock deadline.
public struct Challenge: Hashable, Sendable, Identifiable, Decodable {
    /// Scenario ID in the JS engine.
    public let id: String
    public let title: String
    public let summary: String
    /// What this challenge stresses most.
    public let stresses: String
    /// Deadline in virtual-clock ms. The reference stack finishes with room to spare.
    public let deadline: Int

    /// Reads `<lang>/challenges.json`, in screen order.
    public static func loadAll(from resources: URL, language: AppLanguage) throws -> [Challenge] {
        try decodeContent([Challenge].self, "challenges.json", from: resources, language: language)
    }

    public struct Verdict: Hashable, Sendable {
        public let passed: Bool
        /// When the run stopped, in ms.
        public let endedAt: Int
        public let delivered: Int
        public let total: Int
        public let retransmissions: Int
        /// One-sentence explanation of the result.
        public let reason: String
    }

    public func verdict(_ simulation: Simulation, language: AppLanguage = .en) -> Verdict {
        let delivered = simulation.flows.reduce(0) { $0 + $1.delivered }
        let total = simulation.flows.reduce(0) { $0 + $1.bytes }
        let retransmissions = simulation.frames.filter { $0.tcp?.retransmit == true }.count
        let passed: Bool
        let reason: String
        if let crash = simulation.crash {
            passed = false
            let place = crash.at.map { language.t("\($0.file).ts, line \($0.line)", "\($0.file).ts, linha \($0.line)") } ?? crash.piece
            reason = language.t("A piece crashed", "Uma peça quebrou") + (place.map { " (\($0))" } ?? "") + ": " + crash.message
        } else if simulation.status != .ok {
            passed = false
            if simulation.flows.contains(where: \.aborted) {
                reason = language.t(
                    "A connection gave up after too many retransmissions.",
                    "Uma conexão desistiu depois de retransmissões demais."
                )
            } else {
                let d = Self.bytes(delivered, language: language)
                let tot = Self.bytes(total, language: language)
                let end = Self.seconds(simulation.endedAt, language: language)
                reason = language.t(
                    "Only \(d) of \(tot) arrived intact before \(end).",
                    "Só \(d) de \(tot) chegaram íntegros antes de \(end)."
                )
            }
        } else if simulation.endedAt > deadline {
            passed = false
            let end = Self.seconds(simulation.endedAt, language: language)
            let dl = Self.seconds(deadline, language: language)
            reason = language.t(
                "Everything arrived, but in \(end), past the \(dl) deadline.",
                "Tudo chegou, mas em \(end), depois do prazo de \(dl)."
            )
        } else {
            passed = true
            let end = Self.seconds(simulation.endedAt, language: language)
            let dl = Self.seconds(deadline, language: language)
            reason = language.t(
                "Everything arrived intact in \(end), within the \(dl) deadline.",
                "Tudo chegou íntegro em \(end), dentro do prazo de \(dl)."
            )
        }
        return Verdict(passed: passed, endedAt: simulation.endedAt, delivered: delivered, total: total,
                       retransmissions: retransmissions, reason: reason)
    }

    public static func seconds(_ ms: Int, language: AppLanguage = .en) -> String {
        let s = Double(ms) / 1000
        return s.formatted(.number.precision(.fractionLength(s < 10 ? 1 : 0)).locale(language.locale)) + " s"
    }

    static func bytes(_ n: Int, language: AppLanguage = .en) -> String {
        n.formatted(.number.locale(language.locale)) + " B"
    }
}
