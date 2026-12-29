import LearnCore
import LearnUI
import SwiftUI

/// Processos em paralelo, um por raia, com o tempo da esquerda para a direita. As barras crescem até o
/// instante do passo, e as setas são o que passa de um para o outro: um fork, um sinal, um código de saída.
nonisolated struct ProcessTimeline: Sendable {
    enum Kind: Sendable { case shell, copy, program, waiting, trap, orphan }
    struct Bar: Sendable {
        let row: Int
        let from: Double
        let to: Double
        let kind: Kind
        let label: String
    }
    struct Arrow: Sendable {
        /// Nulo é de fora: o teclado, outro terminal.
        let from: Int?
        let to: Int
        let at: Double
        let label: String
        var isSignal = false
    }
    /// O fim de um processo, com o código dele.
    struct End: Sendable {
        let row: Int
        let at: Double
        let label: String
        let good: Bool
    }

    let rows: [String]
    let bars: [Bar]
    var arrows: [Arrow] = []
    var ends: [End] = []
    let length: Double
    /// O instante de cada passo.
    let stops: [Double]
    /// Os tempos escritos embaixo, se eles são de verdade.
    var marks: [(at: Double, label: String)] = []
}

struct TimelineBoard: View {
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    let timeline: ProcessTimeline
    let step: Int
    let width: CGFloat

    var body: some View {
        let unit = scale.figureScale, now = timeline.stops[min(step, timeline.stops.count - 1)]
        let wide = min(width, 680 * unit), narrow = wide < 460 * unit
        // Na coluna estreita, o nome da raia fica em cima da barra.
        let left = narrow ? 0 : 104 * unit, right = 40 * unit
        let outside = timeline.arrows.contains { $0.from == nil }
        let top = outside ? 26 * unit : 4 * unit, bar = 30 * unit, row = (narrow ? 58 : 54) * unit, drop = narrow ? 18 * unit : 0
        let x = { (time: Double) in left + (wide - left - right) * time / timeline.length }
        let y = { (index: Int) in top + row * CGFloat(index) + drop }
        let bottom = y(timeline.rows.count - 1) + bar
        PinBoard(wide, bottom + (timeline.marks.isEmpty ? 4 : 22) * unit) {
            ForEach(timeline.marks.indices, id: \.self) { index in
                let mark = timeline.marks[index]
                Rectangle().fill(Theme.hairline).pin(CGRect(x: x(mark.at), y: top + drop - 3, width: 1, height: bottom - top - drop + 6))
                SmallText(mark.label).pin(x(mark.at), bottom + 5 * unit, .top)
            }
            ForEach(timeline.rows.indices, id: \.self) { index in
                Mono(timeline.rows[index], size: narrow ? 11 : 12, weight: .semibold)
                    .pin(narrow ? 0 : left - 10 * unit, narrow ? y(index) - 2 * unit : y(index) + bar / 2, narrow ? .bottomLeading : .trailing)
                Capsule().fill(Theme.hairline).pin(CGRect(x: left, y: y(index) + bar / 2, width: wide - left - right, height: 1))
            }
            ForEach(timeline.bars.indices, id: \.self) { index in
                let item = timeline.bars[index], end = min(max(now, item.from), item.to)
                TimelineBar(bar: item, live: now >= item.from && now < item.to)
                    .opacity(now > item.from ? 1 : 0)
                    .pin(CGRect(x: x(item.from), y: y(item.row), width: x(end) - x(item.from), height: bar))
            }
            ForEach(timeline.arrows.indices, id: \.self) { index in
                let arrow = timeline.arrows[index], shown = now >= arrow.at
                let start = arrow.from.map { arrow.to > $0 ? y($0) + bar : y($0) } ?? 14 * unit
                let end = arrow.from.map { arrow.to > $0 ? y(arrow.to) : y(arrow.to) + bar } ?? y(arrow.to)
                let tint = arrow.isSignal ? ShellInk.error : Theme.text
                WireArrow(from: CGPoint(x: x(arrow.at), y: start), to: CGPoint(x: x(arrow.at), y: shown ? end : start), head: shown ? 6 : 0)
                    .stroke(tint, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                    .frame(width: wide, height: bottom)
                    .opacity(shown ? 1 : 0)
                    .pin(0, 0)
                if !arrow.label.isEmpty {
                    SmallText(arrow.label, color: tint, strong: true)
                        .padding(.horizontal, 3)
                        .background(Theme.panel.opacity(0.9))
                        .opacity(shown ? 1 : 0)
                        .pin(x(arrow.at) + (arrow.from == nil ? 0 : 5 * unit), arrow.from == nil ? 0 : (start + end) / 2, arrow.from == nil ? .top : .leading)
                }
            }
            ForEach(timeline.ends.indices, id: \.self) { index in
                let end = timeline.ends[index]
                HStack(spacing: 3) {
                    Image(systemName: end.good ? "stop.circle.fill" : "xmark.circle.fill").font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    SmallText(end.label, color: end.good ? Theme.pass : Theme.fail, strong: true)
                }
                .foregroundStyle(end.good ? Theme.pass : Theme.fail)
                .opacity(now >= end.at ? 1 : 0)
                .pin(x(end.at) + 5 * unit, y(end.row) + bar / 2, .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(now))
    }

    private func spoken(_ now: Double) -> String {
        timeline.rows.indices.map { row in
            if let end = timeline.ends.first(where: { $0.row == row && $0.at <= now }) { return "\(timeline.rows[row]): \(lang.t("ended", "terminou")) \(end.label)" }
            let bar = timeline.bars.last { $0.row == row && $0.from < now }
            return "\(timeline.rows[row]): \(bar?.label ?? lang.t("does not exist", "não existe"))"
        }.joined(separator: "; ")
    }
}

private struct TimelineBar: View {
    @Environment(\.textScale) private var scale
    let bar: ProcessTimeline.Bar
    let live: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        shape.fill(tint.opacity(bar.kind == .waiting ? 0.07 : 0.22))
            .overlay(shape.strokeBorder(tint.opacity(live ? 0.95 : 0.5), style: StrokeStyle(lineWidth: live ? 1.6 : 1, dash: bar.kind == .waiting || bar.kind == .orphan ? [4, 3] : [])))
            .overlay(alignment: .leading) {
                Text(verbatim: bar.label)
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .medium))
                    .foregroundStyle(bar.kind == .waiting ? Theme.secondary : Theme.text)
                    .fixedSize()
                    .padding(.leading, 6)
            }
            .clipShape(shape)
    }

    private var tint: Color {
        switch bar.kind {
        case .shell: ShellInk.program
        case .copy: ShellInk.copy
        case .program: ShellInk.argument
        case .waiting: Theme.secondary
        case .trap: ShellInk.now
        case .orphan: ShellInk.error
        }
    }
}
