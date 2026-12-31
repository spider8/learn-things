/// The path of a `COMMIT` with a synchronous replica, and the point at which each value of
/// `synchronous_commit` answers the client.
public struct CommitStory: Sendable {
    /// From the one that waits the least to the one that waits the most.
    public enum Setting: String, CaseIterable, Sendable {
        case off, local, remoteWrite = "remote_write", on, remoteApply = "remote_apply"

        /// The event the client waits for.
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

    /// Whether the client has already heard "ok" at the step.
    public func answered(at step: Int) -> Bool { happened(.answered, by: step) }

    /// The server crashes right after the step and comes back: what counts is what its disk has.
    public func afterRestart(at step: Int) -> Fate { happened(.synced, by: step) ? .kept : .lost }

    /// The server doesn't come back and the replica takes over: what counts is what it received.
    public func afterFailover(at step: Int) -> Fate { happened(.replicaWrote, by: step) ? .kept : .lost }
}
