/// The limits of a heap page: where the pointers end, where the tuples start, and what is left in
/// the middle. The measurements are those of the `accounts` table, where each tuple takes 48 bytes.
public struct PageHeader: Sendable, Equatable {
    public static let size = 8_192
    public static let bytes = 24
    public static let pointer = 4
    public static let tuple = 48

    public private(set) var pointers: Int

    public init(pointers: Int) { self.pointers = pointers }

    public static let full = PageHeader(pointers: 157)
    public static let last = PageHeader(pointers: 116)

    public var lower: Int { Self.bytes + pointers * Self.pointer }
    public var upper: Int { Self.size - pointers * Self.tuple }
    public var free: Int { upper - lower }
    public var fits: Bool { free >= Self.pointer + Self.tuple }

    /// The first tuple sits at the end of the page; the others, right before it.
    public func offset(ofTuple number: Int) -> Int { Self.size - number * Self.tuple }

    public mutating func insert() { if fits { pointers += 1 } }
}
