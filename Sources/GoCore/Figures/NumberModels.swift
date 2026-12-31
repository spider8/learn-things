/// An eight-bit integer, signed or unsigned, that wraps around when the result doesn't fit.
package struct WrappingByte: Sendable, Equatable {
    package enum Event: Sendable, Equatable {
        case none
        /// The math asked for the value `exact`, which goes past the upper or lower limit.
        case above(exact: Int), below(exact: Int)
    }

    package private(set) var bits: UInt8
    package let signed: Bool
    package private(set) var event = Event.none
    /// The sum lit a ninth bit, which has nowhere to stay.
    package private(set) var carry = false

    package init(_ value: Int, signed: Bool) {
        bits = UInt8(truncatingIfNeeded: value)
        self.signed = signed
    }

    package var value: Int { signed ? Int(Int8(bitPattern: bits)) : Int(bits) }
    package var range: ClosedRange<Int> { signed ? -128...127 : 0...255 }

    /// Each bit's weight, from left to right.
    package var weights: [Int] { (0..<8).reversed().map { $0 == 7 && signed ? -128 : 1 << $0 } }
    package var digits: [Bool] { (0..<8).reversed().map { bits >> $0 & 1 == 1 } }

    package mutating func add(_ n: Int) {
        let exact = value + n
        event = exact > range.upperBound ? .above(exact: exact) : exact < range.lowerBound ? .below(exact: exact) : .none
        carry = n > 0 && Int(bits) + n > 255
        bits = UInt8(truncatingIfNeeded: exact)
    }

    /// The sum of the lit weights, which is the number.
    package var sum: String {
        let lit = zip(weights, digits).filter(\.1).map(\.0)
        return (lit.isEmpty ? "0" : lit.map(String.init).joined(separator: " + ")) + (lit.count == 1 ? "" : lit.isEmpty ? "" : " = \(value)")
    }
}

/// The conversion after and before dividing.
package enum ConversionOrder {
    package static let after = "float64(liters / bottles)"
    package static let before = "float64(liters) / float64(bottles)"

    package static let program = CheckedProgram("""
        liters, bottles := 7, 2
        fmt.Println(\(after))
        fmt.Println(\(before))
        """, output: "3\n3.5")
}
