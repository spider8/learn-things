import LearnCore
import SwiftUI

/// The statement above the editor while the right panel is closed, the same in every course: no
/// exercise is left without what it asks or without the way to the hints.
public struct PromptBanner<Prompt: View>: View {
    @Environment(\.appLanguage) private var language
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    @State private var textHeight: CGFloat = 112
    private let reserved: CGFloat
    private let onOpenInspector: () -> Void
    private let prompt: Prompt

    /// - Parameter reserved: the height the header, the editor and the tests need.
    public init(reserved: CGFloat, onOpenInspector: @escaping () -> Void, @ViewBuilder prompt: () -> Prompt) {
        self.reserved = reserved
        self.onOpenInspector = onOpenInspector
        self.prompt = prompt()
    }

    /// The text scrolls, so it is what gives way in a short window: otherwise the header gets cut off.
    private var room: CGFloat { pane.size.height - reserved - 28 - 18 * min(scale, 1.35) }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                LabelText(language.t("Prompt", "Enunciado"), color: Theme.link)
                Spacer()
                Button(action: onOpenInspector) {
                    Label(language.t("Reading & Hints", "Leitura e dicas"), systemImage: "sidebar.right")
                }
                .buttonStyle(.link)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                .help(language.t("Open the right panel with the full prompt and the hints (⌥⌘0)",
                                 "Abrir o painel da direita com o enunciado completo e as dicas (⌥⌘0)"))
            }
            ScrollView {
                prompt
                    .frame(maxWidth: Theme.wideWidth * scale, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { textHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .verticalScrollFade()
            .frame(maxHeight: min(textHeight, pane.height(0.22, atLeast: 112), max(room, 40)))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Theme.fill)
    }
}
