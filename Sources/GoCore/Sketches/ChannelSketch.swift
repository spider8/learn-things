import Foundation

// The models behind the figures of the concurrency chapters. Each one follows a Go rule, and
// `SketchTests` checks the rule by running a program with `go`.

/// A channel of numbers, with the sender on one side and the receiver on the other. The numbers
/// sent are 1, 2, 3…, and each buffer slot stays put: what moves are the indices, as in Go's
/// circular queue.
package struct ChannelSketch: Equatable, Sendable {
    package enum Event: Equatable, Sendable {
        case idle
        /// The value went to a buffer slot.
        case stored(Int)
        /// The value passed from one goroutine to the other, without a slot.
        case handed(Int)
        /// The sender stopped with the value in hand.
        case senderParked(Int)
        case receiverParked
        case received(Int)
        /// The value left the buffer, and the slot went to the send that was waiting.
        case receivedAndRefilled(Int, stored: Int)
        case closed
        /// Closing woke up whoever was waiting for a value.
        case closedWakingReceiver
        /// Zero and `false`: the channel is closed and empty.
        case drained
        case panicSendOnClosed
        /// Closing with someone stopped on the send: it is that goroutine that panics.
        case panicInWaitingSend
        case panicCloseOfClosed
    }

    package let capacity: Int
    package private(set) var slots: [Int?]
    package private(set) var sendIndex = 0
    package private(set) var receiveIndex = 0
    /// The value in the hand of whoever stopped on the send.
    package private(set) var waitingSend: Int?
    package private(set) var receiverWaits = false
    package private(set) var received: [Int] = []
    package private(set) var nextValue = 1
    package private(set) var isClosed = false
    package private(set) var last = Event.idle

    package init(capacity: Int, filled: Int = 0) {
        self.capacity = capacity
        slots = Array(repeating: nil, count: capacity)
        for _ in 0..<min(filled, capacity) { send() }
        last = .idle
    }

    package var count: Int { slots.compactMap { $0 }.count }

    /// The sender has only one goroutine: stopped, it doesn't reach the next send.
    package var canSend: Bool { waitingSend == nil }
    package var canReceive: Bool { !receiverWaits }

    package mutating func send() {
        guard canSend else { return }
        guard !isClosed else { last = .panicSendOnClosed; return }
        let value = nextValue
        nextValue += 1
        if receiverWaits {
            receiverWaits = false
            received.append(value)
            last = .handed(value)
        } else if count < capacity {
            store(value)
            last = .stored(value)
        } else {
            waitingSend = value
            last = .senderParked(value)
        }
    }

    package mutating func receive() {
        guard canReceive else { return }
        if count > 0, let value = slots[receiveIndex] {
            slots[receiveIndex] = nil
            receiveIndex = (receiveIndex + 1) % capacity
            received.append(value)
            last = .received(value)
            if let waiting = waitingSend {
                waitingSend = nil
                store(waiting)
                last = .receivedAndRefilled(value, stored: waiting)
            }
        } else if let value = waitingSend {
            waitingSend = nil
            received.append(value)
            last = .handed(value)
        } else if isClosed {
            last = .drained
        } else {
            receiverWaits = true
            last = .receiverParked
        }
    }

    package mutating func close() {
        guard !isClosed else { last = .panicCloseOfClosed; return }
        guard waitingSend == nil else { last = .panicInWaitingSend; return }
        isClosed = true
        last = receiverWaits ? .closedWakingReceiver : .closed
        receiverWaits = false
    }

    private mutating func store(_ value: Int) {
        slots[sendIndex] = value
        sendIndex = (sendIndex + 1) % capacity
    }
}

/// A `select` with three channels: one of the ready ones wins, picked at random.
package struct SelectSketch: Sendable {
    /// What there is besides the three channels.
    package enum Fallback: CaseIterable, Sendable { case none, `default`, timeout }
    package enum Outcome: Equatable, Sendable { case channel(Int), fallback, parked }

    package static func run(ready: Set<Int>, fallback: Fallback, using random: inout some RandomNumberGenerator) -> Outcome {
        if let winner = ready.sorted().randomElement(using: &random) { return .channel(winner) }
        // The timeout is one more channel, which isn't ready yet: with no other one, you wait for it.
        return fallback == .default ? .fallback : .parked
    }
}
