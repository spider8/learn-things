import LearnCore
import SwiftUI

public extension EnvironmentValues {
    /// Escala do texto escolhida em Visualizar ▸ Aumentar o texto (⌘+).
    @Entry var textScale: CGFloat = 1
    /// O idioma escolhido, para as views que não têm o modelo do curso à mão.
    @Entry var appLanguage: AppLanguage = .en
}

/// Os passos de Visualizar ▸ Aumentar/Diminuir o texto, até o dobro do tamanho.
public enum TextScale {
    public static let steps: [Double] = [0.85, 1, 1.15, 1.3, 1.5, 1.75, 2]

    public static func step(_ current: Double, by delta: Int) -> Double {
        let index = steps.firstIndex { $0 >= current - 0.001 } ?? 1
        return steps[min(max(index + delta, 0), steps.count - 1)]
    }
}
