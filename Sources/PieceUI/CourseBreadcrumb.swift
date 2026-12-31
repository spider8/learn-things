import LearnCore
import LearnUI
import SwiftUI

/// The `PathBar` of the piece courses, which have the same buttons on every kind of screen.
package struct CourseBreadcrumb: View {
    package enum Screen {
        case checkpoint, reading, other
    }

    @Environment(\.appLanguage) private var language
    let section: String
    /// Goes before the title when the section doesn't fit ("Pilha", "HTTP").
    var shortSection: String?
    let title: String
    var counter: String?
    let screen: Screen
    /// That of `CoursePart.path`.
    let width: CGFloat
    /// The route: each screen measures the path again.
    let key: String

    package init(section: String, shortSection: String? = nil, title: String, counter: String? = nil,
                 screen: Screen, width: CGFloat, key: String) {
        self.section = section
        self.shortSection = shortSection
        self.title = title
        self.counter = counter
        self.screen = screen
        self.width = width
        self.key = key
    }

    package var body: some View {
        PathBar(section: section, shortSection: shortSection, title: title, counter: counter,
                width: width, beside: buttons, key: key)
    }

    private var buttons: [ScreenButton] {
        switch screen {
        case .checkpoint: [.icons(3), .named(language.t("Run Tests", "Testar"))]
        case .reading: [.icons(1)]
        case .other: []
        }
    }
}
