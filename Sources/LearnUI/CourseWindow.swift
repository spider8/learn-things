import LearnCore
import SwiftUI

extension EnvironmentValues {
    /// O curso aberto na janela, para o que é igual em todos.
    @Entry var courseHost: (any CourseHost)?
}

/// O que cada curso, e as Boas-vindas, desenham na janela do app.
public enum CoursePart {
    case sidebar, screen, inspector
    /// O caminho da barra de ferramentas, com a largura que os botões da janela deixam para ele e os da tela.
    case path(width: CGFloat)
}

/// A janela do app: a barra lateral, a tela, o painel e a barra de ferramentas. É uma só, e trocar de curso troca o
/// conteúdo das colunas. Com um split view por curso, o AppKit perdia a divisória de um deles quando a troca seguinte
/// começava antes de o split view novo entrar na janela, e o app caía.
public struct CourseWindow: View {
    @Environment(\.appLanguage) private var language
    @AppStorage(SettingsKey.showInspector) private var showInspector = true
    @State private var pathWidth: CGFloat = 900
    /// A largura do painel quando fechou. Reaberto dentro de uma animação do AppKit, como numa troca pelo menu Curso, ele
    /// vem na largura ideal, e não na que o aluno lhe deu.
    @State private var panelWidth: CGFloat?
    @AppStorage(SettingsKey.inspectorWidth) private var savedPanelWidth = Double(Theme.inspectorIdeal)
    @State private var now = Now()
    private let host: (any CourseHost)?
    private let home: (CoursePart) -> AnyView

    /// Sem curso aberto, `home` desenha as partes. As Boas-vindas não têm painel.
    public init(_ host: (any CourseHost)?, home: @escaping (CoursePart) -> AnyView = { _ in AnyView(EmptyView()) }) {
        self.host = host
        self.home = home
    }

    public var body: some View {
        now.hasInspector = hasInspector
        let opening = now.openingWidth ?? min(max(savedPanelWidth, Theme.inspectorMin), Theme.inspectorMax)
        now.openingWidth = opening
        return NavigationSplitView {
            // A largura vai na raiz da coluna: aplicada só à lista, de dentro da pilha, ela era ignorada e numa primeira
            // abertura a barra lateral saía estreita, com os nomes cortados.
            view(.sidebar)
                .navigationSplitViewColumnWidth(min: Theme.sidebarMin, ideal: Theme.sidebarIdeal, max: Theme.sidebarMax)
        } detail: {
            view(.screen)
                .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
                .measuresPane()
                // Em degraus de 20 pt, para a barra não medir o caminho de novo a cada ponto. Com a barra lateral fechada,
                // os botões da janela e o dela ocupam o começo da barra.
                .onGeometryChange(for: CGFloat.self) {
                    (($0.size.width - max(0, 130 - $0.frame(in: .global).minX)) / 20).rounded(.down) * 20
                } action: { pathWidth = $0 }
        }
        // Aplicado ao split view, e não ao detalhe, o painel vira uma coluna de altura total em Liquid Glass nativo, com a
        // sua parte da barra de ferramentas por cima.
        .inspector(isPresented: inspector) {
            view(.inspector)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { [now] in
                    guard now.hasInspector, $0 >= Theme.inspectorMin, $0 != now.panelWidth else { return }
                    now.panelWidth = $0
                    // Uma vez, quando o arrasto para, e não a cada ponto dele.
                    now.saving?.cancel()
                    now.saving = Task {
                        try await Task.sleep(for: .milliseconds(300))
                        if let width = now.panelWidth { savedPanelWidth = width }
                    }
                }
                .inspectorColumnWidth(min: Theme.inspectorMin, ideal: panelWidth ?? opening, max: Theme.inspectorMax)
                .toolbar {
                    if hasInspector {
                        ToolbarSpacer(.flexible)
                        ToolbarItem(placement: .primaryAction) { InspectorToggle(isPresented: $showInspector, language: language) }
                    }
                }
        }
        .responsiveInspector(isPresented: $showInspector)
        // Só ao fechar: mudar a largura ideal no meio do arrasto brigaria com o ponteiro.
        .onChange(of: showInspector && hasInspector) { if !$1 { panelWidth = now.panelWidth } }
        // Trocar de curso não é abrir nem fechar o painel: sem animação, ele já está no lugar quando a tela nova aparece.
        .transaction(value: host?.course) {
            $0.animation = nil
            $0.disablesAnimations = true
        }
        // Sem `.toolbarBackgroundVisibility(.hidden)`: ele também desliga o efeito de borda da rolagem, e o texto passava
        // por baixo do caminho na barra.
        .toolbar {
            // O Voltar e o Avançar do app são só o histórico; estas andam na ordem da barra lateral.
            StepToolbar(steps, language: language) { host?.open(step: $0) }
            ToolbarItem(placement: .navigation) { view(.path(width: pathWidth - windowButtons)) }
                .sharedBackgroundVisibility(.hidden)
        }
    }

    private func view(_ part: CoursePart) -> some View {
        (host?.view(of: part) ?? home(part))
            .id(host?.course)
            .environment(\.courseHost, host)
    }

    private var steps: CourseSteps? {
        host.flatMap { CourseSteps($0.path, at: $0.location) }
    }

    /// O que a janela e o app põem na barra: Voltar e Avançar, Anterior e Próximo, o marcador e, com o painel fechado, o
    /// botão que o abre. Medidas na barra, com os espaços; o Avançar conta mesmo quando não está.
    private var windowButtons: CGFloat {
        132 + (steps == nil ? 0 : 76) + (hasInspector && !showInspector ? 52 : 0)
    }

    /// Um curso que não abriu também não tem painel.
    private var hasInspector: Bool { host?.location != nil }

    /// A tela sem painel o esconde, mas não muda a escolha do aluno, que vale no próximo curso. O SwiftUI avisa que o
    /// painel fechou pelo `Binding` de antes da troca: por isso ele pergunta como a janela está agora.
    private var inspector: Binding<Bool> {
        Binding { [now] in showInspector && now.hasInspector } set: { [now] in if now.hasInspector { showInspector = $0 } }
    }

    private final class Now {
        var hasInspector = false
        var panelWidth: CGFloat?
        /// A largura com que o app abriu, a mesma até o painel fechar.
        var openingWidth: CGFloat?
        var saving: Task<Void, any Error>?
    }
}
