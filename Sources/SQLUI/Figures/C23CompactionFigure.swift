import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// As duas políticas recebendo os mesmos flushes, com o que cada uma grava e o que cada uma dá a ler.
struct CompactionFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var ratio = 4
    @State private var flushes = 15

    private var k: CGFloat { scale.figureScale }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Ratio between levels", "Razão entre níveis"), selection: $ratio, options: [(4, "T = 4"), (10, "T = 10")])
            StopSlider(name: lang.t("flushes received", "flushes recebidos"), value: "\(flushes)", stop: $flushes, count: 64)
            HStack(alignment: .top, spacing: 18) {
                column("tiered", .tiered, TokenPalette.identifier)
                column("leveled", .leveled, TokenPalette.type)
            }
            .frame(maxWidth: 600 * k)
            FigureNote(note, reserving: Self.notes(lang), lines: .center).frame(maxWidth: 560 * k)
        }
        .animation(.snappy(duration: 0.25), value: flushes)
        .animation(.snappy(duration: 0.25), value: ratio)
    }

    private func column(_ name: String, _ policy: CompactionCost.Policy, _ tint: Color) -> some View {
        let cost = CompactionCost(policy, ratio: ratio, flushes: flushes)
        return VStack(spacing: 8) {
            Text(verbatim: name).font(.system(size: max(13 * k, 11), weight: .semibold)).foregroundStyle(tint)
            ForEach(0..<3) { level in shelf(cost.levels[level], level: level, tint) }
            VStack(spacing: 6) {
                ValueChip(name: lang.t("written ÷ received", "gravado ÷ recebido"), value: cost.amplification.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: lang.t("en_US", "pt_BR")))), tint: tint)
                ValueChip(name: lang.t("runs to read", "runs a ler"), value: "\(cost.runs)", tint: tint)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// A prateleira inteira é o que o nível comporta; cada peça é um run ordenado.
    private func shelf(_ runs: [Int], level: Int, _ tint: Color) -> some View {
        let capacity = [ratio, ratio * ratio, ratio * ratio * ratio][level], exists = level < 2 || ratio == 4
        return VStack(alignment: .leading, spacing: 2) {
            GeometryReader { space in
                HStack(spacing: 2) {
                    ForEach(Array(runs.enumerated()), id: \.offset) { _, size in
                        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
                        shape.fill(tint.opacity(0.35)).overlay(shape.strokeBorder(tint))
                            .overlay { if space.size.width * CGFloat(size) / CGFloat(capacity) > 22 { Text(verbatim: "\(size)").font(.system(size: max(10.5 * k, Theme.minimumSize), weight: .semibold).monospacedDigit()) } }
                            .frame(width: max(space.size.width * CGFloat(size) / CGFloat(capacity) - 2, 2))
                    }
                }
            }
            .frame(height: 24 * k)
            .background(Theme.hairline.opacity(0.5), in: RoundedRectangle(cornerRadius: 3, style: .continuous))
            Text(lang.t("level \(level + 1), holds \(capacity)", "nível \(level + 1), cabe \(capacity)")).font(.system(size: max(10.5 * k, Theme.minimumSize))).foregroundStyle(Theme.secondary)
        }
        .opacity(exists ? 1 : 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("level \(level + 1)", "nível \(level + 1)") + ": " + lang.many(runs.count, "run", "runs", "run", "runs"))
        .accessibilityHidden(!exists)
    }

    private var note: String { Self.notes(lang)[flushes < 4 ? 0 : ratio == 4 ? 1 : 2] }
    private static func notes(_ lang: AppLanguage) -> [String] {
        [lang.t("Each flush brings one full memtable. Tiered puts it beside the others, and leveled merges it into the one run of the level.",
                "Cada flush traz uma memtable cheia. O tiered a põe ao lado das outras, e o leveled a funde no único run do nível."),
         lang.t("Leveled rewrites the level at every arrival, and that's why a read finds **one run per level**. Tiered waits for T runs and writes much less.",
                "O leveled regrava o nível a cada chegada, e por isso a leitura acha **um run por nível**. O tiered espera juntar T runs e grava bem menos."),
         lang.t("With a larger ratio there are fewer levels. Leveled pays with more writing, and tiered with more runs **piling up** before each merge.",
                "Com a razão maior há menos níveis. O leveled paga gravando mais, e o tiered, com mais runs **acumulados** antes de cada fusão.")]
    }
}
