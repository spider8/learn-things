/// O caminho de um `COMMIT` com uma réplica síncrona, e o ponto em que cada valor de `synchronous_commit`
/// responde ao cliente.
public struct CommitStory: Sendable {
    /// Do que espera menos ao que espera mais.
    public enum Setting: String, CaseIterable, Sendable {
        case off, local, remoteWrite = "remote_write", on, remoteApply = "remote_apply"

        /// O acontecimento que o cliente espera.
        public var awaited: Event {
            switch self {
            case .off: .logged
            case .local: .synced
            case .remoteWrite: .replicaWrote
            case .on: .replicaSynced
            case .remoteApply: .replicaApplied
            }
        }
    }

    public enum Event: Int, CaseIterable, Sendable, Comparable {
        case asked, logged, synced, replicaWrote, replicaSynced, replicaApplied, answered

        public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    }

    public enum Fate: Sendable { case kept, lost }

    public let setting: Setting
    public let events: [Event]

    public init(_ setting: Setting) {
        self.setting = setting
        var events = Event.allCases.dropLast().map { $0 }
        events.insert(.answered, at: events.firstIndex(of: setting.awaited)! + 1)
        self.events = events
    }

    private func happened(_ event: Event, by step: Int) -> Bool { events.firstIndex(of: event)! <= step }

    /// Se o cliente já ouviu "ok" no passo.
    public func answered(at step: Int) -> Bool { happened(.answered, by: step) }

    /// O servidor cai logo depois do passo e volta: vale o que o disco dele tem.
    public func afterRestart(at step: Int) -> Fate { happened(.synced, by: step) ? .kept : .lost }

    /// O servidor não volta e a réplica assume: vale o que ela recebeu.
    public func afterFailover(at step: Int) -> Fate { happened(.replicaWrote, by: step) ? .kept : .lost }
}
