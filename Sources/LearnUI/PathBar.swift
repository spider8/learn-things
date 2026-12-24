import LearnCore
import SwiftUI

/// O caminho na barra de ferramentas, igual em todos os cursos: a seção, o título da tela e, nas
/// leituras, a posição. Sem espaço, sai o contador, depois a seção, e só então o título encurta
/// (`PathFit`), para os botões da tela não irem para o menu de sobra (»).
public struct PathBar: View {
    @Environment(\.appLanguage) private var language
    private let section: String?
    private let shortSection: String?
    private let title: String
    private let counter: String?
    private let limit: CGFloat
    private let key: String

    /// - Parameters:
    ///   - shortSection: vai antes do título quando a seção não cabe ("Pilha", "HTTP").
    ///   - limit: a largura que os botões da tela deixam para o caminho.
    ///   - key: a rota. A barra só mede de novo um item com outra identidade.
    public init(section: String?, shortSection: String? = nil, title: String, counter: String? = nil, limit: CGFloat, key: String) {
        self.section = section
        self.shortSection = shortSection
        self.title = title
        self.counter = counter
        self.limit = (limit / 20).rounded(.down) * 20
        self.key = key
    }

    public var body: some View {
        let fit = PathFit(sections: [section].compactMap { $0 }, title: title, counter: counter, limit: limit)
        let shown = fit == .titleOnly ? [shortSection, title].compactMap { $0 }.joined(separator: " · ") : title
        CappedWidth(limit: limit) {
            HStack(spacing: 6) {
                if fit != .titleOnly, let section {
                    Text(section).foregroundStyle(Theme.secondary)
                    Image(systemName: "chevron.compact.right").foregroundStyle(Theme.tertiary).accessibilityHidden(true)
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
        .help([section, title].compactMap { $0 }.joined(separator: " › "))
        .id("\(Int(limit))-\(key)-\(language.rawValue)-\(title)")
    }
}
