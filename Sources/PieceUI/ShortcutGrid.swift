import LearnUI
import SwiftUI

/// The Overview cards: two per row, or one where large text would leave each card with two or three
/// words per line.
package struct ShortcutGrid<Cards: View>: View {
    @Environment(\.textScale) private var scale
    @ViewBuilder let cards: Cards

    package init(@ViewBuilder cards: () -> Cards) { self.cards = cards() }

    package var body: some View {
        CardGrid(minimum: 230 * min(max(scale, 1), 1.4), limit: 2) { cards }
    }
}
