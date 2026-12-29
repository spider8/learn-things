import Foundation
import LearnCore

extension Workbench {
    /// Os números embaixo da régua de `total` passos: todos quando são poucos, e senão o primeiro, o
    /// último e os do meio à mesma distância.
    public static func ticks(_ total: Int) -> [Int] {
        guard total > 1 else { return [1] }
        let step = total <= 8 ? 1 : ([2, 5, 10, 20, 50].first { (total - 1) / $0 < 6 } ?? (total + 4) / 5)
        return stride(from: 1, to: total - step / 2, by: step) + [total]
    }

    /// Os números são escritos como na fonte da bancada, com ponto e sem separar os milhares, nos dois
    /// idiomas: assim uma conta copiada da tela volta a ser lida.
    private static let numbers = FloatingPointFormatStyle<Double>.number.grouping(.never).locale(Locale(identifier: "en_US_POSIX"))

    /// Um valor por extenso até 15 algarismos; fora disso, em notação científica.
    public static func format(_ value: Double, language: AppLanguage) -> String {
        if value.isNaN { return language.t("undefined", "indefinido") }
        if value.isInfinite { return value > 0 ? "∞" : "−∞" }
        let style = numbers.precision(.fractionLength(0...6))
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
        let style = numbers.notation(.scientific).precision(.fractionLength(0...2))
        let text = value.formatted(style)
        return (try? style.parseStrategy.parse(text)) == value ? "= " + text : "≈" + text
    }
}
