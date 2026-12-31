import LearnCore
import SwiftUI

public extension EnvironmentValues {
    /// The text scale chosen in View ▸ Make Text Bigger (⌘+). The app sets it once, at the root of
    /// the open course; in a course that doesn't scale text, it stays 1.
    @Entry var textScale: CGFloat = 1
    /// The chosen language, set once by the app at the window root.
    @Entry var appLanguage: AppLanguage = .en
}

/// UserDefaults keys of the settings that apply to every course, for `@AppStorage`. They are the
/// names from the standalone apps: changing one makes the learner lose what they chose.
public enum SettingsKey {
    /// `Double`, one of `TextScale.steps`.
    public static let textScale = "textScale"
    /// `Bool`, on by default: each course's right panel.
    public static let showInspector = "showInspector"
    public static let inspectorClosedForWidth = "inspectorClosedForWidth"
    /// `Double`: the width the learner gave the panel. The sidebar's is kept by macOS.
    public static let inspectorWidth = "inspectorWidth"
    /// `Bool`, off by default: Edit ▸ Vim Mode.
    public static let vimMode = "vimMode"
    /// `Bool`, on by default: with vim mode, the margin counts lines from the cursor.
    public static let relativeLineNumbers = "relativeLineNumbers"
}

/// The steps of View ▸ Make Text Bigger/Smaller, up to double the size.
public enum TextScale {
    public static let steps: [Double] = [0.85, 1, 1.15, 1.3, 1.5, 1.75, 2]

    public static func step(_ current: Double, by delta: Int) -> Double {
        let index = steps.firstIndex { $0 >= current - 0.001 } ?? 1
        return steps[min(max(index + delta, 0), steps.count - 1)]
    }
}
