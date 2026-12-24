import LearnUI
import SwiftUI

/// O `PathBar` dos cursos de peças, com a largura que os botões de cada tela deixam para ele.
package struct CourseBreadcrumb: View {
    /// O que divide a barra com o caminho.
    package enum Screen {
        case checkpoint, reading, other

        /// O que os botões da barra ocupam ao lado do caminho, com o Voltar e o Avançar do app.
        var reserved: CGFloat {
            switch self {
            case .checkpoint: 580
            case .reading: 330
            case .other: 280
            }
        }
    }

    let section: String
    /// Vai antes do título quando a seção não cabe ("Pilha", "HTTP").
    var shortSection: String?
    let title: String
    var counter: String?
    let screen: Screen
    /// A largura do detalhe, em degraus de 20 pt.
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
                limit: max(120, width - screen.reserved), key: key)
    }
}

extension View {
    /// A largura para o `CourseBreadcrumb`, em degraus de 20 pt: a barra mede de novo a cada troca.
    package func measuresBreadcrumb(_ width: Binding<CGFloat>) -> some View {
        onGeometryChange(for: CGFloat.self) { ($0.size.width / 20).rounded(.down) * 20 } action: { width.wrappedValue = $0 }
    }
}
