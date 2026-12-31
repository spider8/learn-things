import LearnCore

/// A slice of `int` that grows one by one, as in Go 1.27: what `append` asks the runtime for
/// (`nextslicecap`) and the block size the allocator hands out.
package struct GrowingSlice: Equatable, Sendable {
    package private(set) var count = 0
    package private(set) var capacity: Int
    /// How many times the array was swapped for a larger one, not counting the first.
    package private(set) var moves = 0
    package private(set) var copied = 0

    package init(capacity: Int = 0) { self.capacity = capacity }

    /// Adds one more at the end. True when it didn't fit, and the array is another one.
    @discardableResult package mutating func append() -> Bool {
        defer { count += 1 }
        guard count == capacity else { return false }
        if capacity > 0 {
            moves += 1
            copied += count
        }
        capacity = Self.capacity(after: capacity)
        return true
    }

    /// The capacity of the array that replaces a full one. The very first one, in a slice of `int`
    /// that doesn't leave the function, has four places.
    package static func capacity(after old: Int, elementSize: Int = 8) -> Int {
        guard old > 0 else { return 4 }
        var wanted = old * 2
        if old >= 256 {
            wanted = old
            while wanted < old + 1 { wanted += (wanted + 768) / 4 }
        }
        return blockSize(for: wanted * elementSize) / elementSize
    }

    /// The block the allocator hands out for this many bytes (`runtime/sizeclasses.go`).
    static func blockSize(for bytes: Int) -> Int {
        blocks.first { $0 >= bytes } ?? (bytes + 8191) / 8192 * 8192
    }

    private static let blocks = [
        8, 16, 24, 32, 48, 64, 80, 96, 112, 128, 144, 160, 176, 192, 208, 224, 240, 256, 288, 320, 352, 384, 416, 448, 480, 512,
        576, 640, 704, 768, 896, 1024, 1152, 1280, 1408, 1536, 1792, 2048, 2304, 2688, 3072, 3200, 3456, 4096, 4864, 5120, 5376,
        6144, 6528, 6784, 6912, 8192, 9472, 9728, 10240, 10880, 12288, 13568, 14336, 16384, 18432, 19072, 20480, 21760, 24576,
        27264, 28672, 32768,
    ]
}

/// Two `append`s on the same base, with and without spare room.
package enum SharedAppend: CaseIterable, Sendable {
    case room, full, capped

    package var program: CheckedProgram {
        switch self {
        case .room: CheckedProgram("""
            base := make([]int, 3, 5)
            a := append(base, 4)
            b := append(base, 9)
            fmt.Println(a[3], b[3])
            """, output: "9 9")
        case .full: CheckedProgram("""
            base := []int{1, 2, 3}
            a := append(base, 4)
            b := append(base, 9)
            fmt.Println(a[3], b[3])
            """, output: "4 9")
        case .capped: CheckedProgram("""
            base := make([]int, 3, 5)
            a := append(base[:3:3], 4)
            b := append(base[:3:3], 9)
            fmt.Println(a[3], b[3])
            """, output: "4 9")
        }
    }

    package var base: [Int] { self == .full ? [1, 2, 3] : [0, 0, 0] }
    package var baseCapacity: Int { self == .full ? 3 : 5 }
    /// The two `append`s write into the base's array.
    package var shares: Bool { self == .room }
}

/// `letters[i:j]` or `letters[i:j:k]` over an array of eight letters, and the slice `s[:n]` taken from it.
package struct SliceWindow: Equatable, Sendable {
    package static let letters = Array("abcdefgh")

    package var start: Int
    package var end: Int
    /// The third number; without it, the capacity goes to the end of the array.
    package var limit: Int?
    package var again: Int

    package init(start: Int, end: Int, limit: Int? = nil, again: Int) {
        self.start = start
        self.end = end
        self.limit = limit
        self.again = again
    }

    package var length: Int { end - start }
    package var capacity: Int { (limit ?? Self.letters.count) - start }
    package var text: String { String(Self.letters[start..<end]) }

    /// What `s[:n]` shows, or the panic it causes.
    package var reslice: Result<String, Panic> {
        again <= capacity
            ? .success(String(Self.letters[start..<start + again]))
            : .failure(Panic(message: "slice bounds out of range [:\(again)] with capacity \(capacity)"))
    }

    package struct Panic: Error, Equatable { package let message: String }
}
