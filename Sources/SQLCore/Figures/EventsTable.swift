/// The `events` table from chapter 14, without the server: which page each row landed on and what
/// it holds. The index figures count pages with it. `IndexFigureTests` checks each row against the
/// server's `ctid`.
public struct EventsTable: Sendable {
    public static let shared = EventsTable()

    public static let rows = 200_000
    public static let users = 20_000
    /// The first row of each page.
    public let firsts: [Int]
    private let pages: [Int32]

    public var pageCount: Int { firsts.count }

    private init() {
        // The space of a page after the header; each row also spends 4 bytes on a pointer.
        let space = 8192 - 24
        var firsts = [1], pages = [Int32](repeating: 0, count: Self.rows + 1), used = 0
        for id in 1...Self.rows {
            let size = Self.size(id) + 4
            if used + size > space {
                firsts.append(id)
                used = 0
            }
            used += size
            pages[id] = Int32(firsts.count - 1)
        }
        self.firsts = firsts
        self.pages = pages
    }

    public func page(_ id: Int) -> Int { Int(pages[id]) }
    /// The position of the row in its page, starting at 1.
    public func position(_ id: Int) -> Int { id - firsts[page(id)] + 1 }
    public func rows(in page: Int) -> ClosedRange<Int> { firsts[page]...(page + 1 < firsts.count ? firsts[page + 1] - 1 : Self.rows) }

    public enum Kind: String, CaseIterable, Sendable { case view, click, compra, erro }

    public static func kind(_ id: Int) -> Kind {
        switch id % 1000 {
        case ..<700: .view
        case ..<950: .click
        case ..<995: .compra
        default: .erro
        }
    }

    public static func user(_ id: Int) -> Int { id * 7919 % users + 1 }

    /// The minutes since January 1, 2025: one event every two.
    public static func minutes(_ id: Int) -> Int { id * 2 }

    /// The bytes of the row in the file: header and two `int`, the texts, the date aligned to 8,
    /// the purchase value, and the boolean.
    private static func size(_ id: Int) -> Int {
        func aligned(_ n: Int) -> Int { (n + 7) / 8 * 8 }
        let text = 32 + 1 + kind(id).rawValue.count + (id % 10 == 0 ? 0 : 3)
        return aligned(aligned(text) + 8 + (kind(id) == .compra ? 7 : 0) + 1)
    }
}
