import Foundation
import LearnCore

/// A rune, its bytes and the role of each bit.
package struct RuneSketch: Sendable, Equatable, Identifiable {
    package struct Byte: Sendable, Equatable {
        package let value: UInt8
        /// The start of the byte, which says how many bytes the rune has or that it is a continuation.
        package let prefix: String
        /// The remaining bits, pieces of the rune's number.
        package let payload: String
    }

    /// At which byte of the text it starts.
    package let offset: Int
    package let text: String
    package let number: Int
    package let bytes: [Byte]

    package var id: Int { offset }
    package var name: String { String(format: "U+%04X", number) }

    package static func runes(of text: String) -> [RuneSketch] {
        var offset = 0
        return text.unicodeScalars.map { scalar in
            let values = Array(String(scalar).utf8)
            defer { offset += values.count }
            return RuneSketch(offset: offset, text: String(scalar), number: Int(scalar.value), bytes: values.enumerated().map { i, value in
                let bits = String(repeating: "0", count: value.leadingZeroBitCount) + (value == 0 ? "" : String(value, radix: 2))
                let prefix = i > 0 ? 2 : [1, 3, 4, 5][values.count - 1]
                return Byte(value: value, prefix: String(bits.prefix(prefix)), payload: String(bits.dropFirst(prefix)))
            })
        }
    }

    /// The letters on screen, each with its runes.
    package static func letters(of text: String) -> [(text: String, runes: [RuneSketch])] {
        var rest = runes(of: text)[...]
        return text.map { letter in
            let count = letter.unicodeScalars.count
            defer { rest = rest.dropFirst(count) }
            return (String(letter), Array(rest.prefix(count)))
        }
    }
}

/// A typed text, counted whole. The drawing stops at the first letters, and the figure says how
/// many were left out.
package struct TypedText: Sendable, Equatable {
    package static let drawn = 8

    package let text: String
    package init(_ text: String) { self.text = text }

    /// What the reader sees as a letter; Go has no function for that.
    package var letterCount: Int { text.count }
    /// The `utf8.RuneCountInString(s)`.
    package var runeCount: Int { text.unicodeScalars.count }
    /// The `len(s)`.
    package var byteCount: Int { text.utf8.count }

    package var shown: [(text: String, runes: [RuneSketch])] { RuneSketch.letters(of: String(text.prefix(Self.drawn))) }
    package var hidden: Int { max(letterCount - Self.drawn, 0) }
}

/// A `Printf` verb built piece by piece, with what it writes.
package struct VerbSketch: Sendable, Equatable {
    package enum Value: CaseIterable, Sendable {
        case decimal, text, integer

        package var literal: String {
            switch self {
            case .decimal: "4.5"
            case .text: "\"café\""
            case .integer: "12345"
            }
        }

        package var letter: String {
            switch self {
            case .decimal: "f"
            case .text: "s"
            case .integer: "d"
            }
        }
    }

    package var value: Value
    package var left = false
    package var zeros = false
    package var width = 8
    private var places: Int?
    /// An integer has no decimal places: `%08.2d` would be something else, the minimum number of
    /// digits, which also turns off the zeros. The choice is kept for when the value has decimal
    /// places again.
    package var precision: Int? {
        get { value == .integer ? nil : places }
        set { places = newValue }
    }

    package init(value: Value, left: Bool = false, zeros: Bool = false, width: Int = 8, precision: Int? = nil) {
        self.value = value
        self.left = left
        self.zeros = zeros
        self.width = width
        places = precision
    }

    package var parts: [String] {
        ["%", left ? "-" : "", zeros ? "0" : "", width > 0 ? "\(width)" : "", precision.map { ".\($0)" } ?? "", value.letter]
    }

    package var verb: String { parts.joined() }
    package var call: String { "fmt.Printf(\"\(verb)\", \(value.literal))" }

    /// The value as text, before padding to the width.
    package var content: String {
        switch value {
        case .decimal: String(format: "%.\(precision ?? 6)f", 4.5)
        case .text: String("café".prefix(precision ?? 4))
        case .integer: "12345"
        }
    }

    package var missing: Int { max(width - content.count, 0) }

    package var result: String {
        let pad = String(repeating: zeros && !left ? "0" : " ", count: missing)
        return left ? content + pad : pad + content
    }

    package var program: CheckedProgram { CheckedProgram(call, output: result) }

    package static let samples = Value.allCases.map { VerbSketch(value: $0, precision: $0 == .integer ? nil : 2) }
}

/// The bytes copied to build a text one by one.
package struct ConcatCost: Sendable, Equatable {
    package struct Growth: Sendable, Equatable {
        /// How many bytes there already were, all copied to the new block.
        package let copied: Int
        package let capacity: Int
    }

    package let rounds: Int
    package init(rounds: Int) { self.rounds = rounds }

    /// With `+=`, turn `n` copies the `n - 1` bytes that already exist.
    package var concatenated: Int { rounds * (rounds - 1) / 2 }

    package var growths: [Growth] {
        var growths: [Growth] = [], capacity = 0
        while capacity < rounds {
            let next = capacity == 0 ? 8 : GrowingSlice.capacity(after: capacity, elementSize: 1)
            growths.append(Growth(copied: capacity, capacity: next))
            capacity = next
        }
        return growths
    }

    package var built: Int { growths.map(\.copied).reduce(0, +) }
}
