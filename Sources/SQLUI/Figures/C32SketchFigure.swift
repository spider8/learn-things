import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The smallest hashes on a ruler, and the estimate that comes from the last of them.
struct SketchFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var merging = false
    @State private var power = 1

    private static let sizes = [16, 64, 256, 1_024, 4_096]
    private static let kept = sizes.map { DistinctSketch.smallest($0, of: DistinctSketch.sessions) }
    private static let early = DistinctSketch.smallest(256, of: DistinctSketch.januaryFebruary)
    private static let late = DistinctSketch.smallest(256, of: DistinctSketch.februaryMarch)
    private static let both = DistinctSketch.merged(early, late, k: 256)

    private var k: CGFloat { scale.figureScale }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Question", "Pergunta"), selection: $merging, options: [(false, lang.t("one sketch", "um sketch")), (true, lang.t("merging two", "juntar dois"))])
            if merging { union } else { single }
            FigureNote(merging ? Self.notes(lang)[1] : Self.notes(lang)[0], reserving: Self.notes(lang), lines: .center).frame(maxWidth: 560 * k)
        }
        .animation(.snappy(duration: 0.3), value: power)
    }

    private var single: some View {
        let kept = Self.kept[power], last = kept.last ?? 0
        return VStack(spacing: 14) {
            StopSlider(name: lang.t("keeps the smallest", "guarda os menores"), value: Numbers.integer(Self.sizes[power], language: lang), stop: $power, count: Self.sizes.count)
            ruler(lang.t("20,000 sessions, each at its hash", "20.000 sessões, cada uma no seu hash"), kept, end: last * 1.12, tint: TokenPalette.identifier)
            FlowLayout(spacing: 8) {
                ValueChip(name: "(k − 1) / u", value: "\(Numbers.integer(kept.count - 1, language: lang)) / \(decimal(last))", tint: Theme.secondary)
                ValueChip(name: lang.t("estimate", "estimativa"), value: Numbers.integer(DistinctSketch.estimate(kept), language: lang), tint: TokenPalette.identifier)
                ValueChip(name: lang.t("exact", "exato"), value: Numbers.integer(20_000, language: lang), tint: Theme.pass)
            }
        }
    }

    private var union: some View {
        let end = max(Self.early.last ?? 0, Self.late.last ?? 0) * 1.05
        return VStack(spacing: 12) {
            ruler(lang.t("January and February: estimate \(count(Self.early)), exact 4,997", "janeiro e fevereiro: estimativa \(count(Self.early)), exato 4.997"), Self.early, end: end, tint: TokenPalette.identifier)
            ruler(lang.t("February and March: estimate \(count(Self.late)), exact 4,998", "fevereiro e março: estimativa \(count(Self.late)), exato 4.998"), Self.late, end: end, tint: TokenPalette.type)
            ruler(lang.t("the 256 smallest of the two", "os 256 menores dos dois"), Self.both, end: end, tint: TokenPalette.keyword)
            FlowLayout(spacing: 8) {
                ValueChip(name: lang.t("adding the exact counts", "somar as contagens exatas"), value: Numbers.integer(9_995, language: lang), tint: Theme.fail)
                ValueChip(name: lang.t("merging the sketches", "juntar os sketches"), value: count(Self.both), tint: TokenPalette.keyword)
                ValueChip(name: lang.t("exact", "exato"), value: Numbers.integer(7_623, language: lang), tint: Theme.pass)
            }
        }
    }

    private func count(_ kept: [Double]) -> String { Numbers.integer(DistinctSketch.estimate(kept), language: lang) }
    private func decimal(_ value: Double) -> String { value.formatted(.number.precision(.significantDigits(3)).locale(Locale(identifier: lang.t("en_US", "pt_BR")))) }

    private func ruler(_ name: String, _ kept: [Double], end: Double, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).font(.system(size: max(11.5 * k, Theme.minimumSize), weight: .semibold)).foregroundStyle(tint)
            Canvas { context, size in
                context.fill(Path(CGRect(x: 0, y: size.height - 1, width: size.width, height: 1)), with: .color(Theme.secondary.opacity(0.5)))
                // With thousands of ticks the ruler would become a smear; the opacity shows where
                // they pile up.
                let ink = kept.count > 300 ? 0.18 : kept.count > 100 ? 0.6 : 0.9
                for u in kept {
                    context.fill(Path(CGRect(x: u / end * size.width - 0.75, y: 2, width: 1.5, height: size.height - 3)), with: .color(tint.opacity(ink)))
                }
                if let last = kept.last {
                    context.fill(Path(CGRect(x: last / end * size.width - 1.25, y: 0, width: 2.5, height: size.height)), with: .color(Theme.warn))
                }
            }
            .frame(height: 30 * k)
            HStack {
                Text(verbatim: "0")
                Spacer()
                Text(verbatim: "u = \(decimal(kept.last ?? 0))").foregroundStyle(Theme.warn).fontWeight(.semibold)
            }
            .font(.system(size: max(10.5 * k, Theme.minimumSize)).monospacedDigit()).foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: 560)
        .accessibilityElement(children: .combine)
    }

    private static func notes(_ lang: AppLanguage) -> [String] {
        [lang.t("The hash spreads the sessions evenly from 0 to 1, and repeated ones fall in the same place. If the smallest 64 fit before 0.003, there must be about 20 thousand in all. More hashes shrink the typical error, though one draw may still miss by more.",
                "O hash espalha as sessões por igual de 0 a 1, e as repetidas caem no mesmo lugar. Se os 64 menores cabem antes de 0,003, deve haver umas 20 mil ao todo. Guardar mais hashes diminui o erro típico, embora um sorteio ainda possa errar mais."),
         lang.t("The sessions of February are in both, and adding counts them **twice**. In the sketches they fall on the same point, and the merge keeps only one.",
                "As sessões de fevereiro estão nos dois, e a soma as conta **duas vezes**. Nos sketches elas caem no mesmo ponto, e a junção fica com um só.")]
    }
}
