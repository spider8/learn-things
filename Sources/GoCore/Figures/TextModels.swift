import Foundation
import LearnCore

/// Uma runa, os bytes dela e o papel de cada bit.
package struct RuneSketch: Sendable, Equatable, Identifiable {
    package struct Byte: Sendable, Equatable {
        package let value: UInt8
        /// O começo do byte, que diz quantos bytes a runa tem ou que ele é continuação.
        package let prefix: String
        /// Os bits que sobram, pedaços do número da runa.
        package let payload: String
    }

    /// Em que byte do texto ela começa.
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

    /// As letras da tela, cada uma com as suas runas.
    package static func letters(of text: String) -> [(text: String, runes: [RuneSketch])] {
        var rest = runes(of: text)[...]
        return text.map { letter in
            let count = letter.unicodeScalars.count
            defer { rest = rest.dropFirst(count) }
            return (String(letter), Array(rest.prefix(count)))
        }
    }
}

/// Um texto digitado, contado inteiro. O desenho para nas primeiras letras, e a figura diz quantas ficaram de fora.
package struct TypedText: Sendable, Equatable {
    package static let drawn = 8

    package let text: String
    package init(_ text: String) { self.text = text }

    /// O que o leitor vê como letra; o Go não tem uma função para isso.
    package var letterCount: Int { text.count }
    /// O `utf8.RuneCountInString(s)`.
    package var runeCount: Int { text.unicodeScalars.count }
    /// O `len(s)`.
    package var byteCount: Int { text.utf8.count }

    package var shown: [(text: String, runes: [RuneSketch])] { RuneSketch.letters(of: String(text.prefix(Self.drawn))) }
    package var hidden: Int { max(letterCount - Self.drawn, 0) }
}

/// Um verbo do `Printf` montado peça por peça, com o que ele escreve.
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
    /// Num inteiro não há casas: `%08.2d` seria outra coisa, o mínimo de algarismos, que ainda desliga os zeros. A
    /// escolha fica guardada para quando o valor voltar a ter casas.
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

    /// O valor em texto, antes de completar a largura.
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

/// Os bytes copiados para montar um texto de um em um.
package struct ConcatCost: Sendable, Equatable {
    package struct Growth: Sendable, Equatable {
        /// Quantos bytes já havia, todos copiados para o bloco novo.
        package let copied: Int
        package let capacity: Int
    }

    package let rounds: Int
    package init(rounds: Int) { self.rounds = rounds }

    /// Com `+=`, a volta `n` copia os `n - 1` bytes que já existem.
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
