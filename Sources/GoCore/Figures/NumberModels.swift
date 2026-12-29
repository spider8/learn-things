import LearnCore

/// Um inteiro de oito bits, com ou sem sinal, que dá a volta quando a conta não cabe.
package struct WrappingByte: Sendable, Equatable {
    package enum Event: Sendable, Equatable {
        case none
        /// A conta pedia o valor `exact`, que passa do limite de cima ou de baixo.
        case above(exact: Int), below(exact: Int)
    }

    package private(set) var bits: UInt8
    package let signed: Bool
    package private(set) var event = Event.none
    /// A soma acendeu um nono bit, que não tem onde ficar.
    package private(set) var carry = false

    package init(_ value: Int, signed: Bool) {
        bits = UInt8(truncatingIfNeeded: value)
        self.signed = signed
    }

    package var value: Int { signed ? Int(Int8(bitPattern: bits)) : Int(bits) }
    package var range: ClosedRange<Int> { signed ? -128...127 : 0...255 }

    /// O peso de cada bit, da esquerda para a direita.
    package var weights: [Int] { (0..<8).reversed().map { $0 == 7 && signed ? -128 : 1 << $0 } }
    package var digits: [Bool] { (0..<8).reversed().map { bits >> $0 & 1 == 1 } }

    package mutating func add(_ n: Int) {
        let exact = value + n
        event = exact > range.upperBound ? .above(exact: exact) : exact < range.lowerBound ? .below(exact: exact) : .none
        carry = n > 0 && Int(bits) + n > 255
        bits = UInt8(truncatingIfNeeded: exact)
    }

    /// A soma dos pesos acesos, que é o número.
    package var sum: String {
        let lit = zip(weights, digits).filter(\.1).map(\.0)
        return (lit.isEmpty ? "0" : lit.map(String.init).joined(separator: " + ")) + (lit.count == 1 ? "" : lit.isEmpty ? "" : " = \(value)")
    }
}

/// A conversão depois e antes de dividir.
package enum ConversionOrder {
    package static func after(_ lang: AppLanguage) -> String { lang.t("float64(liters / bottles)", "float64(litros / garrafas)") }
    package static func before(_ lang: AppLanguage) -> String { lang.t("float64(liters) / float64(bottles)", "float64(litros) / float64(garrafas)") }

    package static func program(_ lang: AppLanguage) -> CheckedProgram {
        CheckedProgram("""
            \(lang.t("liters, bottles", "litros, garrafas")) := 7, 2
            fmt.Println(\(after(lang)))
            fmt.Println(\(before(lang)))
            """, output: "3\n3.5")
    }
}
