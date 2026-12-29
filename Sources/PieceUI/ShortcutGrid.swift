import LearnUI
import SwiftUI

/// Os cartões da Visão geral: dois por linha, ou um onde o texto grande deixaria cada cartão com
/// duas ou três palavras por linha.
package struct ShortcutGrid<Cards: View>: View {
    @Environment(\.textScale) private var scale
    @ViewBuilder let cards: Cards

    package init(@ViewBuilder cards: () -> Cards) { self.cards = cards() }

    package var body: some View {
        CardGrid(minimum: 230 * min(max(scale, 1), 1.4), limit: 2) { cards }
    }
}
