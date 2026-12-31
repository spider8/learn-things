import LearnCore
import Observation
import SwiftUI

/// Walks through the steps of a run: the Pocket Network and the full path play the same way.
@MainActor
@Observable
final class StepPlayer {
    enum Speed: Double, CaseIterable, Identifiable {
        case slow = 0.5, normal = 1, fast = 2, faster = 4

        var id: Double { rawValue }
        func label(language: AppLanguage) -> String {
            rawValue == 0.5 ? language.t("0.5×", "0,5×") : "\(Int(rawValue))×"
        }
    }

    /// Duration of one step during playback, in seconds, at 1× speed.
    static let stepDuration = 0.8

    /// How many steps the run on screen has; zero while there is none.
    private(set) var count = 0
    private(set) var step = 0
    private(set) var playing = false
    var speed = Speed.normal
    /// Called when the step changes, by hand or by playing.
    @ObservationIgnored var moved: () -> Void = {}
    @ObservationIgnored private var task: Task<Void, Never>?

    var atEnd: Bool { step >= count - 1 }

    /// Duration of one step at the chosen speed, in seconds.
    var interval: Double { Self.stepDuration / speed.rawValue }

    /// A new run: back to the first step.
    func restart(count: Int) {
        stop()
        self.count = count
        step = 0
    }

    func go(_ target: Int) {
        guard count > 0 else { return }
        step = min(max(target, 0), count - 1)
        moved()
    }

    func toggle() {
        if playing {
            stop()
            return
        }
        guard count > 0 else { return }
        if atEnd { go(0) }
        playing = true
        task = Task { [weak self] in
            while let self, self.playing, !self.atEnd {
                try? await Task.sleep(for: .seconds(self.interval))
                guard !Task.isCancelled, self.playing else { return }
                self.go(self.step + 1)
            }
            self?.playing = false
        }
    }

    func stop() {
        playing = false
        task?.cancel()
        task = nil
    }
}
