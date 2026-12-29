import LearnCore
import SwiftUI

/// Cor de um ícone ou selo numa linha da barra lateral. Na linha selecionada vira branco:
/// sobre o azul da seleção as cores do app somem, ainda mais com "Aumentar contraste".
private struct RowTint: ViewModifier {
    @Environment(\.backgroundProminence) private var prominence
    let color: Color

    func body(content: Content) -> some View {
        content.foregroundStyle(prominence == .increased ? AnyShapeStyle(.white) : AnyShapeStyle(color))
    }
}

/// Branco na linha selecionada, e a cor do sistema fora dela. O sistema já faz isso, menos no
/// escuro com "Aumentar contraste", em que deixa texto e ícone num azul-claro apagado sobre
/// o azul da seleção. O ícone de um `Label` não herda o estilo do rótulo: leva o seu.
private struct WhiteWhenSelected: ViewModifier {
    @Environment(\.backgroundProminence) private var prominence

    func body(content: Content) -> some View {
        if prominence == .increased {
            content.foregroundStyle(.white)
        } else {
            content
        }
    }
}

public extension View {
    func rowTint(_ color: Color) -> some View { modifier(RowTint(color: color)) }
    func whiteWhenSelected() -> some View { modifier(WhiteWhenSelected()) }
}

/// Uma linha da barra lateral que é só um título e um símbolo (Visão geral, as ferramentas).
public struct SidebarLabel: View {
    let title: String
    let symbol: String

    public init(title: String, symbol: String) {
        self.title = title
        self.symbol = symbol
    }

    public var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol).whiteWhenSelected()
        }
        .whiteWhenSelected()
    }
}

/// Um grupo da barra lateral com título. O cinza que o sistema dá ao título de um `Section("…")` fica
/// em 2,2:1 sobre o fundo claro.
public struct SidebarGroup<Content: View>: View {
    private let title: String
    private let content: Content

    public init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    public var body: some View {
        Section { content } header: { Text(title).foregroundStyle(Theme.secondary) }
    }
}

/// O rodapé da barra lateral: quanto do curso já foi feito. `summary` é o que cada curso conta
/// ("3 de 10 peças", "42 %"), à direita do título e lido pelo VoiceOver.
public struct SidebarProgress: View {
    let value: Double
    let total: Double
    let summary: String

    public init(value: Double, total: Double = 1, summary: String) {
        self.value = value
        self.total = total
        self.summary = summary
    }

    public var body: some View {
        SidebarProgressLine(value: value, total: total, summary: summary)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
    }
}

/// Uma barra do rodapé, sem a margem: para o curso que mostra mais de uma conta, empilhadas
/// dentro da mesma margem do `SidebarProgress`. Sem título, é "Progresso".
public struct SidebarProgressLine: View {
    @Environment(\.appLanguage) private var language
    let title: String?
    let value: Double
    let total: Double
    let summary: String

    public init(_ title: String? = nil, value: Double, total: Double = 1, summary: String) {
        self.title = title
        self.value = value
        self.total = total
        self.summary = summary
    }

    public var body: some View {
        let title = title ?? language.t("Progress", "Progresso")
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title).lineLimit(1)
                Spacer(minLength: 8)
                Text(summary).monospacedDigit()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.secondary)
            ZeroSafeProgressBar(value: value, total: total, tint: Theme.pass)
                .accessibilityLabel(title)
                .accessibilityValue(summary)
        }
    }
}

public extension View {
    /// A linha de um exercício, com o estado dele dito pelo VoiceOver: no ícone de um `Label` numa
    /// lista, ele não lê rótulo nenhum.
    func exerciseState(solved: Bool, passed: Int, total: Int, in lang: AppLanguage) -> some View {
        accessibilityElement(children: .combine)
            .accessibilityValue(solved ? lang.t("solved", "resolvido")
                                : passed > 0 ? lang.t("in progress (\(passed) of \(total))", "em andamento (\(passed) de \(total))")
                                : lang.t("not done", "não feito"))
    }
}

/// Rola a `List` da barra lateral até o item da rota ativa na abertura e em toda mudança de rota,
/// respeitando "Reduzir Movimento". Na abertura o item fica no centro; depois, a lista só anda o que
/// falta para ele aparecer: centrar a linha recém-clicada tirava a seguinte de baixo do ponteiro, e o
/// clique dado durante a rolagem se perdia.
public struct SidebarAutoScroll<Route: Hashable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var opened = false
    let proxy: ScrollViewProxy
    let route: Route

    public init(proxy: ScrollViewProxy, route: Route) {
        self.proxy = proxy
        self.route = route
    }

    public func body(content: Content) -> some View {
        content
            .task(id: route) {
                try? await Task.sleep(for: .milliseconds(80))
                guard !Task.isCancelled else { return }
                let anchor: UnitPoint? = opened ? nil : .center
                scroll(anchor)
                // A List estima a altura das linhas que ainda não desenhou: numa barra longa, como
                // a do SQL, o primeiro scrollTo para antes de um item do fim. O segundo, com as
                // linhas já medidas, acerta.
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                scroll(anchor)
                opened = true
            }
    }

    private func scroll(_ anchor: UnitPoint?) {
        if reduceMotion {
            proxy.scrollTo(route, anchor: anchor)
        } else {
            withAnimation(.easeInOut(duration: 0.2)) {
                proxy.scrollTo(route, anchor: anchor)
            }
        }
    }
}

public extension View {
    func sidebarAutoScroll<Route: Hashable>(proxy: ScrollViewProxy, route: Route) -> some View {
        modifier(SidebarAutoScroll(proxy: proxy, route: route))
    }
}
