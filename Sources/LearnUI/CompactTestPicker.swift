import LearnCore
import SwiftUI

/// A lista de testes numa linha só, para um painel estreito ou com letra grande: a lista ao lado
/// deixava o detalhe do teste numa coluna em que quase nada se lia.
public struct CompactTestPicker<ID: Hashable>: View {
    public struct Item {
        let id: ID
        let title: String
        let symbol: String
        /// O resultado, para o VoiceOver.
        let state: String

        public init(id: ID, title: String, symbol: String, state: String) {
            self.id = id
            self.title = title
            self.symbol = symbol
            self.state = state
        }
    }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let items: [Item]
    @Binding var selection: ID?

    public init(items: [Item], selection: Binding<ID?>) {
        self.items = items
        _selection = selection
    }

    /// Abaixo desta largura do painel, a lista e o detalhe não cabem lado a lado.
    public static func isNeeded(width: CGFloat, scale: CGFloat) -> Bool { width < 560 * min(scale, 1.6) }

    public var body: some View {
        let index = items.firstIndex { $0.id == selection }
        HStack(spacing: 4) {
            Picker(lang.t("Test", "Teste"), selection: $selection) {
                if selection == nil { Text(lang.t("Choose a test", "Escolha um teste")).tag(ID?.none) }
                ForEach(items, id: \.id) { item in
                    Label(item.title, systemImage: item.symbol)
                        .accessibilityLabel("\(item.title), \(item.state)")
                        .tag(Optional(item.id))
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .frame(maxWidth: .infinity, alignment: .leading)
            Group {
                step(-1, from: index, symbol: "chevron.up", label: lang.t("Previous test", "Teste anterior"))
                step(1, from: index, symbol: "chevron.down", label: lang.t("Next test", "Próximo teste"))
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
    }

    private func step(_ delta: Int, from index: Int?, symbol: String, label: String) -> some View {
        let target = index.map { $0 + delta } ?? 0
        return Button { selection = items[target].id } label: { Image(systemName: symbol).clickTarget() }
            .disabled(!items.indices.contains(target))
            .accessibilityLabel(label)
            .help(label)
    }
}
