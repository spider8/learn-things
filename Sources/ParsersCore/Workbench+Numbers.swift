import Foundation
import LearnCore

extension Workbench {
    /// Um valor por extenso até 15 algarismos; fora disso, em notação científica.
    public static func format(_ value: Double, language: AppLanguage) -> String {
        if value.isNaN { return language.t("undefined", "indefinido") }
        if value.isInfinite { return value > 0 ? "∞" : "−∞" }
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...6)).locale(language.locale)
        let plain = value == 0 || (1e-6..<1e15).contains(abs(value))
        return value.formatted(plain ? style : style.notation(.scientific))
    }

    /// O valor ao lado de um nó da árvore, com o sinal de igual. Duas casas bastam: mais que isso
    /// passa por baixo do nó vizinho.
    public static func nodeValue(_ value: Double, language: AppLanguage) -> String {
        guard value.isFinite, abs(value) >= 1e6 else {
            let rounded = (value * 100).rounded() / 100
            return (abs(rounded - value) > 1e-9 ? "≈" : "= ") + format(rounded, language: language)
        }
        let style = FloatingPointFormatStyle<Double>.number.notation(.scientific).precision(.fractionLength(0...2)).locale(language.locale)
        let text = value.formatted(style)
        return (try? style.parseStrategy.parse(text)) == value ? "= " + text : "≈" + text
    }
}
