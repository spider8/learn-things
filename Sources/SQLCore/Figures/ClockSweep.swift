/// The buffer pool shrunk to six slots, with the hand that looks for what to evict.
public struct ClockSweep: Sendable, Equatable {
    public struct Buffer: Sendable, Equatable {
        public var page: String
        public var usage: Int
        public var dirty = false
        /// A page from the large scan.
        public var scanned = false
    }

    public enum Event: Sendable, Equatable {
        case hit(Int)
        /// - passed: the slots that lost a point, in order. - wrote: the page was dirty and was
        ///   written out before leaving.
        case replaced(slot: Int, page: String, passed: [Int], wrote: Bool)
        /// The scan replaced a page of its own ring.
        case recycled(slot: Int, page: String)
    }

    public static let most = 5
    /// The real ring has 32 pages (256 kB); here, two.
    public static let ringSize = 2
    public static let opening = [
        Buffer(page: "pg_class 0", usage: 5), Buffer(page: "accounts_pkey 3", usage: 4), Buffer(page: "accounts 0", usage: 1),
        Buffer(page: "orders 3", usage: 1, dirty: true), Buffer(page: "accounts 1", usage: 2), Buffer(page: "items 7", usage: 0),
    ]

    public private(set) var buffers = Self.opening
    public private(set) var hand = 0
    /// How many pages of the large table have been read.
    public private(set) var scanned = 0
    public private(set) var last: Event?
    private var ring: [Int] = []

    public init() {}

    /// Someone asks for a page that is already in the pool.
    public mutating func touch(_ slot: Int) {
        buffers[slot].usage = min(buffers[slot].usage + 1, Self.most)
        last = .hit(slot)
    }

    /// The scan asks for the next page of `big`.
    public mutating func scan(ring usesRing: Bool) {
        let next = Buffer(page: "big \(scanned)", usage: 1, scanned: true)
        defer { scanned += 1 }
        if usesRing {
            ring.removeAll { !buffers[$0].scanned || buffers[$0].usage > 1 }
            if ring.count == Self.ringSize {
                let slot = ring.removeFirst()
                last = .recycled(slot: slot, page: buffers[slot].page)
                buffers[slot] = next
                ring.append(slot)
                return
            }
        }
        var passed: [Int] = []
        while buffers[hand].usage > 0 {
            buffers[hand].usage -= 1
            passed.append(hand)
            hand = (hand + 1) % buffers.count
        }
        let slot = hand
        last = .replaced(slot: slot, page: buffers[slot].page, passed: passed, wrote: buffers[slot].dirty)
        buffers[slot] = next
        hand = (hand + 1) % buffers.count
        if usesRing { ring.append(slot) } else { ring = [] }
    }

    /// How many of the six initial pages are still in the pool.
    public var survivors: Int { buffers.count { !$0.scanned } }
}
