/// Os limites de uma página de heap: onde acabam os ponteiros, onde começam as tuplas e o que sobra no meio.
/// As medidas são as da tabela `accounts`, em que cada tupla ocupa 48 bytes.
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

    /// A primeira tupla fica no fim da página; as outras, logo antes dela.
    public func offset(ofTuple number: Int) -> Int { Self.size - number * Self.tuple }

    public mutating func insert() { if fits { pointers += 1 } }
}
