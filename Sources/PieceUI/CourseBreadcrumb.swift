import LearnUI
import SwiftUI

/// O caminho na barra: a seção e o título da tela. Numa janela estreita sai o contador, depois a
/// seção, e só então o título encurta (`PathFit`), para os botões da tela não irem para o menu de
/// sobra (»).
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
        let limit = max(120, width - screen.reserved)
        let fit = PathFit(sections: [section], title: title, counter: counter, limit: limit)
        let shown = fit == .titleOnly ? [shortSection, title].compactMap { $0 }.joined(separator: " · ") : title
        CappedWidth(limit: limit) {
            HStack(spacing: 6) {
                if fit != .titleOnly {
                    Text(section).foregroundStyle(Theme.secondary)
                    Image(systemName: "chevron.compact.right").foregroundStyle(Theme.tertiary)
                }
                Text(shown).fontWeight(.semibold).truncationMode(.tail).layoutPriority(1)
                if fit == .whole, let counter {
                    Text(counter)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                        .padding(.leading, 4)
                        .fixedSize()
                }
            }
            .font(.body)
            .lineLimit(1)
            .padding(.horizontal, 6)
        }
        .help("\(section) › \(title)")
        .id("\(Int(limit))-\(key)-\(title)")
    }
}

extension View {
    /// A largura para o `CourseBreadcrumb`, em degraus de 20 pt: a barra mede de novo a cada troca.
    package func measuresBreadcrumb(_ width: Binding<CGFloat>) -> some View {
        onGeometryChange(for: CGFloat.self) { ($0.size.width / 20).rounded(.down) * 20 } action: { width.wrappedValue = $0 }
    }
}
