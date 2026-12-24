import LearnCore
import SwiftUI

/// O enunciado em cima do editor enquanto o painel da direita está fechado, igual em todos os
/// cursos: nenhum exercício fica sem o que pede nem sem o caminho para as dicas.
public struct PromptBanner<Prompt: View>: View {
    @Environment(\.appLanguage) private var language
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    @State private var textHeight: CGFloat = 112
    private let reserved: CGFloat
    private let onOpenInspector: () -> Void
    private let prompt: Prompt

    /// - Parameter reserved: a altura de que o cabeçalho, o editor e os testes precisam.
    public init(reserved: CGFloat, onOpenInspector: @escaping () -> Void, @ViewBuilder prompt: () -> Prompt) {
        self.reserved = reserved
        self.onOpenInspector = onOpenInspector
        self.prompt = prompt()
    }

    /// O texto rola, então é ele que cede numa janela baixa: senão o cabeçalho sai cortado.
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
