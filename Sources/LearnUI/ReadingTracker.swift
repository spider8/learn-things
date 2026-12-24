import LearnCore
import SwiftUI

public extension View {
    /// Num `ScrollView` com um capítulo: reabre onde o aluno parou e avisa quando ele chegou ao fim
    /// tendo lido o caminho (`ReadingSpot`).
    ///
    /// `jump` é o id para onde rolar (a busca, o sumário), só quando o pedido é para este capítulo: na
    /// troca, o que sai ainda vê o pedido do que entra. `jumped` o apaga. `glides` rola com animação.
    func tracksReading(_ key: String, in places: ReadingPlaces, jump: (any Hashable & Sendable)?, glides: Bool = true,
                       jumped: @escaping () -> Void, finished: @escaping () -> Void) -> some View {
        modifier(ReadingTracker(key: key, places: places, jump: jump, glides: glides, jumped: jumped, finished: finished))
    }
}

private struct ReadingTracker: ViewModifier {
    @State private var position: ScrollPosition
    @State private var gliding = Gliding()
    /// A rolagem que o app pediu e ainda não soltou a página.
    @State private var scrolling: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.readingPlace) private var place
    let key: String
    let places: ReadingPlaces
    let jump: (any Hashable & Sendable)?
    let glides: Bool
    let jumped: () -> Void
    let finished: () -> Void

    /// Uma rolagem animada até outra seção passa por cima do texto sem que ninguém o leia. Uma
    /// classe sem observação: mudar de fase não redesenha o capítulo.
    @MainActor
    private final class Gliding {
        var isOn = false
        /// O aluno rolou depois do último salto: a página já não é do app.
        var isOver = false
    }

    private struct Viewport: Equatable {
        var top: CGFloat
        var height: CGFloat
        var content: CGFloat
    }

    init(key: String, places: ReadingPlaces, jump: (any Hashable & Sendable)?, glides: Bool,
         jumped: @escaping () -> Void, finished: @escaping () -> Void) {
        self.key = key
        self.places = places
        self.jump = jump
        self.glides = glides
        self.jumped = jumped
        self.finished = finished
        let start = jump == nil ? places[key].offset : 0
        _position = State(initialValue: start > 0 ? ScrollPosition(y: start) : ScrollPosition())
    }

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollGeometryChange(for: Viewport.self) {
                Viewport(top: $0.contentOffset.y + $0.contentInsets.top,
                         height: $0.containerSize.height - $0.contentInsets.top - $0.contentInsets.bottom,
                         content: $0.contentSize.height)
            } action: { _, now in
                if !gliding.isOn { see(now) }
            }
            .onScrollPhaseChange { _, phase, context in
                gliding.isOn = phase == .animating
                if phase == .interacting { gliding.isOver = true }
                guard phase == .idle else { return }
                let g = context.geometry
                see(Viewport(top: g.contentOffset.y + g.contentInsets.top,
                             height: g.containerSize.height - g.contentInsets.top - g.contentInsets.bottom,
                             content: g.contentSize.height))
            }
            .onAppear {
                ReadingPlace.Open.shared.place = place
                // O pedido feito antes de a página existir espera o texto montar.
                scrolling = Task {
                    try? await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled else { return }
                    if let jump { scroll(to: jump, animation: nil) } else { position = ScrollPosition() }
                }
            }
            .onChange(of: jump.map { AnyHashable($0) }) {
                if let jump { scroll(to: jump, animation: glides && !reduceMotion ? .smooth : nil) }
            }
    }

    private func scroll(to id: any Hashable & Sendable, animation: Animation?) {
        jumped()
        scrolling?.cancel()
        gliding.isOver = false
        withAnimation(animation) { position.scrollTo(id: id, anchor: .top) }
        // Enquanto a posição guarda o alvo, um relayout volta a ele se a rolagem não veio do trackpad
        // (o cursor do editor, um leitor de tela).
        scrolling = Task {
            try? await Task.sleep(for: .milliseconds(animation == nil ? 100 : 700))
            // Soltar logo depois da animação não basta: a primeira rolagem de fora do trackpad a refaria
            // até o alvo. Um salto seco para o mesmo lugar a encerra.
            if animation != nil, !Task.isCancelled, !gliding.isOver {
                position.scrollTo(id: id, anchor: .top)
                try? await Task.sleep(for: .milliseconds(100))
            }
            if !Task.isCancelled { position = ScrollPosition() }
        }
    }

    private func see(_ now: Viewport) {
        guard now.height > 0, now.content > 0 else { return }
        let bottom = now.top + now.height
        var spot = places[key]
        spot.offset = now.top
        // O fim é o rodapé começando a aparecer, e não a última linha dele.
        let isRead = spot.see(now.top / now.content...max(bottom, now.top) / now.content,
                              atEnd: bottom >= now.content - max(80, now.height * 0.25))
        places[key] = spot
        if isRead { finished() }
    }
}
