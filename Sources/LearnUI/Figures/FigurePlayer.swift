import LearnCore
import SwiftUI

/// The transport of a figure that moves in steps: play, restart, back, forward and the scrubber.
package struct FigurePlayer: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Binding var step: Int
    let count: Int
    let pace: Duration
    @State private var playing = false

    /// - pace: how long each step stays on screen during playback.
    package init(step: Binding<Int>, count: Int, pace: Duration = .milliseconds(1500)) {
        _step = step
        self.count = count
        self.pace = pace
    }

    package var body: some View {
        HStack(spacing: 10) {
            // In a checkpoint's panel the label doesn't fit, and the button shows only the symbol.
            // The choice is the button's alone, which always measures the same. A `ControlGroup`
            // grows one point after it is created: with it inside both options, at one exact width
            // one fit at birth and stopped fitting once settled, and the two took turns until the
            // app crashed.
            ViewThatFits(in: .horizontal) {
                play(titled: true)
                play(titled: false)
            }
            .layoutPriority(1)
            ControlGroup {
                jump(lang.t("Back to start", "Voltar ao início"), "backward.end.fill", to: 0)
                jump(lang.t("Previous step", "Passo anterior"), "backward.frame.fill", to: step - 1)
                jump(lang.t("Next step", "Próximo passo"), "forward.frame.fill", to: step + 1)
            }
            .fixedSize()
            Slider(value: Binding(get: { Double(step) }, set: { go(Int($0.rounded())) }), in: 0...Double(max(1, count - 1)), step: 1)
                .labelsHidden()
                .frame(minWidth: 60, idealWidth: 80, maxWidth: 260)
                .accessibilityLabel(lang.t("Step", "Passo"))
                .accessibilityValue(lang.t("\(step + 1) of \(count)", "\(step + 1) de \(count)"))
            Text("\(step + 1)/\(count)")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(Theme.secondary)
                .fixedSize()
        }
        .figureControls()
        .task(id: playing) {
            guard playing else { return }
            if step >= count - 1 { step = 0 }
            while playing, !Task.isCancelled {
                try? await Task.sleep(for: pace)
                guard playing, !Task.isCancelled else { return }
                if step < count - 1 { step += 1 }
                if step >= count - 1 { playing = false }
            }
        }
        .onChange(of: count) { playing = false }
    }

    private func play(titled: Bool) -> some View {
        Button { playing.toggle() } label: {
            // The two labels take the same place: the button doesn't change width when tapped.
            ZStack {
                label(lang.t("Pause", "Pausar"), "pause.fill", titled).opacity(playing ? 1 : 0)
                label(lang.t("Play", "Reproduzir"), "play.fill", titled).opacity(playing ? 0 : 1)
            }
            .fixedSize()
        }
        .help(playing ? lang.t("Pause", "Pausar") : lang.t("Play", "Reproduzir"))
        .accessibilityLabel(playing ? lang.t("Pause", "Pausar") : lang.t("Play", "Reproduzir"))
    }

    @ViewBuilder private func label(_ title: String, _ symbol: String, _ titled: Bool) -> some View {
        if titled { Label(title, systemImage: symbol) } else { Image(systemName: symbol) }
    }

    private func jump(_ title: String, _ symbol: String, to target: Int) -> some View {
        Button { go(target) } label: { Image(systemName: symbol) }
            .help(title)
            .accessibilityLabel(title)
            .disabled(!(0..<count).contains(target) || target == step)
    }

    private func go(_ target: Int) {
        playing = false
        step = min(max(target, 0), count - 1)
    }
}

extension EnvironmentValues {
    /// The step where figures stop in a test screenshot; in the app it is always `nil`.
    @Entry package var figureStep: Int?
    /// The option each picker in the figure opens at, counting from 0. Only tests and screenshots use it.
    @Entry package var figureChoice: Int?
    /// The figure fills the height it is given, with the extra space between the drawing and the note.
    @Entry package var figureFills = false
}

/// A figure that tells a process in steps: the step's drawing, what it shows and the transport.
/// Changing the figure's example calls for an `.id(exemplo)`, which restarts from the first step.
package struct FigureSteps<Drawing: View>: View {
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.figureStep) private var photographed
    @Environment(\.figureFills) private var fills
    @State private var step: Int
    let notes: [String]
    let tallest: [Int]
    let pace: Duration
    let drawing: (Int) -> Drawing

    /// - notes: one per step, in Markdown; the height of the tallest is reserved, and the buttons
    ///   don't move down.
    /// - tallest: the steps with the tallest drawing, if the height changes: their space is reserved too.
    package init(notes: [String], tallest: [Int] = [], start: Int = 0, pace: Duration = .milliseconds(1500), @ViewBuilder drawing: @escaping (Int) -> Drawing) {
        self.notes = notes
        self.tallest = tallest
        self.pace = pace
        self.drawing = drawing
        _step = State(initialValue: start)
    }

    private var current: Int { min(photographed ?? step, notes.count - 1) }

    package var body: some View {
        VStack(spacing: 14) {
            ZStack(alignment: .top) {
                ForEach(tallest, id: \.self) { drawing($0).hidden().accessibilityHidden(true) }
                drawing(current)
            }
            .frame(maxHeight: fills ? .infinity : nil, alignment: .top)
            .animation(still ? nil : .smooth(duration: 0.45), value: step)
            .environment(\.figureNote, notes[current])
            FigureNote(notes[current], reserving: notes, lines: .center)
                .frame(maxWidth: 560)
                .accessibilityAddTraits(.updatesFrequently)
            FigurePlayer(step: Binding(get: { current }, set: { step = $0 }), count: notes.count, pace: pace)
        }
    }
}

/// An exchange of messages that plays back: each step sends the next message and says what it changes.
package struct LanePlayer: View {
    let lanes: [String]
    let events: [LaneEvent]
    let notes: [String]
    let stops: [Int]

    /// - notes: one per step.
    /// - stops: the index of the last event visible at each step. Without it, one per step.
    package init(lanes: [String], events: [LaneEvent], notes: [String], stops: [Int]? = nil) {
        self.lanes = lanes
        self.events = events
        self.notes = notes
        self.stops = stops ?? Array(events.indices)
        assert(self.stops.count == notes.count, "uma nota por passo")
    }

    package var body: some View {
        FigureSteps(notes: notes) { step in
            LaneDiagram(lanes: lanes, events: events, reached: stops[step])
        }
    }
}
