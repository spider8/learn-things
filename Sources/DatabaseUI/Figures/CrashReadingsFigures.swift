import LearnCore
import LearnUI
import SwiftUI

enum CrashReadingsFigures: String, FigureGroup {
    case powerCutOutcomes = "power-cut-outcomes"

    var body: some View {
        switch self {
        case .powerCutOutcomes: PowerCutOutcomesFigure()
        }
    }
}

/// What the disk has of each write when the power goes out, in each of the three outcomes of the
/// Power failure screen.
nonisolated struct PowerCut: Sendable {
    enum Fate: CaseIterable, Sendable { case arrives, lost, torn }
    enum Copy: Sendable { case new, old, torn }

    /// The operations on a file, in order: the page written, or nil for a sync.
    let ops: [Int?]

    static let sample = PowerCut(ops: [2, nil, 7, 3])

    /// One per operation; nil in place of a sync.
    func disk(after cut: Int, _ fate: Fate) -> [Copy?] {
        let synced = ops.prefix(cut).lastIndex { $0 == nil } ?? 0
        return ops.indices.map { i in
            guard ops[i] != nil else { return nil }
            if i >= cut { return .old }
            if i < synced { return .new }
            return switch fate {
            case .arrives: .new
            case .lost: .old
            case .torn: i == cut - 1 ? .torn : .new
            }
        }
    }
}

/// The same writes, in the same order, with the cut wherever the reader wants, and what the disk
/// has of them in each outcome.
private struct PowerCutOutcomesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.figureStep) private var photographed
    @State private var chosen = PowerCut.sample.ops.count
    private let sample = PowerCut.sample

    private var cut: Int { photographed.map { min($0, sample.ops.count) } ?? chosen }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    FigureTitle(lang.t("The program writes", "O programa grava"))
                    Spacer(minLength: 4)
                    Label(lang.t("power cut", "corte de energia"), systemImage: "bolt.fill")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
                        .foregroundStyle(Theme.fail)
                        .fixedSize()
                }
                strip { i in asked(i) }
                Slider(value: Binding(get: { Double(cut) }, set: { chosen = Int($0.rounded()) }), in: 0...Double(sample.ops.count), step: 1)
                    .figureControls()
                    .labelsHidden()
                    .padding(.horizontal, -5)
                    .accessibilityLabel(lang.t("Power cut after", "Corte depois de"))
                    .accessibilityValue(lang.many(cut, "operation", "operations", "operação", "operações"))
            }
            ForEach(PowerCut.Fate.allCases, id: \.self) { fate in
                let copies = sample.disk(after: cut, fate)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        FigureTitle(name(fate)).fixedSize()
                        FigureNote(meaning(fate))
                    }
                    strip { i in
                        if let copy = copies[i], let page = sample.ops[i] {
                            onDisk(copy, number: page)
                        } else {
                            Rectangle().fill(Theme.warn.opacity(i < cut ? 0.6 : 0.2)).frame(width: 2).accessibilityHidden(true)
                        }
                    }
                }
                .accessibilityElement(children: .contain)
            }
            FigureNote(note(cut), color: Theme.text, reserving: (0...sample.ops.count).map(note), lines: .center)
                .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: 540 * scale.figureScale)
        .animation(still ? nil : .smooth(duration: 0.35), value: chosen)
    }

    /// One column per operation, with the cut line at the same point in time on every tape.
    private func strip(@ViewBuilder cell: @escaping (Int) -> some View) -> some View {
        HStack(spacing: 0) {
            ForEach(sample.ops.indices, id: \.self) { i in
                cell(i).padding(.horizontal, 5).frame(maxWidth: .infinity)
            }
        }
        .frame(height: 44 * scale.figureScale)
        .padding(.horizontal, 2)
        .overlay {
            GeometryReader { box in
                Capsule().fill(Theme.fail)
                    .frame(width: 3)
                    .offset(x: (box.size.width - 3) * CGFloat(cut) / CGFloat(sample.ops.count))
            }
            .padding(.vertical, -3)
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder private func asked(_ i: Int) -> some View {
        let done = i < cut
        Group {
            if let page = sample.ops[i] {
                Label(lang.t("page \(page)", "página \(page)"), systemImage: "square.and.pencil").foregroundStyle(TokenPalette.identifier)
            } else {
                Label("sync", systemImage: "arrow.down.to.line").foregroundStyle(Theme.warn)
            }
        }
        .labelStyle(.titleAndIcon)
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .opacity(done ? 1 : 0.4)
        .accessibilityValue(done ? lang.t("done", "feita") : lang.t("never happened", "nem aconteceu"))
    }

    private func onDisk(_ copy: PowerCut.Copy, number: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let blue = TokenPalette.identifier
        return GeometryReader { box in
            // The new part goes down as far as the write got.
            let part: CGFloat = copy == .new ? 1 : copy == .torn ? 0.5 : 0
            ZStack(alignment: .top) {
                blue.opacity(0.2).frame(height: box.size.height * part)
                Rectangle().fill(Theme.fail).frame(height: 2).offset(y: box.size.height / 2 - 1).opacity(copy == .torn ? 1 : 0)
                VStack(spacing: 0) {
                    if copy != .old { label(lang.t("new", "nova"), blue) }
                    if copy != .new { label(lang.t("old", "velha"), Theme.secondary) }
                }
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(copy == .new ? blue.opacity(0.6) : copy == .torn ? Theme.fail.opacity(0.7) : Theme.tertiary,
                                    style: StrokeStyle(lineWidth: 1, dash: copy == .old ? [4, 3] : [])))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("page \(number)", "página \(number)") + " " + spoken(copy))
    }

    private func label(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            .foregroundStyle(color)
            .lineLimit(1)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func spoken(_ copy: PowerCut.Copy) -> String {
        switch copy {
        case .new: lang.t("new", "nova")
        case .old: lang.t("old", "velha")
        case .torn: lang.t("half new, half old", "metade nova, metade velha")
        }
    }

    private func name(_ fate: PowerCut.Fate) -> String {
        switch fate {
        case .arrives: lang.t("Reaches the disk", "Chega ao disco")
        case .lost: lang.t("Is lost", "Se perde")
        case .torn: lang.t("Last write torn", "Última pela metade")
        }
    }

    private func meaning(_ fate: PowerCut.Fate) -> String {
        switch fate {
        case .arrives: lang.t("everything written before the cut", "tudo o que foi gravado antes do corte")
        case .lost: lang.t("everything after the last sync", "tudo o que veio depois do último sync")
        case .torn: lang.t("the last one with no sync arrives half done", "a última sem sync chega até a metade")
        }
    }

    private func note(_ cut: Int) -> String {
        switch cut {
        case 0: lang.t("Nothing was written. The three outcomes are the same.", "Nada foi gravado. Os três desfechos são iguais.")
        case 1: lang.t("Page 2 is written and has no sync yet. Three disks are possible, and one of them has a torn page.", "A página 2 está gravada e ainda sem sync. Três discos são possíveis, e um deles tem uma página rasgada.")
        case 2: lang.t("The sync returned: page 2 is new in all three outcomes.", "O sync voltou: a página 2 é nova nos três desfechos.")
        case 3: lang.t("Page 2 is safe. Page 7 depends on luck.", "A página 2 está segura. A 7 depende da sorte.")
        default: lang.t("Only page 2 is certain, because only it has a sync after it.", "Só a página 2 é certa, porque só ela tem um sync depois.")
        }
    }
}
