import LearnCore
import SwiftUI

public extension View {
    /// Cartão do conteúdo: véu e fio de borda, sem vidro (o vidro fica para a camada de controles).
    func card(radius: CGFloat = Theme.cardRadius, fill: Color = Theme.fill) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(fill, in: shape).overlay(shape.strokeBorder(Theme.hairline))
    }

    /// Animação que respeita "Reduzir Movimento" nos Ajustes do Sistema.
    func motionSafeAnimation<V: Equatable>(_ animation: Animation?, value: V) -> some View {
        modifier(MotionSafeAnimation(animation: animation, value: value))
    }

    /// Pista visual discreta na borda direita de uma rolagem horizontal, enquanto há mais para lá.
    func horizontalScrollCue(width: CGFloat = 18) -> some View { modifier(HorizontalScrollCue(width: width)) }

    /// Esmaece a borda esquerda ou direita de uma rolagem horizontal enquanto há mais código para lá:
    /// uma linha cortada rente à borda parecia terminar ali. Vai antes do fundo da caixa.
    func horizontalScrollFade() -> some View { modifier(HorizontalScrollFade()) }

    /// Esmaece a borda de cima ou de baixo de uma rolagem vertical enquanto há mais texto para lá:
    /// um enunciado cortado rente a uma linha parecia terminar ali.
    func verticalScrollFade() -> some View { modifier(VerticalScrollFade()) }

    /// O rótulo de um botão sem borda com pelo menos 24×24 pt de área de clique.
    func clickTarget() -> some View {
        frame(minWidth: 24, minHeight: 24).contentShape(Rectangle())
    }

    /// Fecha o painel da direita quando a janela encolhe abaixo de `threshold` e o reabre quando volta
    /// a caber: o app continua usável em Split View (metade da tela de um MacBook).
    func responsiveInspector(isPresented: Binding<Bool>, threshold: CGFloat = 1040) -> some View {
        modifier(ResponsiveInspector(isPresented: isPresented, threshold: threshold))
    }
}

private struct VerticalScrollFade: ViewModifier {
    private struct Edges: Equatable { var top = false, bottom = false }
    @State private var hidden = Edges()

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Edges.self) { scroll in
                Edges(top: scroll.visibleRect.minY > 2, bottom: scroll.visibleRect.maxY < scroll.contentSize.height - 2)
            } action: { hidden = $1 }
            .mask {
                VStack(spacing: 0) {
                    edge(hidden.top, from: .top)
                    Color.black
                    edge(hidden.bottom, from: .bottom)
                }
            }
    }

    private func edge(_ fades: Bool, from start: UnitPoint) -> some View {
        LinearGradient(colors: [.black.opacity(fades ? 0.1 : 1), .black], startPoint: start, endPoint: start == .top ? .bottom : .top)
            .frame(height: 22)
    }
}

private struct HorizontalScrollCue: ViewModifier {
    let width: CGFloat
    /// Vale também para um `Color.clear` por cima de uma rolagem do AppKit, que não diz onde está.
    @State private var hidesMore = true

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) { $0.visibleRect.maxX < $0.contentSize.width - 2 } action: { hidesMore = $1 }
            .overlay(alignment: .trailing) {
                LinearGradient(colors: [.clear, Color.primary.opacity(0.08)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: width)
                    .opacity(hidesMore ? 1 : 0)
                    .allowsHitTesting(false)
            }
    }
}

private struct HorizontalScrollFade: ViewModifier {
    private struct Edges: Equatable { var left = false, right = false }
    @State private var hidden = Edges()

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Edges.self) { scroll in
                Edges(left: scroll.visibleRect.minX > 2, right: scroll.visibleRect.maxX < scroll.contentSize.width - 2)
            } action: { hidden = $1 }
            .mask {
                HStack(spacing: 0) {
                    edge(hidden.left, from: .leading)
                    Color.black
                    edge(hidden.right, from: .trailing)
                }
            }
    }

    private func edge(_ fades: Bool, from start: UnitPoint) -> some View {
        LinearGradient(colors: [.black.opacity(fades ? 0.1 : 1), .black], startPoint: start, endPoint: start == .leading ? .trailing : .leading)
            .frame(width: 32)
    }
}

private struct ResponsiveInspector: ViewModifier {
    @Binding var isPresented: Bool
    let threshold: CGFloat
    /// O app fechou o painel por falta de espaço, e não o aluno. Gravado: vale na troca de curso e
    /// para quem fecha o app com a janela estreita.
    @AppStorage(SettingsKey.inspectorClosedForWidth) private var closedForWidth = false

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                guard width > 0 else { return }
                if width < threshold {
                    guard isPresented else { return }
                    isPresented = false
                    closedForWidth = true
                } else if closedForWidth {
                    closedForWidth = false
                    isPresented = true
                }
            }
            // Quem o abre na janela estreita volta a mandar nele.
            .onChange(of: isPresented) { if isPresented { closedForWidth = false } }
    }
}

/// O botão do painel da direita, igual em todos os cursos: `sidebar.right`, tingido de destaque
/// enquanto o painel está aberto, como no app de referência.
public struct InspectorToggle: View {
    @Binding var isPresented: Bool
    let language: AppLanguage

    public init(isPresented: Binding<Bool>, language: AppLanguage) {
        _isPresented = isPresented
        self.language = language
    }

    public var body: some View {
        let label = isPresented
            ? language.t("Hide Inspector", "Esconder o painel")
            : language.t("Show Inspector", "Mostrar o painel")
        Button { isPresented.toggle() } label: {
            Label(label, systemImage: "sidebar.right")
                .foregroundStyle(isPresented ? Color.accentColor : .primary)
        }
        .labelStyle(.iconOnly)
        .help("\(label) (⌥⌘0)")
    }
}

private struct MotionSafeAnimation<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let animation: Animation?
    let value: V

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
    }
}

/// Barra de progresso que não desenha ponta colorida em 0% e tem trilho legível nos dois temas.
public struct ZeroSafeProgressBar: View {
    let value: Double
    let total: Double
    let tint: Color
    let height: CGFloat

    public init(value: Double, total: Double = 1, tint: Color = Theme.pass, height: CGFloat = 5) {
        self.value = value
        self.total = total
        self.tint = tint
        self.height = height
    }

    private var fraction: Double {
        guard total > 0 else { return 0 }
        return min(max(value / total, 0), 1)
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.progressTrack)
                if fraction > 0 {
                    Capsule()
                        .fill(tint)
                        .frame(width: max(height, geo.size.width * fraction))
                }
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityValue("\(Int((fraction * 100).rounded()))%")
    }
}

/// Rótulo em caixa alta e monoespaçado com suporte a `textScale`.
public struct LabelText: View {
    @Environment(\.textScale) private var scale
    let text: String
    let color: Color
    let lines: Int
    let tracking: CGFloat

    public init(_ text: String, color: Color = Theme.secondary, lines: Int = 1, tracking: CGFloat = Theme.sectionTracking) {
        self.text = text
        self.color = color
        self.lines = lines
        self.tracking = tracking
    }

    public var body: some View {
        Text(text)
            .textCase(.uppercase)
            .font(Theme.label(10, scale: scale))
            .tracking(tracking)
            .foregroundStyle(color)
            .lineLimit(lines)
    }
}

/// Barra flutuante de ações: botões em vidro num só contêiner, para o vidro se fundir quando
/// eles ficam próximos.
public struct ActionBar<Content: View>: View {
    let spacing: CGFloat
    let content: Content

    public init(spacing: CGFloat = 8, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        GlassEffectContainer(spacing: spacing) {
            HStack(spacing: spacing) { content }
        }
    }
}

/// Atalho exibido ao lado do rótulo de um botão.
public struct KeyHint: View {
    let keys: String

    public init(keys: String) { self.keys = keys }

    public var body: some View {
        Text(keys)
            .font(.subheadline)
            .opacity(0.85)
    }
}
