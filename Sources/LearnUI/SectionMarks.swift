import LearnCore
import SwiftUI

/// As seções marcadas da tela aberta, e como marcar outra. O app as põe em volta do curso (os
/// marcadores são dele, em `notes.json`); o leitor só desenha o botão no título.
public struct SectionMarks {
    public let marked: Set<String>
    public let toggle: @MainActor (String) -> Void

    public init(marked: Set<String>, toggle: @escaping @MainActor (String) -> Void) {
        self.marked = marked
        self.toggle = toggle
    }
}

public extension EnvironmentValues {
    /// `nil` fora de uma tela de curso: os títulos não ganham botão.
    @Entry var sectionMarks: SectionMarks? = nil
    /// A âncora de cada título do Markdown aberto (`CourseSection.anchors`), posta pelo capítulo
    /// ou pela leitura. O `MarkdownText` de um enunciado não a tem, e os títulos dele ficam sem botão.
    @Entry var sectionAnchors: [String: String] = [:]
    /// Onde os títulos da leitura aberta anotam que passaram pelo topo da rolagem.
    @Entry var readingPlace: ReadingPlace?
    /// As rotas do curso aberto com marcador na tela ou numa seção, para a barra lateral.
    @Entry var bookmarkedRoutes: Set<String> = []
}

/// Em que seção da leitura o aluno está. Só o sumário do painel a observa: rolar não redesenha a
/// leitura.
@MainActor
@Observable
public final class ReadingPlace {
    private(set) var passed: Set<String> = []

    public init() {}

    /// O da leitura aberta, posto pelo `tracksReading`: o painel ao lado não recebe o ambiente dela.
    @MainActor
    @Observable
    final class Open {
        static let shared = Open()
        var place: ReadingPlace?
    }

    /// Na leitura aberta, o último de `headings` que passou pelo topo; nil no começo dela.
    public static func current(of headings: [String]) -> String? {
        Open.shared.place.flatMap { $0.heading(of: headings, in: headings) }
    }

    public func mark(_ heading: String, passed isPassed: Bool) {
        if isPassed { passed.insert(heading) } else { passed.remove(heading) }
    }

    /// O título de `translation` na posição do último de `headings` que passou; nil no começo da leitura.
    public func heading(of headings: [String], in translation: [String]) -> String? {
        guard let index = headings.lastIndex(where: passed.contains), translation.indices.contains(index) else { return nil }
        return translation[index]
    }
}

public extension View {
    /// O título de uma seção com o botão de marcá-la à direita: aparece ao passar o mouse, e
    /// fica sempre, cheio, com a seção marcada. Sem âncora ou fora de uma tela de curso, só o título.
    func sectionBookmark(_ anchor: String?) -> some View {
        modifier(SectionBookmark(anchor: anchor))
    }
}

private struct SectionBookmark: ViewModifier {
    @Environment(\.sectionMarks) private var marks
    @Environment(\.appLanguage) private var lang
    @State private var hovering = false
    let anchor: String?

    func body(content: Content) -> some View {
        if let anchor, let marks {
            let marked = marks.marked.contains(anchor)
            let name = marked ? lang.t("Remove Section Bookmark", "Tirar marcador da seção") : lang.t("Bookmark Section", "Marcar a seção")
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                // Invisível, o botão não existe para o VoiceOver: a ação fica no título.
                content.accessibilityAction(named: name) { marks.toggle(anchor) }
                Button { marks.toggle(anchor) } label: {
                    Image(systemName: marked ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(marked ? Color.accentColor : Theme.secondary)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .opacity(marked || hovering ? 1 : 0)
                .help(marked ? lang.t("Remove the section's bookmark", "Tirar o marcador da seção")
                             : lang.t("Bookmark this section", "Marcar esta seção"))
                .accessibilityLabel(name)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .contextMenu { Button(name) { marks.toggle(anchor) } }
            .onHover { hovering = $0 }
        } else {
            content
        }
    }
}

/// O marcador de uma linha da barra lateral de um curso: a tela ou uma seção dela tem marcador.
public struct SidebarBookmark: View {
    @Environment(\.bookmarkedRoutes) private var routes
    @Environment(\.appLanguage) private var lang
    let route: String

    public init(route: String) {
        self.route = route
    }

    public var body: some View {
        if routes.contains(route) {
            Image(systemName: "bookmark.fill")
                .font(.system(size: 10))
                .rowTint(Theme.secondary)
                .accessibilityLabel(lang.t("Bookmarked", "Com marcador"))
        }
    }
}
