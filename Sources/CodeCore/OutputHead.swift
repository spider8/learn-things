import LearnCore

/// The start of an output (and, in an interrupted one, also the end), at a size the screen draws
/// without freezing, and how much was left out. The `ProcessRunner` cap protects memory, but 64 KB
/// of `oi` is still over 20 thousand lines, and SwiftUI takes seconds to measure that many.
public struct OutputHead: Sendable, Hashable {
    public enum Size: Sendable {
        /// A whole output, in a single text.
        case full
        /// A comparison, which draws each line separately.
        case compared
        /// A stage of a pipeline.
        case stage
        /// An output interrupted for being too large: the start and the last lines that came.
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

    private static let tailLines = 5

    /// What shows, without the trailing line break.
    public let text: String
    /// All the lines of the output, the ones left out too.
    public let lineCount: Int
    /// The last lines of an `.endless` output, when there are lines left after the start.
    public let tail: String?
    /// The lines that don't show even in part.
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
            // A line that doesn't fit shows only its start, without splitting a character in half.
            end = line.index(line.startIndex, offsetBy: room, limitedBy: line.endIndex) ?? line.endIndex
            while end > line.startIndex, end < line.endIndex, line[end] & 0xC0 == 0x80 { end = line.index(before: end) }
            room -= line.count + 1
        }
        text = String(output[all.startIndex..<end])
        lineCount = lines.count
        let last = size == .endless ? lines.dropFirst(shown).suffix(Self.tailLines) : []
        if let first = last.first {
            // A huge line at the end goes in with only its tail, without splitting a character in half.
            var start = output.utf8.index(all.endIndex, offsetBy: -limits.bytes, limitedBy: first.startIndex) ?? first.startIndex
            while start < all.endIndex, output.utf8[start] & 0xC0 == 0x80 { start = output.utf8.index(after: start) }
            tail = String(output[start..<all.endIndex])
        } else {
            tail = nil
        }
        hiddenLines = lines.count - shown - last.count
        clipped = end < all.endIndex
    }
}
