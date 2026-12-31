import LearnCore
import LearnUI
import SwiftUI

/// The 2³² xids in a circle. The learner turns the current xid, and the row written long ago moves
/// from the past into the future.
struct XidCircleFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var age = 600.0
    @State private var frozen = false
    @State private var lets = false

    /// Everything in millions of xids.
    private static let turn = 4294.967296
    private static let half = turn / 2
    private static let stop = half - 3
    private static let marks: [(at: Double, tint: Color)] = [(200, Theme.warn), (1600, Theme.fail), (stop, Theme.fail)]
    private static let side: CGFloat = 242

    private var current: Double { lets ? age : min(age, Self.stop) }
    private var lost: Bool { !frozen && current > Self.half }

    var body: some View {
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 26) {
                    circle
                    readings.frame(width: 268 * scale.figureScale)
                }
                VStack(spacing: 14) {
                    circle
                    readings
                }
            }
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    FigureNote(lang.t("New transactions", "Transações novas")).fixedSize()
                    // No `step` on the slider, which would draw 43 tick marks; it's the value that
                    // moves in steps of 50 million.
                    Slider(value: Binding(get: { age }, set: { age = ($0 / 50).rounded() * 50 }), in: 0...(lets ? 2600 : 2150))
                        .labelsHidden()
                        .figureControls()
                        .frame(maxWidth: 260)
                        .spoken(lang.t("Age of the row", "Idade da linha"), millions(current)) { age = min(max(age + ($0 ? 50 : -50), 0), lets ? 2600 : 2150) }
                }
                FlowLayout(spacing: 14) {
                    FigureCheck(lang.t("`VACUUM FREEZE` on the row", "`VACUUM FREEZE` na linha"), isOn: $frozen)
                    FigureCheck(lang.t("without the stop at the end", "sem a parada do fim"), isOn: $lets)
                }
            }
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
        }
        .onChange(of: lets) { if !lets { age = min(age, 2150) } }
        .animation(still ? nil : .smooth(duration: 0.35), value: frozen)
    }

    // MARK: The circle

    private func angle(_ xids: Double) -> Angle { .degrees(xids / Self.turn * 360 - 90) }

    private var circle: some View {
        let s = scale.figureScale, side = Self.side * s, middle = CGPoint(x: side / 2, y: side / 2), radius = side / 2 - 38 * s
        func point(_ xids: Double, _ distance: CGFloat) -> CGPoint {
            CGPoint(x: middle.x + cos(angle(xids).radians) * distance, y: middle.y + sin(angle(xids).radians) * distance)
        }
        let now = angle(current), nowText = lang.t("now", "agora")
        // Lying down, the word is wider than tall: the distance changes with the angle, so it
        // doesn't touch the ring.
        let nowGap = 11 * s + abs(cos(now.radians)) * CGFloat(nowText.count) * 3.6 * s + abs(sin(now.radians)) * 7 * s
        return ZStack {
            // The half behind the current xid is past; the half ahead, future.
            Path { $0.addArc(center: middle, radius: radius, startAngle: now - .degrees(180), endAngle: now, clockwise: false) }
                .stroke(TokenPalette.identifier.opacity(0.75), style: StrokeStyle(lineWidth: 12 * s))
            Path { $0.addArc(center: middle, radius: radius, startAngle: now, endAngle: now + .degrees(180), clockwise: false) }
                .stroke(TokenPalette.number.opacity(0.4), style: StrokeStyle(lineWidth: 12 * s))
            label(lang.t("past", "passado"), TokenPalette.identifier).position(point(current - Self.half / 2, radius - 34 * s))
            label(lang.t("future", "futuro"), TokenPalette.number).position(point(current + Self.half / 2, radius - 34 * s))
            ForEach(Self.marks, id: \.at) { mark in
                Path { path in
                    path.move(to: point(mark.at, radius - 9 * s))
                    path.addLine(to: point(mark.at, radius + 9 * s))
                }
                .stroke(mark.tint, lineWidth: 2.5)
            }
            Path { path in
                path.move(to: middle)
                path.addLine(to: point(current, radius - 8 * s))
            }
            .stroke(Theme.text, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            Circle().fill(Theme.text).frame(width: 8 * s, height: 8 * s).position(middle)
            label(nowText, Theme.text).position(point(current, radius + nowGap))
            row.position(frozen ? CGPoint(x: middle.x, y: middle.y - 22 * s) : point(0, radius))
        }
        .frame(width: side, height: side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Circle of transaction ids. The row is \(millions(current)) behind.", "Círculo dos ids de transação. A linha está \(millions(current)) atrás."))
    }

    private var row: some View {
        let s = scale.figureScale, tint = frozen ? TokenPalette.type : lost ? Theme.fail : Theme.text
        return Image(systemName: frozen ? "snowflake" : lost ? "eye.slash" : "tablecells")
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold))
            .foregroundStyle(tint)
            .frame(width: 26 * s, height: 26 * s)
            .background(Theme.panel, in: .circle)
            .overlay(Circle().strokeBorder(tint, lineWidth: 1.6))
    }

    private func label(_ text: String, _ tint: Color) -> some View {
        Text(text).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(tint).fixedSize()
    }

    // MARK: As leituras

    private var readings: some View {
        VStack(alignment: .leading, spacing: 8) {
            reading(lang.t("age of the row", "idade da linha"), millions(current))
            reading(lang.t("at 1,000 per second", "a 1.000 por segundo"), days(current * 1000))
            reading(lang.t("at 10,000 per second", "a 10.000 por segundo"), days(current * 100))
            Divider()
            stage(200, lang.t("200 million: anti-wraparound `VACUUM`", "200 milhões: `VACUUM` anti-wraparound"), Theme.warn)
            stage(1600, lang.t("1.6 billion: failsafe", "1,6 bilhão: failsafe"), Theme.fail)
            stage(Self.stop, lang.t("3 million from the end: no more writes", "3 milhões antes do fim: não escreve mais"), Theme.fail)
        }
    }

    private func reading(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            FigureNote(name)
            Spacer(minLength: 8)
            FigureTitle(value).monospacedDigit().fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    private func stage(_ at: Double, _ text: String, _ tint: Color) -> some View {
        let on = !frozen && current >= at
        return HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: on ? "exclamationmark.circle.fill" : "circle").font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(on ? tint : Theme.tertiary)
            FigureNote(text, color: on ? Theme.text : Theme.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(on ? lang.t("reached", "chegou") : lang.t("not yet", "ainda não"))
    }

    private func millions(_ value: Double) -> String {
        value < 1000 ? lang.t("\(Int(value)) million", "\(Int(value)) milhões")
            : (value / 1000).formatted(.number.precision(.fractionLength(2)).locale(lang.locale)) + lang.t(" billion", value < 2000 ? " bilhão" : " bilhões")
    }

    private func days(_ seconds: Double) -> String {
        let days = seconds / 86_400
        return days < 1 ? (seconds / 3600).formatted(.number.precision(.fractionLength(0)).locale(lang.locale)) + " h"
            : days.formatted(.number.precision(.fractionLength(days < 10 ? 1 : 0)).locale(lang.locale)) + lang.t(" days", " dias")
    }

    private var note: String {
        if frozen { return notes[4] }
        if lost { return notes[3] }
        if current >= Self.stop { return notes[2] }
        return notes[current >= 200 ? 1 : 0]
    }

    private var notes: [String] {
        [
            lang.t("The row was written by the xid at the top of the circle. It is in the past half, so its creator counts as finished and the row is visible.",
                   "A linha foi gravada pelo xid do alto do círculo. Ela está na metade do passado, então quem a criou conta como terminado e a linha é visível."),
            lang.t("The row is still visible, but too old. The autovacuum comes to freeze it, even if it is turned off.",
                   "A linha continua visível, mas está velha demais. O autovacuum vem congelá-la, mesmo desligado."),
            lang.t("The server refuses to hand out another xid. Reads work, writes fail, and nobody loses a row.",
                   "O servidor se recusa a dar outro xid. Leituras funcionam, escritas falham, e ninguém perde uma linha."),
            lang.t("More than 2.1 billion behind, the row crossed into the future. For the server its creator has not started yet, and the row **is gone** from every query.",
                   "A mais de 2,1 bilhões de distância, a linha cruzou para o futuro. Para o servidor, quem a criou ainda não começou, e a linha **some** de todas as consultas."),
            lang.t("A frozen row leaves the circle: it is visible to everybody, and its `xmin` is no longer compared with anything.",
                   "Uma linha congelada sai do círculo: é visível para todos, e o `xmin` dela não é mais comparado com nada."),
        ]
    }
}
