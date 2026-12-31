import LearnCore

/// Uma slice de `int` que cresce de um em um, como no Go 1.27: o que o `append` pede ao runtime
/// (`nextslicecap`) e o tamanho de bloco que o alocador entrega.
package struct GrowingSlice: Equatable, Sendable {
    package private(set) var count = 0
    package private(set) var capacity: Int
    /// Quantas vezes o array foi trocado por outro maior, sem contar o primeiro.
    package private(set) var moves = 0
    package private(set) var copied = 0

    package init(capacity: Int = 0) { self.capacity = capacity }

    /// Põe mais um no fim. Verdadeiro quando não cabia, e o array é outro.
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

    /// A capacidade do array que substitui um cheio. O primeiro de todos, numa slice de `int` que não sai da
    /// função, tem quatro lugares.
    package static func capacity(after old: Int, elementSize: Int = 8) -> Int {
        guard old > 0 else { return 4 }
        var wanted = old * 2
        if old >= 256 {
            wanted = old
            while wanted < old + 1 { wanted += (wanted + 768) / 4 }
        }
        return blockSize(for: wanted * elementSize) / elementSize
    }

    /// O bloco que o alocador entrega para este tanto de bytes (`runtime/sizeclasses.go`).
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

/// Dois `append` na mesma base, com e sem lugar sobrando.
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
    /// Os dois `append` escrevem no array da base.
    package var shares: Bool { self == .room }
}

/// `letters[i:j]` ou `letters[i:j:k]` sobre um array de oito letras, e a fatia `s[:n]` tirada dela.
package struct SliceWindow: Equatable, Sendable {
    package static let letters = Array("abcdefgh")

    package var start: Int
    package var end: Int
    /// O terceiro número; sem ele, a capacidade vai até o fim do array.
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

    /// O que `s[:n]` mostra, ou o pânico que ela causa.
    package var reslice: Result<String, Panic> {
        again <= capacity
            ? .success(String(Self.letters[start..<start + again]))
            : .failure(Panic(message: "slice bounds out of range [:\(again)] with capacity \(capacity)"))
    }

    package struct Panic: Error, Equatable { package let message: String }
}
