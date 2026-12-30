import LearnCore
import LearnUI
import SwiftUI

/// O `PathBar` dos cursos de peças, que têm os mesmos botões em cada tipo de tela.
package struct CourseBreadcrumb: View {
    package enum Screen {
        case checkpoint, reading, other
    }

    @Environment(\.appLanguage) private var language
    let section: String
    /// Vai antes do título quando a seção não cabe ("Pilha", "HTTP").
    var shortSection: String?
    let title: String
    var counter: String?
    let screen: Screen
    /// A de `CoursePart.path`.
    let width: CGFloat
    /// A rota: cada tela mede o caminho de novo.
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
