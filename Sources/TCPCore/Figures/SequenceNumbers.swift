import Foundation

/// The computation of the course's `wrap` and `unwrap`.
package enum SequenceNumbers {
    package static let lap = 1 << 32

    package static func wrap(_ absolute: Int, isn: UInt32) -> UInt32 { isn &+ UInt32(truncatingIfNeeded: absolute) }

    /// The absolute one closest to the reference among all those that go on the wire with this number.
    package static func unwrap(_ wire: UInt32, isn: UInt32, checkpoint: Int) -> Int {
        let offset = Int(wire &- isn)
        return offset + max(0, Int((Double(checkpoint - offset) / Double(lap)).rounded(.toNearestOrAwayFromZero))) * lap
    }
}
