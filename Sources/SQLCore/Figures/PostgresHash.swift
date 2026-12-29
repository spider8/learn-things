/// As funções de hash do PostgreSQL (`hash_bytes`, de Bob Jenkins) que as figuras repetem.
public enum PostgresHash {
    private static func rotate(_ x: UInt32, _ k: UInt32) -> UInt32 { x << k | x >> (32 - k) }

    private static func finish(_ a: inout UInt32, _ b: inout UInt32, _ c: inout UInt32) {
        c ^= b; c &-= rotate(b, 14)
        a ^= c; a &-= rotate(c, 11)
        b ^= a; b &-= rotate(a, 25)
        c ^= b; c &-= rotate(b, 16)
        a ^= c; a &-= rotate(c, 4)
        b ^= a; b &-= rotate(a, 14)
        c ^= b; c &-= rotate(b, 24)
    }

    private static func mix(_ a: inout UInt32, _ b: inout UInt32, _ c: inout UInt32) {
        a &-= c; a ^= rotate(c, 4); c &+= b
        b &-= a; b ^= rotate(a, 6); a &+= c
        c &-= b; c ^= rotate(b, 8); b &+= a
        a &-= c; a ^= rotate(c, 16); c &+= b
        b &-= a; b ^= rotate(a, 19); a &+= c
        c &-= b; c ^= rotate(b, 4); b &+= a
    }

    /// `hashtext`, numa collation em que a comparação é por bytes.
    public static func text(_ text: String) -> Int32 {
        var bytes = Array(text.utf8)[...]
        var a = 0x9e37_79b9 &+ UInt32(bytes.count) &+ 3_923_095, b = a, c = a
        func word(_ bytes: ArraySlice<UInt8>, _ at: Int) -> UInt32 {
            (0..<4).reduce(0) { $0 | (at + $1 < bytes.count ? UInt32(bytes[bytes.startIndex + at + $1]) << UInt32(8 * $1) : 0) }
        }
        while bytes.count >= 12 {
            a &+= word(bytes, 0); b &+= word(bytes, 4); c &+= word(bytes, 8)
            mix(&a, &b, &c)
            bytes = bytes.dropFirst(12)
        }
        a &+= word(bytes, 0)
        b &+= word(bytes, 4)
        // O byte mais baixo de `c` é do comprimento.
        c &+= word(bytes, 8) << 8
        finish(&a, &b, &c)
        return Int32(bitPattern: c)
    }

    /// `hashint4`.
    public static func int4(_ value: Int) -> Int32 {
        var a = 0x9e37_79b9 &+ UInt32(4) &+ 3_923_095, b = a, c = a
        a &+= UInt32(bitPattern: Int32(truncatingIfNeeded: value))
        finish(&a, &b, &c)
        return Int32(bitPattern: c)
    }

    /// `(hashint4(k)::bigint & 2147483647) % n`.
    public static func shard(_ key: Int, of count: Int) -> Int { (Int(int4(key)) & 2_147_483_647) % count }
}
