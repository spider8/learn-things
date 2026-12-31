import LearnUI
import SwiftUI

/// The color of each part of the engine. What belongs to search, which the course does not build,
/// stays neutral.
enum EngineInk {
    static let fetch = Theme.secondary
    static let html = TokenPalette.identifier
    static let css = TokenPalette.keyword
    static let layout = TokenPalette.type
    static let paint = TokenPalette.number
    static let click = TokenPalette.op
}
