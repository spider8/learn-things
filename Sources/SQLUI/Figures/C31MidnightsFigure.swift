import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The range stays put on the ruler, and the midnights move with the time zone.
struct MidnightsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var zone = Midnights.Zone.saoPaulo
    @State private var start = Double(Midnights.order)
    @State private var minutes = Midnights.span
    @State private var width: CGFloat = 520

    /// From 11/8 at 12h UTC to 11/11 at 0h UTC.
    private static let window = 720..<4_320

    var body: some View {
        let now = Midnights(start: Int((start / 5).rounded()) * 5, minutes: minutes, zone: zone)
        VStack(spacing: 14) {
            PickerRow {
                NamedPicker(label: lang.t("Time zone", "Fuso"), selection: $zone, options: [(.saoPaulo, lang.t("Brasilia", "Brasília")), (.utc, "UTC"), (.tokyo, lang.t("Tokyo", "Tóquio"))])
                NamedPicker(label: lang.t("Paid after", "Pago depois de"), selection: $minutes, options: [(130, "2 h 10"), (1_440, "24 h"), (2_000, "33 h 20")])
            }
            ruler(now)
            Slider(value: $start, in: 730...2_300).labelsHidden().figureControls().frame(maxWidth: 420)
                .spoken(lang.t("When the order was placed", "Quando o pedido foi feito"), moment(now, now.start)) { start = min(max(start + ($0 ? 30 : -30), 730), 2_300) }
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 7) {
                answer(lang.t("midnights crossed", "meias-noites no caminho"), [("PostgreSQL", "b::date - a::date"), ("SQL Server", "DATEDIFF(day, a, b)"), ("MySQL", "DATEDIFF(b, a)")], "\(now.crossed)", AccessInk.now)
                answer(lang.t("full days of 24 h", "dias inteiros de 24 h"), [("MySQL", "TIMESTAMPDIFF(DAY, a, b)")], "\(now.whole)", TokenPalette.identifier)
                answer(lang.t("time that passed", "tempo que passou"), [("PostgreSQL", "b - a")], now.interval, Theme.pass)
            }
            FigureNote(note(now), color: Theme.text, reserving: notes, lines: .center).frame(maxWidth: 560)
        }
    }

    private func answer(_ name: String, _ forms: [(String, String)], _ value: String, _ tint: Color) -> some View {
        GridRow(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                FigureNote(name, color: Theme.text)
                Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 8, verticalSpacing: 1) {
                    ForEach(forms, id: \.0) { form in
                        GridRow {
                            FigureNote(form.0).fixedSize()
                            FigureSQL(form.1, size: 11).fixedSize()
                        }
                    }
                }
            }
            Text(verbatim: value)
                .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                .foregroundStyle(tint)
                .contentTransition(.numericText())
                .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    private func moment(_ now: Midnights, _ minute: Int) -> String {
        let wall = now.wall(minute)
        return lang.t("Nov \(wall.day), \(wall.clock)", "\(wall.day)/11 \(wall.clock)")
    }

    private func ruler(_ now: Midnights) -> some View {
        let k = scale.figureScale, line = 62 * k
        func x(_ minute: Int) -> CGFloat { width * CGFloat(minute - Self.window.lowerBound) / CGFloat(Self.window.count) }
        let from = x(now.start), to = max(x(now.end), from + 5)
        return ZStack(alignment: .topLeading) {
            Color.clear.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            ForEach(Array(now.midnights(in: Self.window).enumerated()), id: \.offset) { _, midnight in
                let on = midnight > now.start && midnight <= now.end
                Rectangle().fill(on ? AccessInk.now : Theme.tertiary).framed(CGRect(x: x(midnight) - 0.75, y: 24 * k, width: on ? 2.5 : 1.5, height: line - 10 * k))
                Text(verbatim: lang.t("Nov \(now.wall(midnight).day)", "\(now.wall(midnight).day)/11"))
                    .font(.system(size: max(11 * k, Theme.minimumSize), weight: .semibold)).foregroundStyle(on ? AccessInk.now : Theme.secondary)
                    .fixedSize().position(x: min(max(x(midnight), 20 * k), width - 20 * k), y: line + 24 * k)
            }
            Rectangle().fill(Theme.hairline).framed(CGRect(x: 0, y: line, width: width, height: 1.5))
            Capsule().fill(Theme.pass.opacity(0.75)).framed(CGRect(x: from, y: line - 7 * k, width: to - from, height: 14 * k))
            Text(verbatim: "\(moment(now, now.start)) → \(moment(now, now.end))")
                .font(.system(size: max(11.5 * k, Theme.minimumSize), weight: .semibold).monospacedDigit()).foregroundStyle(Theme.text)
                .fixedSize().position(x: min(max((from + to) / 2, 105 * k), width - 105 * k), y: 9 * k)
        }
        .frame(height: line + 36 * k)
        .frame(maxWidth: 600)
        .animation(still ? nil : .smooth(duration: 0.4), value: zone)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("From \(moment(now, now.start)) to \(moment(now, now.end))", "De \(moment(now, now.start)) a \(moment(now, now.end))"))
    }

    private var notes: [String] {
        [(130, Midnights.Zone.saoPaulo), (130, .utc), (1_440, .utc), (2_000, .utc)].map { note(Midnights(minutes: $0.0, zone: $0.1)) }
    }

    private func note(_ now: Midnights) -> String {
        switch now.crossed - now.whole {
        case 0 where now.whole == 0: return lang.t("The two moments fall on the same day of this time zone. Change the zone: the bar doesn't move, but midnight does.",
                                                    "Os dois instantes caem no mesmo dia deste fuso. Troque o fuso: a barra não anda, mas a meia-noite sim.")
        case 0: return lang.t("Here the two counts agree. Move the order and they may disagree again.", "Aqui as duas contas concordam. Arraste o pedido, e elas podem voltar a discordar.")
        default: return now.whole == 0 ? lang.t("A little over two hours, and **one day of difference**: there is a midnight in the middle.", "Pouco mais de duas horas, e **um dia de diferença**: há uma meia-noite no meio.")
            : lang.t("One full day and one more midnight: `DATEDIFF` says \(now.crossed), `TIMESTAMPDIFF` says \(now.whole).", "Um dia inteiro e uma meia-noite a mais: `DATEDIFF` diz \(now.crossed), `TIMESTAMPDIFF` diz \(now.whole).")
        }
    }
}
