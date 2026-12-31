import LearnCore

/// The send ring of the chapter, one move at a time.
package struct RingModel: Hashable, Sendable {
    package enum Move: CaseIterable, Sendable { case post, transmit, reclaim }
    package enum Slot: Hashable, Sendable { case empty, card(Int), done(Int) }
    /// What a move did, or why it could not be made.
    package enum Outcome: Hashable, Sendable {
        case start, posted(frame: Int, slot: Int), full, sent(frame: Int, slot: Int), idle, reclaimed(frame: Int, slot: Int), stillWithCard, nothingPosted
    }

    package private(set) var slots = [Slot](repeating: .empty, count: 4)
    /// Where the driver posts next, where the card reads next and which slot the driver looks at to take back.
    package private(set) var next = 0
    package private(set) var reading = 0
    package private(set) var oldest = 0
    package private(set) var outcome = Outcome.start
    private var frames = 0

    package init() {}

    package mutating func make(_ move: Move) {
        outcome = switch move {
        case .post: post()
        case .transmit: transmit()
        case .reclaim: reclaim()
        }
    }

    private mutating func post() -> Outcome {
        guard slots[next] == .empty else { return .full }
        frames += 1
        slots[next] = .card(frames)
        defer { next = (next + 1) % slots.count }
        return .posted(frame: frames, slot: next)
    }

    private mutating func transmit() -> Outcome {
        guard case .card(let frame) = slots[reading] else { return .idle }
        slots[reading] = .done(frame)
        defer { reading = (reading + 1) % slots.count }
        return .sent(frame: frame, slot: reading)
    }

    private mutating func reclaim() -> Outcome {
        switch slots[oldest] {
        case .empty: return .nothingPosted
        case .card: return .stillWithCard
        case .done(let frame):
            slots[oldest] = .empty
            defer { oldest = (oldest + 1) % slots.count }
            return .reclaimed(frame: frame, slot: oldest)
        }
    }
}

/// The end of a polling turn: the driver looks at the ring and turns the interrupt on, in one order or the
/// other, and a frame arrives at some point.
package struct InterruptRace: Hashable, Sendable {
    package enum Order: CaseIterable, Sendable { case lookFirst, enableFirst }
    package enum Arrival: Int, CaseIterable, Sendable { case before, between, after }
    package enum Act: Hashable, Sendable { case look(found: Bool), enable, arrive(rings: Bool) }

    package let acts: [Act]
    /// Whether anyone learns of the frame.
    package let noticed: Bool

    package init(_ order: Order, _ arrival: Arrival) {
        var acts: [Act] = [], enabled = false, waiting = false, noticed = false
        for moment in 0...2 {
            if moment == arrival.rawValue {
                waiting = true
                acts.append(.arrive(rings: enabled))
                noticed = noticed || enabled
            }
            guard moment < 2 else { break }
            if (moment == 0) == (order == .lookFirst) {
                acts.append(.look(found: waiting))
                noticed = noticed || waiting
                // It found work: the turn goes on, and the interrupt stays as it is.
                if waiting { break }
            } else {
                enabled = true
                acts.append(.enable)
            }
        }
        self.acts = acts
        self.noticed = noticed
    }
}
