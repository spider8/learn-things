import SwiftUI

public extension View {
    /// Has VoiceOver say the result of a run when it arrives: whoever pressed Test is still in the
    /// editor or on the button, far from the panel. `run` counts the runs asked for, so that the
    /// same result twice in a row is said twice; what goes through `nil` in between doesn't need it.
    func announcesResult(_ text: String?, run: Int = 0) -> some View {
        onChange(of: SpokenResult(text: text, run: run)) { _, result in
            if let text = result.text { AccessibilityNotification.Announcement(text).post() }
        }
    }
}

private struct SpokenResult: Equatable {
    let text: String?
    let run: Int
}
