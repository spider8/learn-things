import Foundation

/// O sorteio de `TABLESAMPLE` sobre `access_log` (capítulo 13), com as contas do próprio PostgreSQL: o número da página
/// (ou da linha) e a semente entram numa função de hash, e passa quem fica abaixo do corte.
public struct TableSample: Sendable {
    public enum Method: String, CaseIterable, Sendable { case system = "SYSTEM", bernoulli = "BERNOULLI" }

    public static let pages = 1154, rows = 120_000
    /// Uma rajada de erros imaginada em páginas vizinhas.
    public static let burst = 540..<564

    /// Quantas linhas saíram de cada página.
    public let taken: [Int]

    public init(_ method: Method, percent: Double, seed: Int) {
        let cutoff = (4_294_967_296 * Double(Float(percent)) / 100).rounded(.toNearestOrEven), seed = Self.seedHash(Double(seed))
        taken = (0..<Self.pages).map { page in
            let rows = Self.rows(in: page)
            return switch method {
            case .system: Double(Self.hash([UInt32(page), seed])) < cutoff ? rows : 0
            case .bernoulli: (1...rows).count { Double(Self.hash([UInt32(page), UInt32($0), seed])) < cutoff }
            }
        }
    }

    public var rows: Int { taken.reduce(0, +) }
    public var pagesWithRows: Int { taken.count { $0 > 0 } }
    /// A porcentagem de linhas da rajada, na amostra e na tabela.
    public var estimate: Double? { rows == 0 ? nil : 100 * Double(taken[Self.burst].reduce(0, +)) / Double(rows) }
    public static let truth = 100 * Double(burst.map(rows(in:)).reduce(0, +)) / Double(rows)

    /// Uma linha a mais ou duas onde os caminhos são mais curtos; a última página ficou pela metade.
    static func rows(in page: Int) -> Int { page == pages - 1 ? 43 : wide.contains(page) ? 106 : slightlyWide.contains(page) ? 105 : 104 }
    private static let wide: Set = [0, 48, 96, 144, 192, 769, 817, 865, 913, 961, 1009, 1057]
    private static let slightlyWide: Set = [240, 288, 289, 336, 337, 384, 385, 432, 433, 480, 481, 528, 529, 576, 577, 624, 625, 673, 721, 1105, 1106]

    private static func seedHash(_ seed: Double) -> UInt32 {
        seed == 0 ? 0 : hash([UInt32(truncatingIfNeeded: seed.bitPattern), UInt32(truncatingIfNeeded: seed.bitPattern >> 32)])
    }

    /// `hash_bytes`, de Bob Jenkins, para duas ou três palavras.
    private static func hash(_ words: [UInt32]) -> UInt32 {
        func turn(_ x: UInt32, _ k: UInt32) -> UInt32 { x << k | x >> (32 - k) }
        var a = 0x9e37_79b9 &+ UInt32(words.count * 4) &+ 3_923_095, b = a, c = a
        a &+= words[0]
        b &+= words[1]
        if words.count == 3 {
            c &+= words[2]
            a &-= c; a ^= turn(c, 4); c &+= b
            b &-= a; b ^= turn(a, 6); a &+= c
            c &-= b; c ^= turn(b, 8); b &+= a
            a &-= c; a ^= turn(c, 16); c &+= b
            b &-= a; b ^= turn(a, 19); a &+= c
            c &-= b; c ^= turn(b, 4); b &+= a
        }
        c ^= b; c &-= turn(b, 14)
        a ^= c; a &-= turn(c, 11)
        b ^= a; b &-= turn(a, 25)
        c ^= b; c &-= turn(b, 16)
        a ^= c; a &-= turn(c, 4)
        b ^= a; b &-= turn(a, 14)
        c ^= b; c &-= turn(b, 24)
        return c
    }
}
