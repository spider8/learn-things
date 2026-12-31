import LearnCore
import SwiftUI

public extension EnvironmentValues {
    /// Escala do texto escolhida em Visualizar ▸ Aumentar o texto (⌘+). O app a põe uma vez, na
    /// raiz do curso aberto; num curso que não escala o texto, fica 1.
    @Entry var textScale: CGFloat = 1
    /// O idioma escolhido, posto uma vez pelo app na raiz da janela.
    @Entry var appLanguage: AppLanguage = .en
}

/// Chaves do UserDefaults dos ajustes que valem para todos os cursos, para `@AppStorage`. São os
/// nomes dos apps avulsos: trocar um deles faz o aluno perder o que escolheu.
public enum SettingsKey {
    /// `Double`, um dos `TextScale.steps`.
    public static let textScale = "textScale"
    /// `Bool`, ligado de início: o painel à direita de cada curso.
    public static let showInspector = "showInspector"
    public static let inspectorClosedForWidth = "inspectorClosedForWidth"
    /// `Double`: a largura que o aluno deu ao painel. A da barra lateral, o macOS guarda.
    public static let inspectorWidth = "inspectorWidth"
    /// `Bool`, desligado de início: Editar ▸ Modo vim.
    public static let vimMode = "vimMode"
    /// `Bool`, ligado de início: com o modo vim, a margem conta as linhas a partir do cursor.
    public static let relativeLineNumbers = "relativeLineNumbers"
}

/// Os passos de Visualizar ▸ Aumentar/Diminuir o texto, até o dobro do tamanho.
public enum TextScale {
    public static let steps: [Double] = [0.85, 1, 1.15, 1.3, 1.5, 1.75, 2]

    public static func step(_ current: Double, by delta: Int) -> Double {
        let index = steps.firstIndex { $0 >= current - 0.001 } ?? 1
        return steps[min(max(index + delta, 0), steps.count - 1)]
    }
}
