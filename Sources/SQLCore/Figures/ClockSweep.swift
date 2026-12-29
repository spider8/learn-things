/// O buffer pool reduzido a seis vagas, com o ponteiro que procura quem sai.
public struct ClockSweep: Sendable, Equatable {
    public struct Buffer: Sendable, Equatable {
        public var page: String
        public var usage: Int
        public var dirty = false
        /// Página da varredura grande.
        public var scanned = false
    }

    public enum Event: Sendable, Equatable {
        case hit(Int)
        /// - passed: as vagas que perderam um ponto, na ordem. - wrote: a página estava suja e foi gravada antes de sair.
        case replaced(slot: Int, page: String, passed: [Int], wrote: Bool)
        /// A varredura trocou uma página do próprio anel.
        case recycled(slot: Int, page: String)
    }

    public static let most = 5
    /// O anel de verdade tem 32 páginas (256 kB); aqui, duas.
    public static let ringSize = 2
    public static let opening = [
        Buffer(page: "pg_class 0", usage: 5), Buffer(page: "contas_pkey 3", usage: 4), Buffer(page: "contas 0", usage: 1),
        Buffer(page: "pedidos 3", usage: 1, dirty: true), Buffer(page: "contas 1", usage: 2), Buffer(page: "itens 7", usage: 0),
    ]

    public private(set) var buffers = Self.opening
    public private(set) var hand = 0
    /// Quantas páginas da tabela grande já foram lidas.
    public private(set) var scanned = 0
    public private(set) var last: Event?
    private var ring: [Int] = []

    public init() {}

    /// Alguém pede uma página que já está no pool.
    public mutating func touch(_ slot: Int) {
        buffers[slot].usage = min(buffers[slot].usage + 1, Self.most)
        last = .hit(slot)
    }

    /// A varredura pede a próxima página de `grande`.
    public mutating func scan(ring usesRing: Bool) {
        let next = Buffer(page: "grande \(scanned)", usage: 1, scanned: true)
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

    /// Quantas das seis páginas do começo ainda estão no pool.
    public var survivors: Int { buffers.count { !$0.scanned } }
}
