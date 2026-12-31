import LearnCore
import SwiftUI

/// A stop in the course (a reading, an exercise or a piece), in sidebar order.
public struct CourseStep: Equatable, Sendable {
    /// As in `-route`: "chapter:c20", "exercise:variaveis1".
    public let key: String
    public let title: String

    public init(key: String, title: String) {
        self.key = key
        self.title = title
    }
}

/// What comes before and after the open screen. The toolbar arrows and the menu's ⌘[ and ⌘] items
/// read from here, so both lead to the same place and neither skips a reading.
public struct CourseSteps: Equatable, Sendable {
    public enum Direction: Sendable {
        case previous, next
    }

    public let previous: CourseStep?
    public let next: CourseStep?

    /// `nil` on a screen off the path, such as the Overview and the labs.
    public init?(_ path: [CourseStep], at key: String?) {
        guard let key, let i = path.firstIndex(where: { $0.key == key }) else { return nil }
        previous = i > 0 ? path[i - 1] : nil
        next = i + 1 < path.count ? path[i + 1] : nil
    }

    public subscript(_ direction: Direction) -> CourseStep? {
        direction == .previous ? previous : next
    }
}

/// The previous and next arrows next to Back, the same in every course.
public struct StepToolbar: ToolbarContent {
    private let steps: CourseSteps?
    /// The neighbors at the time of the click. The toolbar is slow to swap the button, and a click
    /// right after changing screens still lands on the previous screen's one.
    private let now: () -> CourseSteps?
    private let language: AppLanguage
    private let open: (String) -> Void

    public init(_ steps: @autoclosure @escaping () -> CourseSteps?, language: AppLanguage, open: @escaping (String) -> Void) {
        self.steps = steps()
        now = steps
        self.language = language
        self.open = open
    }

    public var body: some ToolbarContent {
        if let steps {
            ToolbarItemGroup(placement: .navigation) {
                button(.previous, steps, language.t("Previous", "Anterior"), symbol: "chevron.up", keys: "⌘[",
                       none: language.t("This is the first one", "Este é o primeiro"))
                button(.next, steps, language.t("Next", "Próximo"), symbol: "chevron.down", keys: "⌘]",
                       none: language.t("This is the last one", "Este é o último"))
            }
        }
    }

    /// No shortcut: it belongs only to the two menu items, which are never swapped.
    private func button(_ direction: CourseSteps.Direction, _ steps: CourseSteps, _ name: String, symbol: String, keys: String, none: String) -> some View {
        let step = steps[direction]
        let help = step.map { "\(name): \($0.title) (\(keys))" } ?? none
        return Button { if let step = now()?[direction] { open(step.key) } } label: { Label(name, systemImage: symbol) }
            .disabled(step == nil)
            .help(help)
            .accessibilityLabel(name)
            // The toolbar keeps the button's label and tooltip until the `id` changes.
            .id("\(symbol)-\(help)")
    }
}
