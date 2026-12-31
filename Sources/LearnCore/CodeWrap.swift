import Foundation

/// Where a line of code that doesn't fit the width breaks, and where its continuation starts.
public enum CodeWrap {
    /// The continuation's indent, on top of the line's own.
    public static let hanging = 2

    /// The column where the continuation starts. With the full indent, deeply indented code in a
    /// narrow column ended up with one letter per line: it never goes past a third of the width.
    public static func continuation(indent: Int, width: Int) -> Int { min(indent + hanging, max(width / 3, hanging)) }

    /// How much of the indent shows, so the deepest one doesn't go past just under half the width.
    /// They all shrink together, in whole columns per level: that way each line stays to the right
    /// of the one containing it, and the continuation, to its right.
    public static func indentScale(deepest: Int, level: Int, width: Int) -> Double {
        let room = Double(width) * 0.45
        guard level > 0, Double(deepest) > room else { return 1 }
        return max((Double(level) * room / Double(deepest)).rounded(.down), 1) / Double(level)
    }

    /// The letter before which to break a screen line that starts at `start`, when the letter
    /// `overflow` no longer fits: at the last space, or at the last symbol, and only with neither
    /// one in the middle of the word.
    public static func breakPoint(in text: NSString, from start: Int, overflow: Int) -> Int {
        var ink = start
        while ink < overflow, isBlank(text.character(at: ink)) { ink += 1 }
        var symbol: Int?
        for index in stride(from: overflow, to: ink, by: -1) {
            if isBlank(text.character(at: index - 1)) { return index }
            if symbol == nil, index < text.length, splits(text, at: index) { symbol = index }
        }
        return symbol ?? overflow
    }

    public static func rows(of line: Substring, width: Int) -> Int {
        guard width > 0, line.utf16.count > width else { return 1 }
        let text = String(line) as NSString
        let continuation = continuation(indent: line.prefix { $0 == " " }.count, width: width)
        var rows = 1, start = 0, room = width
        while start + room < text.length {
            var overflow = start + room
            // Spaces at the end of a screen line take no room.
            while overflow < text.length, isBlank(text.character(at: overflow)) { overflow += 1 }
            if overflow == text.length { break }
            start = max(breakPoint(in: text, from: start, overflow: overflow), start + 1)
            room = max(width - continuation, 1)
            rows += 1
        }
        return rows
    }

    private static func isBlank(_ unit: unichar) -> Bool { unit == 0x20 || unit == 0x09 }

    private static let after = Set(",;({=|&/+".utf16), before = Set(".$".utf16), digits = Set("0123456789".utf16)
    private static let dollar = "$".utf16.first!, dot = ".".utf16.first!

    /// A symbol separates here. The ones that go together (`&&`, `=>`, `()`, `${`, `..`) and a
    /// number's point don't split.
    private static func splits(_ text: NSString, at index: Int) -> Bool {
        let left = text.character(at: index - 1), right = text.character(at: index)
        if before.contains(right) { return left != right && !(right == dot && digits.contains(left)) && !"({".utf16.contains(left) }
        guard after.contains(left), left != right, !"=>)}".utf16.contains(right) else { return false }
        return !("({".utf16.contains(left) && index > 1 && text.character(at: index - 2) == dollar)
    }
}
