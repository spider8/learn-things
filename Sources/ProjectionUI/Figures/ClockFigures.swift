import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum ClockFigures: String, FigureGroup {
    case frameOrClock = "frame-or-clock"

    var body: some View {
        switch self {
        case .frameOrClock: FrameOrClockFigure()
        }
    }
}

/// Three ways to make a point move 120 per second, and where each one puts it after `frames` frames.
nonisolated enum MotionRule: CaseIterable, Hashable {
    case perFrame, timesDelta, fromClock

    func position(frames: Int, rate: Int) -> Double {
        switch self {
        case .perFrame: 2 * Double(frames)
        case .timesDelta: Double(frames) * 120 / Double(rate)
        case .fromClock: 120 * Double(frames) / Double(rate)
        }
    }

    /// How many positions someone had to keep to be able to get back to the start.
    func stored(frames: Int) -> Int { self == .fromClock ? 0 : frames }
}

/// The same second on two screens. The top one draws 60 frames, and the other, however many the
/// learner chooses.
private struct FrameOrClockFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureAccent) private var accent
    @State private var rule = MotionRule.perFrame
    @State private var rate = 120
    /// The instant, in thirtieths of a second.
    @State private var tick = 15

    private var rates: [Int] { [60, rate] }
    private func frames(_ rate: Int) -> Int { tick * rate / 30 }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Rule", "Regra"), selection: $rule, options: [
                (.perFrame, lang.t("+ 2 per frame", "+ 2 por quadro")), (.timesDelta, "+ 120 × dt"), (.fromClock, "120 × t"),
            ])
            FigurePicker(label: lang.t("Second display", "Segunda tela"), selection: $rate, options: [30, 60, 120].map { ($0, lang.t("second display: \($0) frames/s", "segunda tela: \($0) quadros/s")) })
            FigureScene(420, 230, label: spoken, draw: draw)
            LiveCode([code(rule)], reserving: [[code(.timesDelta)]])
            FigureNote(note(rule, rate), reserving: MotionRule.allCases.flatMap { rule in [30, 60, 120].map { note(rule, $0) } }, lines: .center)
                .frame(maxWidth: 560)
            FigurePlayer(step: $tick, count: 31, pace: .milliseconds(100))
        }
    }

    private var spoken: String {
        rates.map { rate in
            let x = lang.number(rule.position(frames: frames(rate), rate: rate))
            return lang.t("\(rate) frames per second: x = \(x)", "\(rate) quadros por segundo: x = \(x)")
        }.joined(separator: ". ")
    }

    private func code(_ rule: MotionRule) -> String {
        switch rule {
        case .perFrame: lang.t("x = x + 2; // on every frame", "x = x + 2; // a cada quadro")
        case .timesDelta: lang.t("x = x + 120 * dt; // dt: how long the frame lasted", "x = x + 120 * dt; // dt: quanto o quadro durou")
        case .fromClock: lang.t("x = 120 * t; // t: the clock", "x = 120 * t; // t: o relógio")
        }
    }

    private func note(_ rule: MotionRule, _ rate: Int) -> String {
        switch rule {
        case .perFrame where rate == 60:
            lang.t("On two equal displays the flaw does not show. That is why it slips past whoever wrote it.",
                   "Em duas telas iguais o defeito não aparece. Por isso ele passa despercebido por quem escreveu.")
        case .perFrame:
            lang.t("Same code, same second: one display gets to 120 and the other to \(2 * rate).",
                   "O mesmo código, o mesmo segundo: uma tela chega a 120 e a outra a \(2 * rate).")
        case .timesDelta:
            lang.t("The step shrinks with the frame, and both cover 120 per second. Going back still takes every stored position.",
                   "O passo encolhe com o quadro, e as duas andam 120 por segundo. Voltar ainda exige cada posição guardada.")
        case .fromClock:
            lang.t("The position comes from the instant. Going back is asking for a smaller t, with nothing stored.",
                   "A posição sai do instante. Voltar é pedir um t menor, sem nada guardado.")
        }
    }

    private func draw(_ pen: FigurePen) {
        let left = 14.0, width = 392.0, unit = width / 240
        for (row, rate) in rates.enumerated() {
            let y = Double(row) * 100, drawn = frames(rate), x = rule.position(frames: drawn, rate: rate), ink = row == 0 ? TokenPalette.number : accent
            pen.text(lang.t("\(rate) frames per second", "\(rate) quadros por segundo"), CGPoint(x: left, y: y + 9), ink, anchor: .leading, strong: true)
            pen.text("x = " + lang.number(x, 1), CGPoint(x: left + width, y: y + 9), Theme.text, anchor: .trailing, strong: true)
            // The instants at which this screen draws: the ones already past are lit.
            for frame in 1...rate {
                let at = left + width * Double(frame) / Double(rate)
                pen.line([CGPoint(x: at, y: y + 22), CGPoint(x: at, y: y + 32)], frame <= drawn ? ink : Theme.tertiary.opacity(0.35), width: rate == 120 ? 1 : 1.4)
            }
            let track = y + 52
            pen.line([CGPoint(x: left, y: track), CGPoint(x: left + width, y: track)], Theme.tertiary, width: 1)
            for mark in stride(from: 0.0, through: 240, by: 60) {
                pen.line([CGPoint(x: left + mark * unit, y: track - 4), CGPoint(x: left + mark * unit, y: track + 4)], Theme.tertiary, width: 1)
                pen.text(lang.number(mark), CGPoint(x: left + mark * unit, y: track + 15), Theme.secondary)
            }
            let stored = rule.stored(frames: drawn)
            for frame in 0..<stored { pen.dot(CGPoint(x: left + rule.position(frames: frame, rate: rate) * unit, y: track), ink.opacity(0.55), radius: 1.6) }
            pen.dot(CGPoint(x: left + x * unit, y: track), ink, radius: 6)
            pen.text(lang.t("stored: \(stored)", "guardadas: \(stored)"), CGPoint(x: left + 200, y: y + 9), stored == 0 ? Theme.pass : Theme.secondary, anchor: .leading)
        }
        let now = left + width * Double(tick) / 30, ruler = 208.0
        for row in 0..<2 { pen.line([CGPoint(x: now, y: Double(row) * 100 + 18), CGPoint(x: now, y: Double(row) * 100 + 36)], Theme.text, width: 1.5) }
        pen.line([CGPoint(x: left, y: ruler), CGPoint(x: left + width, y: ruler)], Theme.secondary, width: 1)
        pen.line([CGPoint(x: left, y: ruler), CGPoint(x: now, y: ruler)], Theme.text, width: 2.5)
        pen.text("0 s", CGPoint(x: left, y: ruler + 14), Theme.secondary)
        pen.text("1 s", CGPoint(x: left + width, y: ruler + 14), Theme.secondary)
        pen.dot(CGPoint(x: now, y: ruler), Theme.text, radius: 4)
        if tick > 2, tick < 28 { pen.text("t = " + lang.number(Double(tick) / 30, 2) + " s", CGPoint(x: now, y: ruler + 14), Theme.text, strong: true) }
    }
}
