import LearnCore
import SwiftUI

/// Uma parada do curso (uma leitura, um exercício ou uma peça), na ordem da barra lateral.
public struct CourseStep: Equatable, Sendable {
    /// Como em `-route`: "chapter:c20", "exercise:variaveis1".
    public let key: String
    public let title: String

    public init(key: String, title: String) {
        self.key = key
        self.title = title
    }
}

/// O que vem antes e depois da tela aberta. As setas da barra e os itens ⌘[ e ⌘] do menu leem daqui,
/// para os dois levarem ao mesmo lugar e nenhum pular uma leitura.
public struct CourseSteps: Equatable, Sendable {
    public let previous: CourseStep?
    public let next: CourseStep?

    /// `nil` numa tela fora do caminho, como a Visão geral e os laboratórios.
    public init?(_ path: [CourseStep], at key: String?) {
        guard let key, let i = path.firstIndex(where: { $0.key == key }) else { return nil }
        previous = i > 0 ? path[i - 1] : nil
        next = i + 1 < path.count ? path[i + 1] : nil
    }

    /// Os dois itens que fecham o menu da tela.
    @MainActor
    public static func menuItems(_ steps: CourseSteps?, _ lang: AppLanguage, open: @escaping @MainActor (String) -> Void) -> [MenuContent.Item] {
        [
            .init(lang.t("Previous", "Anterior"), shortcut: .previous, enabled: steps?.previous != nil, startsGroup: true) {
                if let key = steps?.previous?.key { open(key) }
            },
            .init(lang.t("Next", "Próximo"), shortcut: .next, enabled: steps?.next != nil) {
                if let key = steps?.next?.key { open(key) }
            },
        ]
    }

    /// O menu enquanto uma leitura está aberta. Sem um item ⌘↩, o atalho continua do código do capítulo.
    @MainActor
    public static func chapterMenu(_ steps: CourseSteps?, _ lang: AppLanguage, open: @escaping @MainActor (String) -> Void) -> MenuContent {
        MenuContent(title: lang.t("Chapter", "Capítulo"), items: menuItems(steps, lang, open: open))
    }
}

/// As setas de anterior e próximo ao lado do Voltar, iguais em todos os cursos.
public struct StepToolbar: ToolbarContent {
    private let steps: CourseSteps?
    private let language: AppLanguage
    private let open: (String) -> Void

    public init(_ steps: CourseSteps?, language: AppLanguage, open: @escaping (String) -> Void) {
        self.steps = steps
        self.language = language
        self.open = open
    }

    public var body: some ToolbarContent {
        if let steps {
            ToolbarItemGroup(placement: .navigation) {
                button(steps.previous, language.t("Previous", "Anterior"), symbol: "chevron.up", keys: "⌘[", shortcut: .previous,
                       none: language.t("This is the first one", "Este é o primeiro"))
                button(steps.next, language.t("Next", "Próximo"), symbol: "chevron.down", keys: "⌘]", shortcut: .next,
                       none: language.t("This is the last one", "Este é o último"))
            }
        }
    }

    private func button(_ step: CourseStep?, _ name: String, symbol: String, keys: String, shortcut: KeyboardShortcut, none: String) -> some View {
        let help = step.map { "\(name): \($0.title) (\(keys))" } ?? none
        return Button { if let step { open(step.key) } } label: { Label(name, systemImage: symbol) }
            // O atalho no próprio botão, e não só no menu: a janela procura nela antes de procurar na
            // barra de menus, que com o app em segundo plano fica com os itens da tela anterior.
            .keyboardShortcut(shortcut)
            .disabled(step == nil)
            .help(help)
            .accessibilityLabel(name)
            // A barra guarda o rótulo e a dica do botão até o `id` mudar.
            .id("\(symbol)-\(help)")
    }
}
