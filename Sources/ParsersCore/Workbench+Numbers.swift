import Foundation
import LearnCore

extension Workbench {
    /// The numbers below the scrubber of `total` steps: all of them when there are few, and
    /// otherwise the first, the last and those in between at the same distance.
    public static func ticks(_ total: Int) -> [Int] {
        guard total > 1 else { return [1] }
        let step = total <= 8 ? 1 : ([2, 5, 10, 20, 50].first { (total - 1) / $0 < 6 } ?? (total + 4) / 5)
        return stride(from: 1, to: total - step / 2, by: step) + [total]
    }

    /// Numbers are written as in the bench's source, with a point and no thousands separator, in
    /// both languages: that way a calculation copied from the screen can be read again.
    private static let numbers = FloatingPointFormatStyle<Double>.number.grouping(.never).locale(Locale(identifier: "en_US_POSIX"))

    /// A value written out up to 15 digits; beyond that, in scientific notation.
    public static func format(_ value: Double, language: AppLanguage) -> String {
        if value.isNaN { return language.t("undefined", "indefinido") }
        if value.isInfinite { return value > 0 ? "∞" : "−∞" }
        let style = numbers.precision(.fractionLength(0...6))
        let plain = value == 0 || (1e-6..<1e15).contains(abs(value))
        return value.formatted(plain ? style : style.notation(.scientific))
    }

    /// The value next to a tree node, with the equals sign. Two decimal places are enough: more
    /// than that runs under the neighboring node.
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

extension Workbench.Run {
    /// Why the calculation doesn't reach a number: division by zero, a number too large or a power
    /// with no real value. Floating point's ∞ stays only next to the node, where the sentence
    /// doesn't fit.
    public func trouble(of id: Int, language: AppLanguage) -> String? {
        let node = nodes[id]
        guard node.isOperator, let result = value(of: id), !result.isFinite else { return nil }
        if node.label == "/", value(of: node.children[1]) == 0 { return language.t("division by zero", "divisão por zero") }
        return result.isNaN ? language.t("undefined", "indefinido") : language.t("too big to show", "grande demais para mostrar")
    }

    /// The operators in the order they are computed, from the leaves to the root.
    private var evaluation: [Int] {
        func visit(_ id: Int) -> [Int] { nodes[id].children.flatMap(visit) + (nodes[id].isOperator ? [id] : []) }
        return root.map(visit) ?? []
    }

    /// The value written out, or why there isn't one.
    public func result(_ language: AppLanguage) -> String? {
        guard let value else { return nil }
        return evaluation.lazy.compactMap { trouble(of: $0, language: language) }.first ?? Workbench.format(value, language: language)
    }

    /// The tree read aloud: "3 + 4 gives 7, 2 * 7 gives 14, …". Stops at the first calculation
    /// without a number.
    public func reading(_ language: AppLanguage) -> String {
        guard value != nil else {
            return language.t(
                "Once the expression is valid, the tree can be evaluated climbing from leaves to root.",
                "Quando a expressão estiver correta, a árvore pode ser avaliada subindo das folhas para a raiz.")
        }
        var parts: [String] = []
        for id in evaluation {
            let node = nodes[id]
            guard let value = value(of: id) else { continue }
            let args = node.children.compactMap { self.value(of: $0) }.map { Workbench.format($0, language: language) }
            let op = node.label == "−" ? "-" : node.label
            let sum = args.count == 1 ? language.t("minus applied to \(args[0])", "o menos aplicado a \(args[0])") : "\(args[0]) \(op) \(args[1])"
            if let trouble = trouble(of: id, language: language) {
                return language.t(
                    "Evaluating climbs from leaves to root: " + (parts + [sum]).joined(separator: ", ") + " stops the sum: \(trouble).",
                    "Avaliar é subir das folhas para a raiz: " + (parts + [sum]).joined(separator: ", ") + " interrompe a conta: \(trouble).")
            }
            parts.append("\(sum) \(language.t("gives", "dá")) \(Workbench.format(value, language: language))")
        }
        let total = result(language) ?? ""
        if parts.isEmpty {
            return language.t("The tree is a single leaf: the value is \(total).", "A árvore é uma folha só: o valor é \(total).")
        }
        return language.t(
            "Evaluating climbs from leaves to root: " + parts.joined(separator: ", ") + ". The result is \(total).",
            "Avaliar é subir das folhas para a raiz: " + parts.joined(separator: ", ") + ". O resultado é \(total).")
    }
}
