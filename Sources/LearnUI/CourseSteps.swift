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
    public enum Direction: Sendable {
        case previous, next
    }

    public let previous: CourseStep?
    public let next: CourseStep?

    /// `nil` numa tela fora do caminho, como a Visão geral e os laboratórios.
    public init?(_ path: [CourseStep], at key: String?) {
        guard let key, let i = path.firstIndex(where: { $0.key == key }) else { return nil }
        previous = i > 0 ? path[i - 1] : nil
        next = i + 1 < path.count ? path[i + 1] : nil
    }

    public subscript(_ direction: Direction) -> CourseStep? {
        direction == .previous ? previous : next
    }
}

/// As setas de anterior e próximo ao lado do Voltar, iguais em todos os cursos.
public struct StepToolbar: ToolbarContent {
    private let steps: CourseSteps?
    /// As vizinhas na hora do clique. A barra demora a trocar o botão, e o clique dado logo depois de
    /// mudar de tela ainda cai no da tela anterior.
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

    /// Sem o atalho: ele é só dos dois itens do menu, que nunca são trocados.
    private func button(_ direction: CourseSteps.Direction, _ steps: CourseSteps, _ name: String, symbol: String, keys: String, none: String) -> some View {
        let step = steps[direction]
        let help = step.map { "\(name): \($0.title) (\(keys))" } ?? none
        return Button { if let step = now()?[direction] { open(step.key) } } label: { Label(name, systemImage: symbol) }
            .disabled(step == nil)
            .help(help)
            .accessibilityLabel(name)
            // A barra guarda o rótulo e a dica do botão até o `id` mudar.
            .id("\(symbol)-\(help)")
    }
}
