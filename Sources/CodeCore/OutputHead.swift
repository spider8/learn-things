import LearnCore

/// O começo de uma saída, do tamanho que a tela desenha sem travar, e quanto ficou de fora. O teto
/// do `ProcessRunner` protege a memória, mas 64 KB de `oi` ainda são mais de 20 mil linhas, e o
/// SwiftUI leva segundos para medir tantas.
public struct OutputHead: Sendable, Hashable {
    public enum Size: Sendable {
        /// Uma saída inteira, num texto só.
        case full
        /// Uma comparação, que desenha cada linha à parte.
        case compared
        /// Uma etapa de um pipeline.
        case stage
        /// Uma saída sem fim: basta ver o que se repetia.
        case endless

        var limits: (lines: Int, bytes: Int) {
            switch self {
            case .full: (1_000, 40_000)
            case .compared: (200, 10_000)
            case .stage: (8, 2_000)
            case .endless: (20, 2_000)
            }
        }
    }

    /// O que aparece, sem a quebra de linha do fim.
    public let text: String
    /// Todas as linhas da saída, as de fora também.
    public let lineCount: Int
    /// As linhas que não aparecem nem em parte.
    public let hiddenLines: Int
    public let clipped: Bool

    public init(_ output: String, size: Size) {
        let limits = size.limits
        var all = output.utf8[...]
        if all.last == UInt8(ascii: "\n") { all.removeLast() }
        let lines = output.isEmpty ? [] : all.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)

        var shown = 0
        var room = limits.bytes
        var end = all.startIndex
        for line in lines.prefix(limits.lines) where room > 0 {
            shown += 1
            // Uma linha que não cabe aparece só no começo, sem partir um caractere ao meio.
            end = line.index(line.startIndex, offsetBy: room, limitedBy: line.endIndex) ?? line.endIndex
            while end > line.startIndex, end < line.endIndex, line[end] & 0xC0 == 0x80 { end = line.index(before: end) }
            room -= line.count + 1
        }
        text = String(output[all.startIndex..<end])
        lineCount = lines.count
        hiddenLines = lines.count - shown
        clipped = end < all.endIndex
    }
}
