import LearnCore
import LearnUI
import SwiftUI

/// The Playground's Run, which turns into Stop while the program runs.
package struct RunButton: View {
    @Environment(\.appLanguage) private var lang
    let running: Bool
    let stopped: Bool
    let disabled: Bool
    /// What is missing to run: the tooltip says that instead of what the button does.
    let missing: String?
    let help: String
    let run: () -> Void
    let stop: () -> Void

    package init(running: Bool, stopped: Bool, disabled: Bool, missing: String?, help: String, run: @escaping () -> Void, stop: @escaping () -> Void) {
        self.running = running
        self.stopped = stopped
        self.disabled = disabled
        self.missing = missing
        self.help = help
        self.run = run
        self.stop = stop
    }

    package var body: some View {
        let title = running ? lang.t("Stop", "Parar") : lang.t("Run", "Executar")
        Button(action: running ? stop : run) {
            HStack(spacing: 6) {
                Label(title, systemImage: running ? "stop.fill" : "play.fill").labelStyle(.titleAndIcon)
                KeyHint(keys: running ? "⌘." : "⌘↩")
            }
        }
        .buttonStyle(.glassProminent)
        .tint(running ? Theme.fail : Theme.accent)
        .disabled(disabled)
        .accessibilityLabel(title)
        .help(running ? lang.t("Stop the program (⌘.)", "Parar o programa (⌘.)") : missing ?? help + " (⌘↩)")
        .id(missing)
        .onChange(of: stopped) { _, stopped in
            if stopped { AccessibilityNotification.Announcement(lang.t("Stopped.", "Parado.")).post() }
        }
    }
}

/// The output of a run stopped before the program started, during compilation.
package struct StoppedBeforeRunning: View {
    @Environment(\.appLanguage) private var lang

    package init() {}

    package var body: some View {
        EmptyState(symbol: "stop.circle", title: lang.t("You stopped the run", "Você parou a execução"),
                   text: lang.t("The program had not started yet. Use Run (⌘↩) to try again.",
                                "O programa ainda não tinha começado. Use Executar (⌘↩) para tentar de novo."))
    }
}
