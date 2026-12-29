import Foundation

/// A conta do `wrap` e do `unwrap` do curso.
package enum SequenceNumbers {
    package static let lap = 1 << 32

    package static func wrap(_ absolute: Int, isn: UInt32) -> UInt32 { isn &+ UInt32(truncatingIfNeeded: absolute) }

    /// O absoluto mais perto da referência entre todos os que saem no fio com este número.
    package static func unwrap(_ wire: UInt32, isn: UInt32, checkpoint: Int) -> Int {
        let offset = Int(wire &- isn)
        return offset + max(0, Int((Double(checkpoint - offset) / Double(lap)).rounded(.toNearestOrAwayFromZero))) * lap
    }
}
