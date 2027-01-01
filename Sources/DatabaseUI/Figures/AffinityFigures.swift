import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum AffinityFigures: String, FigureGroup {
    case converter = "affinity-converter"

    var body: some View { AffinityConverterFigure() }
}

/// What a column keeps of a value, according to its affinity.
nonisolated enum Affinity: String, CaseIterable, Sendable {
    case text = "TEXT", integer = "INTEGER", real = "REAL", blob = "BLOB"

    enum Value: Hashable, Sendable {
        case null, integer(Int), real(Double), text(String)

        /// How the value is written in SQL, and also how SQLite's `quote()` returns it.
        var literal: String {
            switch self {
            case .null: "NULL"
            case .integer(let n): "\(n)"
            case .real(let x): "\(x)"
            case .text(let text): "'\(text)'"
            }
        }

        /// The name `typeof()` gives the class.
        var storageClass: String {
            switch self {
            case .null: "null"
            case .integer: "integer"
            case .real: "real"
            case .text: "text"
            }
        }

        var isText: Bool { storageClass == "text" }
        /// The number the text is from start to end, not counting the surrounding spaces.
        var number: Double? { if case .text(let text) = self { Double(text.trimmingCharacters(in: .whitespaces)) } else { nil } }
    }

    static let samples: [Value] = [.text("12"), .text(" 3.5 "), .text("1e3"), .text("12abc"), .integer(7), .real(7.5), .null]

    func store(_ value: Value) -> Value {
        switch (self, value) {
        case (_, .null), (.blob, _), (.text, .text): return value
        case (.text, _): return .text(value.literal)
        case (.real, .integer(let n)): return .real(Double(n))
        case (.integer, .text), (.real, .text):
            guard let number = value.number else { return value }
            return self == .integer && number == number.rounded() ? .integer(Int(number)) : .real(number)
        default: return value
        }
    }

    /// A comparison in the table with `age INTEGER` = 30 and `name TEXT` = '42'.
    struct Comparison: Identifiable, Sendable {
        let left: String
        let right: String
        /// The side that changes before the operation, and what it becomes.
        let converted: (left: Bool, into: String)?
        let result: Bool
        var id: String { "\(left) = \(right)" }
    }

    static let comparisons = [
        Comparison(left: "age", right: "'30'", converted: (false, "30"), result: true),
        Comparison(left: "name", right: "42", converted: (false, "'42'"), result: true),
        Comparison(left: "30", right: "'30'", converted: nil, result: false),
        Comparison(left: "age + 0", right: "'30'", converted: nil, result: false),
    ]
}

private struct AffinityConverterFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var affinity = Affinity.integer
    @State private var value = Affinity.samples[0]

    var body: some View {
        let stored = affinity.store(value)
        VStack(spacing: 18) {
            VStack(spacing: 12) {
                FigureTitle(lang.t("On the way in", "Na entrada"), color: Theme.secondary)
                FlowLayout(spacing: 12) {
                    HStack(spacing: 8) {
                        FigureNote(lang.t("column", "coluna")).fixedSize()
                        FigurePicker(label: lang.t("Column", "Coluna"), selection: $affinity, options: Affinity.allCases.map { ($0, $0.rawValue) })
                    }
                    HStack(spacing: 8) {
                        FigureNote(lang.t("value", "valor")).fixedSize()
                        Picker(lang.t("Value", "Valor"), selection: $value) {
                            ForEach(Affinity.samples, id: \.self) { Text(verbatim: $0.literal).tag($0) }
                        }
                        .labelsHidden()
                        .fixedSize()
                    }
                }
                HStack(spacing: 12) {
                    chip(value.literal, value.storageClass)
                    VStack(spacing: 2) {
                        FigureNote(affinity.rawValue, color: Theme.text)
                        FigureArrow()
                    }
                    chip(stored.literal, stored.storageClass, changed: stored != value)
                }
                FigureNote(note(affinity, value), reserving: Affinity.allCases.flatMap { side in Affinity.samples.map { note(side, $0) } }, lines: .center)
                    .frame(maxWidth: 480)
            }
            Divider()
            VStack(spacing: 10) {
                FigureTitle(lang.t("In a comparison", "Numa comparação"), color: Theme.secondary)
                FigureNote(lang.t("`age` is an INTEGER column with 30, and `name` a TEXT column with `'42'`.", "`age` é uma coluna INTEGER com 30, e `name`, uma coluna TEXT com `'42'`."), lines: .center)
                ViewThatFits(in: .horizontal) {
                    comparisons(wide: true)
                    comparisons(wide: false)
                }
            }
        }
        .animation(.smooth(duration: 0.25), value: stored)
    }

    private func color(_ storageClass: String) -> Color {
        switch storageClass {
        case "text": TokenPalette.string
        case "integer": TokenPalette.number
        case "real": TokenPalette.type
        default: Theme.secondary
        }
    }

    /// The value with its class below; the strong outline marks a value that changed.
    private func chip(_ literal: String, _ storageClass: String, changed: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous), tint = color(storageClass)
        return VStack(spacing: 3) {
            Text(verbatim: literal)
                .font(Theme.scaled(16, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.text)
                .fixedSize()
            FigureNote(storageClass, color: tint)
        }
        .frame(width: 92 * scale.figureScale, height: 52 * scale.figureScale)
        .background(tint.opacity(changed ? 0.24 : 0.12), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(changed ? 1 : 0.45), lineWidth: changed ? 2 : 1))
        .accessibilityElement(children: .combine)
    }

    private func comparisons(wide: Bool) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: wide ? 7 : 11) {
            ForEach(Affinity.comparisons) { comparison in
                GridRow(alignment: .center) {
                    if wide {
                        code(comparison)
                        FigureNote(reason(comparison)).fixedSize()
                    } else {
                        VStack(alignment: .leading, spacing: 3) {
                            code(comparison)
                            FigureNote(reason(comparison))
                        }
                    }
                    HStack(spacing: 5) {
                        Image(systemName: comparison.result ? "checkmark" : "xmark").accessibilityRemoveTraits(.isSelected)
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.5, weight: .bold))
                        FigureTitle(comparison.result ? lang.t("true", "verdadeiro") : lang.t("false", "falso"), color: comparison.result ? Theme.pass : Theme.fail)
                    }
                    .foregroundStyle(comparison.result ? Theme.pass : Theme.fail)
                    .fixedSize()
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func code(_ comparison: Affinity.Comparison) -> some View {
        HStack(spacing: 5) {
            side(comparison.left, converted: comparison.converted?.left == true)
            FigureTitle("=", color: Theme.secondary, mono: true)
            side(comparison.right, converted: comparison.converted?.left == false)
        }
        .fixedSize()
    }

    private func side(_ text: String, converted: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return FigureTitle(text, mono: true)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(converted ? Theme.warn.opacity(0.25) : Theme.selection, in: shape)
            .overlay(shape.strokeBorder(converted ? Theme.warn : .clear, lineWidth: 1.5))
    }

    private func reason(_ comparison: Affinity.Comparison) -> String {
        if let converted = comparison.converted {
            let text = converted.left ? comparison.left : comparison.right
            return lang.t("the column turns `\(text)` into `\(converted.into)`", "a coluna faz `\(text)` virar `\(converted.into)`")
        }
        return comparison.left == "30" ? lang.t("neither side is a column", "nenhum lado é coluna") : lang.t("a calculation is not a column", "uma conta não é uma coluna")
    }

    private func note(_ affinity: Affinity, _ value: Affinity.Value) -> String {
        switch (affinity, value) {
        case (_, .null): return lang.t("NULL is never converted.", "NULL nunca é convertido.")
        case (.blob, _): return lang.t("A BLOB column converts nothing.", "Uma coluna BLOB não converte nada.")
        case (.text, .text): return lang.t("It is already text, and stays as it was written.", "Já é texto, e fica como foi escrito.")
        case (.text, _): return lang.t("The column prefers text, so the number becomes text.", "A coluna prefere texto, então o número vira texto.")
        case (.integer, .integer): return lang.t("It is already an integer.", "Já é um inteiro.")
        case (.integer, .real): return lang.t("7.5 would lose its half as an integer, so it stays real.", "7.5 perderia a metade se virasse inteiro, então fica real.")
        case (.real, .integer): return lang.t("The column prefers reals, so 7 becomes 7.0.", "A coluna prefere reais, então o 7 vira 7.0.")
        case (.real, .real): return lang.t("It is already a real.", "Já é um real.")
        default: break
        }
        guard value.number != nil else {
            return lang.t("Is the whole text a number? **No**, `abc` is left over. It stays text, and nothing is refused.", "O texto é um número do começo ao fim? **Não**, sobra `abc`. Ele fica texto, e nada é recusado.")
        }
        let real = affinity == .integer && affinity.store(value).storageClass == "real"
        return lang.t("Is the whole text a number? **Yes**, so it becomes one.", "O texto é um número do começo ao fim? **Sim**, então vira número.")
            + (real ? lang.t(" 3.5 is not an integer, so it stays real.", " 3.5 não é inteiro, então fica real.") : "")
    }
}
