import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// As duas técnicas do capítulo: a diferença que fica constante, e a bandeira somada.
struct IslandsFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var flags = false

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Technique", "Técnica"), selection: $flags, options: [
                (false, lang.t("constant difference", "diferença constante")), (true, lang.t("flag and sum", "marcar e somar")),
            ])
            if flags { SessionsView() } else { DifferenceView() }
        }
    }
}

/// O calendário de janeiro. Cada dia anda para a esquerda o tanto do seu número, e os seguidos caem juntos.
private struct DifferenceView: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        FigureSteps(notes: notes, pace: .milliseconds(2800)) { step in
            VStack(spacing: 14) {
                LiveSQL("dia - (row_number() OVER (ORDER BY dia))::int AS ilha")
                calendar(step)
                FlowLayout(spacing: 6) {
                    ForEach(IslandSketch.islands, id: \.key) { island in
                        RowChip(text: name(island.days), tint: RowInk.kept, look: island.days.count == 4 ? .lit : .idle)
                    }
                }
                .opacity(step == 4 ? 1 : 0)
                .accessibilityHidden(step != 4)
            }
        }
    }

    private func name(_ days: [IslandSketch.Day]) -> String {
        let first = days[0].day, last = days[days.count - 1].day
        return first == last ? "\(first)" : lang.t("\(first) to \(last)", "\(first) a \(last)")
    }

    private func calendar(_ step: Int) -> some View {
        let s = scale.figureScale, tall = 34 * s, floor = 4 * tall
        return GeometryReader { box in
            let slot = box.size.width / 29, size = min(12 * s, max(10, slot * 0.8))
            let x = { (day: Int) in (CGFloat(day - 3) + 0.5) * slot }
            ZStack(alignment: .topLeading) {
                Rectangle().fill(Theme.hairline).frame(height: 1).position(x: box.size.width / 2, y: floor + 3)
                ForEach([5, 10, 15, 20, 25, 30], id: \.self) { day in
                    Text("\(day)").font(.system(size: 10 * s)).foregroundStyle(Theme.secondary).fixedSize().position(x: x(day), y: floor + 13 * s)
                }
                ForEach(IslandSketch.days) { day in
                    let moved = step >= 3 || step == 2 && day.key == 3
                    let level = moved ? IslandSketch.days.filter { $0.key == day.key && $0.day < day.day }.count : 0
                    let tint = step >= 4 ? RowInk.kept : moved ? RowInk.work : RowInk.left
                    let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
                    VStack(spacing: 0) {
                        Text("\(day.day)").font(.system(size: size, weight: .bold).monospacedDigit()).foregroundStyle(Theme.text)
                        Text("\(day.number)").font(.system(size: size).monospacedDigit()).foregroundStyle(RowInk.key).opacity(step >= 1 ? 1 : 0)
                    }
                    .fontWidth(.condensed)
                    .frame(width: slot - 1, height: tall - 4)
                    .background(tint.opacity(0.18), in: shape)
                    .overlay(shape.strokeBorder(tint.opacity(0.7)))
                    .position(x: x(moved ? day.key : day.day), y: floor - (CGFloat(level) + 0.5) * tall)
                    .accessibilityElement()
                    .accessibilityLabel(lang.t("January \(day.day), number \(day.number), minus: \(day.key)", "\(day.day) de janeiro, número \(day.number), diferença \(day.key)"))
                }
            }
        }
        .frame(height: floor + 22 * s)
        .frame(maxWidth: 640 * s)
    }

    private var notes: [String] {
        [
            lang.t("The 17 days of January with a sale, each in its place on the calendar.", "Os 17 dias de janeiro com venda, cada um no seu lugar do calendário."),
            lang.t("Below each day, its `row_number()`, from 1 to 17. The number doesn't skip where the calendar does.", "Embaixo de cada dia, o seu `row_number()`, de 1 a 17. O número não pula onde o calendário pula."),
            lang.t("Each day moves left by its number. The 4 moves 1 and the 5 moves 2: both land on **day 3**.", "Cada dia anda para a esquerda o tanto do seu número. O 4 anda 1 e o 5 anda 2: os dois caem no **dia 3**."),
            lang.t("Neighbors move one step more each, so they land together. A gap in the calendar changes where they land.", "Dias vizinhos andam um passo a mais cada um, então caem juntos. Um buraco no calendário muda o lugar da queda."),
            lang.t("Each pile is an island: **7 islands**, the longest with 4 days. The place where it landed is the `GROUP BY` key.", "Cada pilha é uma ilha: **7 ilhas**, as maiores com 4 dias. O lugar da queda é a chave do `GROUP BY`."),
        ]
    }
}

/// Os pedidos de um cliente e o limite que separa as sessões.
private struct SessionsView: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var limit = 30.0

    var body: some View {
        let sketch = SessionSketch(limit: Int(limit)), sessions = sketch.sessions
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                FigureNote(lang.t("new session after more than **\(sketch.limit)** days", "nova sessão depois de mais de **\(sketch.limit)** dias"))
                Slider(value: $limit, in: 5...60, step: 1) { Text(lang.t("Limit in days", "Limite em dias")) }
                    .labelsHidden()
                    .controlSize(.small)
                    .frame(maxWidth: 260)
                    .accessibilityValue(lang.t("\(sketch.limit) days", "\(sketch.limit) dias"))
            }
            line(sessions)
            Grid(horizontalSpacing: 3, verticalSpacing: 5) {
                row(lang.t("order", "pedido"), SessionSketch.orders.map { day($0.date) }) { _ in Theme.text }
                row(lang.t("days since the previous one (`lag`)", "dias desde o anterior (`lag`)"), SessionSketch.orders.map { $0.gap.map { "\($0)" } ?? "NULL" }) { sketch.flags[$0] == 1 ? RowInk.key : Theme.secondary }
                row(lang.t("flag: starts a session?", "bandeira: começa uma sessão?"), sketch.flags.map { "\($0)" }) { sketch.flags[$0] == 1 ? RowInk.key : Theme.secondary }
                row(lang.t("running sum of the flags", "soma acumulada das bandeiras"), sessions.map { "\($0)" }) { ink(sessions[$0]) }
            }
            .frame(maxWidth: 620 * scale.figureScale)
            FigureNote(note(sketch), reserving: [5, 30, 60].map { note(SessionSketch(limit: $0)) }, lines: .center).frame(maxWidth: 560)
        }
        .animation(.smooth(duration: 0.25), value: sessions)
    }

    private func ink(_ session: Int) -> Color { [RowInk.left, RowInk.work, RowInk.kept][(session - 1) % 3] }

    private func day(_ date: String) -> String {
        let parts = date.split(separator: "-")
        return lang.t("\(parts[1])/\(parts[2])", "\(parts[2])/\(parts[1])")
    }

    private func line(_ sessions: [Int]) -> some View {
        let s = scale.figureScale, offsets = SessionSketch.offsets, total = CGFloat(offsets.last!)
        return GeometryReader { box in
            let x = { (i: Int) in 8 * s + CGFloat(offsets[i]) / total * (box.size.width - 16 * s) }
            ZStack {
                ForEach(offsets.indices.dropFirst(), id: \.self) { i in
                    let joined = sessions[i] == sessions[i - 1]
                    Segment(from: CGPoint(x: x(i - 1), y: 10 * s), to: CGPoint(x: x(i), y: 10 * s))
                        .stroke(joined ? ink(sessions[i]) : Theme.hairline, style: StrokeStyle(lineWidth: joined ? 4 : 1.5, dash: joined ? [] : [4, 4]))
                }
                ForEach(offsets.indices, id: \.self) { i in
                    Circle().fill(ink(sessions[i])).frame(width: 13 * s, height: 13 * s).position(x: x(i), y: 10 * s)
                }
            }
        }
        .frame(height: 20 * s)
        .frame(maxWidth: 620 * s)
        .accessibilityHidden(true)
    }

    private func row(_ title: String, _ values: [String], tint: @escaping (Int) -> Color) -> some View {
        Group {
            GridRow { FigureNote(title).frame(maxWidth: .infinity, alignment: .leading).gridCellColumns(9).padding(.top, 3) }
            GridRow {
                ForEach(values.indices, id: \.self) { i in
                    let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
                    Text(values[i])
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                        .fontWidth(.condensed)
                        .foregroundStyle(tint(i))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, minHeight: 24 * scale.figureScale)
                        .background(tint(i).opacity(0.1), in: shape)
                }
            }
        }
    }

    private func note(_ sketch: SessionSketch) -> String {
        let count = sketch.sessions.last!
        if count == 9 { return lang.t("No distance fits in the limit: every order opens a session. **9 sessions.**", "Nenhuma distância cabe no limite: cada pedido abre uma sessão. **9 sessões.**") }
        if count == 1 { return lang.t("Every distance fits in the limit. Only the first order opens a session, because its `lag` is `NULL`. **1 session.**", "Todas as distâncias cabem no limite. Só o primeiro pedido abre sessão, porque o `lag` dele é `NULL`. **1 sessão.**") }
        return lang.t("The sum goes up only where the flag is 1, and stays the same inside the session. **3 sessions**, with 3, 5 and 1 orders.", "A soma só sobe onde a bandeira é 1, e fica parada dentro da sessão. **3 sessões**, com 3, 5 e 1 pedidos.")
    }
}
