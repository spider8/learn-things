import LearnCore
import SwiftUI

/// O que a tela aberta põe na barra depois do caminho. Ele fica com a largura que estes botões deixam.
public enum ScreenButton {
    /// Um grupo de ícones: Restaurar, Mostrar a solução e Abrir no Rascunho, ou Marcar como lido.
    case icons(Int)
    /// Um botão com símbolo, nome e atalho, como o Testar.
    case named(String, keys: String = "⌘↩")

    /// Medida na barra, com o espaço antes dele.
    var width: CGFloat {
        switch self {
        case .icons(let count): CGFloat(count) * 36 + 16
        case .named(let title, let keys):
            PathFit.width(title, .systemFont(ofSize: NSFont.preferredFont(forTextStyle: .body).pointSize, weight: .medium))
                + PathFit.width(keys, .preferredFont(forTextStyle: .subheadline)) + 70
        }
    }
}

/// O caminho na barra de ferramentas, igual em todos os cursos: a seção, o título da tela e, nas
/// leituras, a posição. Quem cede lugar é ele: sai o contador, depois a seção, o título encurta (`PathFit`) e, onde nem
/// umas letras cabem, ele some. A tela traz o mesmo título, e o menu de sobra (») levaria os botões do exercício.
public struct PathBar: View {
    @Environment(\.appLanguage) private var language
    private let section: String?
    private let shortSection: String?
    private let title: String
    private let counter: String?
    private let limit: CGFloat
    private let key: String
    /// Menos que isto não mostra nem o começo de uma palavra.
    private static let least: CGFloat = 60

    /// - Parameters:
    ///   - shortSection: vai antes do título quando a seção não cabe ("Pilha", "HTTP").
    ///   - width: a largura que veio em `CoursePart.path`.
    ///   - buttons: o que a tela põe na barra. A conta é só aqui: com um teto por curso, um título comprido
    ///     mandava os botões para o ».
    ///   - key: a rota. A barra só mede de novo um item com outra identidade.
    public init(section: String?, shortSection: String? = nil, title: String, counter: String? = nil, width: CGFloat, beside buttons: [ScreenButton] = [], key: String) {
        self.section = section
        self.shortSection = shortSection
        self.title = title
        self.counter = counter
        limit = min(600, buttons.reduce(width) { $0 - $1.width })
        self.key = key
    }

    public var body: some View {
        if limit >= Self.least {
            path
                .help([section, title].compactMap { $0 }.joined(separator: " › "))
                .id("\(Int(limit))-\(key)-\(language.rawValue)-\(title)")
        }
    }

    private var path: some View {
        let fit = PathFit(sections: [section].compactMap { $0 }, title: title, counter: counter, limit: limit)
        let shown = fit == .titleOnly ? [shortSection, title].compactMap { $0 }.joined(separator: " · ") : title
        return CappedWidth(limit: limit) {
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
    }
}
