import LearnCore
import SwiftUI

public extension View {
    /// Num `ScrollView` com um capítulo: reabre onde o aluno parou, fica na mesma linha quando a janela ou o
    /// tamanho do texto mudam (as linhas são `pageRow` e `pageSegment`) e avisa quando ele chegou ao fim tendo
    /// lido o caminho (`ReadingSpot`).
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
    @State private var page = PagePlace()
    @Environment(\.readingPlace) private var place
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var language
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
        /// O app ainda está levando a página a algum lugar: o que está no alto não é onde a leitura está.
        var isJumping = true
        var viewport: Viewport?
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
                gliding.viewport = now
                if !gliding.isOn { see(now) }
            }
            .onScrollPhaseChange { _, phase, context in
                gliding.isOn = phase == .animating
                if phase == .interacting {
                    gliding.isOver = true
                    page.release()
                }
                guard phase == .idle else { return }
                let g = context.geometry
                let now = Viewport(top: g.contentOffset.y + g.contentInsets.top,
                                   height: g.containerSize.height - g.contentInsets.top - g.contentInsets.bottom,
                                   content: g.contentSize.height)
                gliding.viewport = now
                see(now)
            }
            .environment(\.pagePlace, page)
            .onChange(of: scale) { page.resized() }
            // A página é a mesma nos dois idiomas, com outro texto: as linhas têm o mesmo nome.
            .onChange(of: language) { page.resized() }
            .onDisappear { page.stopWatching() }
            .onAppear {
                ReadingPlace.Open.shared.place = place
                let saved = jump == nil ? places[key].anchor : nil
                page.isJumping = { gliding.isJumping }
                page.anchored = { places[key].anchor = $0 }
                page.settled = {
                    guard let now = gliding.viewport, now.content > 0 else { return }
                    places[key].reflow(height: now.content)
                    see(now)
                }
                // O pedido feito antes de a página existir espera o texto montar.
                scrolling = Task {
                    try? await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled else { return }
                    if let jump {
                        scroll(to: jump, animation: nil)
                    } else {
                        land()
                        if let saved { page.resume(at: saved) }
                    }
                }
            }
            .onChange(of: jump.map { AnyHashable($0) }) {
                if let jump { scroll(to: jump, animation: glides && !reduceMotion ? .smooth : nil) }
            }
    }

    /// O app soltou a página: onde ela está é onde a leitura está.
    private func land() {
        position = ScrollPosition()
        gliding.isJumping = false
        page.refresh()
    }

    private func scroll(to id: any Hashable & Sendable, animation: Animation?) {
        jumped()
        scrolling?.cancel()
        gliding.isOver = false
        gliding.isJumping = true
        page.release()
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
            if !Task.isCancelled { land() }
        }
    }

    private func see(_ now: Viewport) {
        // Enquanto a página se acerta, o que passa pela tela ninguém leu.
        guard now.height > 0, now.content > 0, !page.isHolding else { return }
        let bottom = now.top + now.height
        var spot = places[key]
        spot.offset = now.top
        // O fim é o rodapé começando a aparecer, e não a última linha dele.
        let isRead = spot.see(now.top...max(bottom, now.top), height: now.content,
                              atEnd: bottom >= now.content - max(80, now.height * 0.25))
        places[key] = spot
        if isRead { finished() }
    }
}
