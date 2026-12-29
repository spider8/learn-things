import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Os 64 bits de um bloom filter e os três que uma chave pede.
struct BloomFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var key = BloomBits.asked[0]
    @State private var extra = 0

    var body: some View {
        let filter = BloomBits(extra: extra), asked = BloomBits.positions(key)
        VStack(spacing: 14) {
            NamedPicker(label: lang.t("Is it there?", "Está lá?"), selection: $key, options: BloomBits.asked.map { ($0, $0) })
            grid(filter, asked)
            HStack(spacing: 7) {
                ForEach(Array(asked.enumerated()), id: \.offset) { _, bit in
                    let on = filter.lit.contains(bit)
                    ValueChip(name: "bit \(bit)", value: on ? "1" : "0", tint: on ? Theme.pass : Theme.fail)
                }
            }
            StopSlider(name: lang.t("Keys in the filter", "Chaves no filtro"), value: "\(filter.keys.count)", stop: $extra, count: BloomBits.extra.count + 1)
            ScoreRow {
                ScoreTile("\(filter.lit.count)", lang.t("bits on, of 64", "bits acesos, de 64"), tint: TokenPalette.identifier)
                ScoreTile(lang.percent(filter.falsePositive * 100, digits: 1), lang.t("false positives", "falsos positivos"), tint: Theme.warn)
            }
            FigureNote(note(filter), color: Theme.text, reserving: notes, lines: .center).frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.25), value: extra)
    }

    private func grid(_ filter: BloomBits, _ asked: [Int]) -> some View {
        let side = 17 * scale.figureScale
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(side), spacing: 3), count: 16), spacing: 3) {
            ForEach(0..<BloomBits.size, id: \.self) { bit in
                let on = filter.lit.contains(bit), wanted = asked.contains(bit), shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
                shape.fill(TokenPalette.identifier.opacity(on ? 0.7 : 0.08))
                    .strokeBorder(wanted ? (on ? Theme.pass : Theme.fail) : TokenPalette.identifier.opacity(0.3), lineWidth: wanted ? 2.5 : 1)
                    .frame(height: side)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Bits on: ", "Bits acesos: ") + filter.lit.sorted().map(String.init).joined(separator: ", "))
    }

    private var notes: [String] { [0, BloomBits.extra.count].flatMap { n in BloomBits.asked.map { note(BloomBits(extra: n), $0) } } }

    private func note(_ filter: BloomBits) -> String { note(filter, key) }
    private func note(_ filter: BloomBits, _ key: String) -> String {
        guard filter.maybe(key) else {
            return lang.t("One bit off is enough: if `\(key)` had been stored, it would have turned it on. **The file isn't even opened.**", "Basta um bit apagado: se a `\(key)` tivesse sido guardada, ela o teria acendido. **O arquivo nem é aberto.**")
        }
        return filter.keys.contains(key) ? lang.t("All three are on, and `\(key)` is there. The filter only says \"maybe\", and the read goes to the file to find out.", "Os três estão acesos, e a `\(key)` está lá. O filtro só diz \"talvez\", e a leitura vai ao arquivo tirar a dúvida.")
            : lang.t("All three are on, but **other keys** turned them on: `\(key)` was never stored. The read goes to the file for nothing.", "Os três estão acesos, mas foram **outras chaves** que os acenderam: a `\(key)` nunca foi guardada. A leitura vai ao arquivo à toa.")
    }
}
