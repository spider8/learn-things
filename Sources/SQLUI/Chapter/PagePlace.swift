import AppKit
import SwiftUI

/// Onde a leitura está, medido nas vistas que a tela mostra, e o que a segura quando a largura muda.
///
/// A pilha preguiçosa só estima a altura do que não desenhou, e a estimativa de um capítulo muda em dezenas de
/// milhares de pontos a cada largura: a mesma distância do topo passa a ser outra seção. O SwiftUI também não
/// avisa toda vez que as linhas à vista mudam. Por isso nada aqui vem de um aviso dele nem de uma distância
/// guardada: cada linha desenhada tem um marcador, uma `NSView` do tamanho dela, e a pergunta é sempre à vista,
/// na hora. O lugar é uma linha e a que altura da tela ela estava.
@MainActor
final class PagePlace {
    /// Uma linha e a que distância do topo visível ela começa; negativa quando o começo já passou.
    private struct Anchor {
        let row: String
        let y: CGFloat
        let height: CGFloat
    }

    /// As linhas à vista mudaram.
    var changed: ([String]) -> Void = { _ in }
    /// Traz ao topo uma linha que não está desenhada.
    var bring: (String) -> Void = { _ in }
    /// Durante um salto quem manda é ele.
    var isJumping: () -> Bool = { false }

    private var markers: [String: RowMarker.Marker] = [:]
    private weak var scroll: NSScrollView?
    private var observers: [any NSObjectProtocol] = []
    private var anchor: Anchor?
    private var visible: [String] = []
    private var width: CGFloat?
    private var holding: Task<Void, Never>?
    private var isScheduled = false

    // MARK: - Os marcadores

    fileprivate func add(_ marker: RowMarker.Marker) {
        markers[marker.row] = marker
        if let found = marker.enclosingScrollView, found !== scroll { watch(found) }
        schedule()
    }

    fileprivate func remove(_ marker: RowMarker.Marker) {
        guard markers[marker.row] === marker else { return }
        markers[marker.row] = nil
        schedule()
    }

    private func watch(_ found: NSScrollView) {
        stopWatching()
        scroll = found
        width = found.contentView.bounds.width
        let clip = found.contentView
        clip.postsBoundsChangedNotifications = true
        clip.postsFrameChangedNotifications = true
        found.documentView?.postsFrameChangedNotifications = true
        func observe(_ name: Notification.Name, _ object: NSView?, _ action: @escaping @MainActor (PagePlace) -> Void) {
            guard let object else { return }
            observers.append(NotificationCenter.default.addObserver(forName: name, object: object, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated { if let self { action(self) } }
            })
        }
        observe(NSView.boundsDidChangeNotification, clip) { $0.moved() }
        observe(NSView.frameDidChangeNotification, clip) { $0.moved() }
        observe(NSView.frameDidChangeNotification, found.documentView) { $0.moved() }
        observe(NSScrollView.willStartLiveScrollNotification, found) { $0.release() }
    }

    func stopWatching() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        scroll = nil
        release()
    }

    // MARK: - A leitura

    /// A página rolou, ou a coluna mudou de tamanho.
    private func moved() {
        guard let clip = scroll?.contentView else { return }
        if clip.bounds.width != width {
            width = clip.bounds.width
            hold()
        }
        schedule()
    }

    /// Mede depois que a passada de layout acabar: no meio dela as linhas ainda estão no lugar antigo.
    private func schedule() {
        guard !isScheduled else { return }
        isScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            isScheduled = false
            if holding == nil { read() }
        }
    }

    /// A tela apareceu, ou um salto acabou: o lugar é onde a página está.
    func refresh() {
        visible = []
        schedule()
    }

    private func read() {
        guard let scroll, scroll.contentView.bounds.width == width else { return moved() }
        if isPastTheEnd { return hold() }
        let rows = frames.sorted { $0.y < $1.y }
        guard let first = rows.first(where: { $0.y + $0.height > 1 }) else { return }
        // Um título que só começa a aparecer embaixo não é onde a leitura está.
        let seen = rows.filter { row in
            let shown = min(row.y + row.height, viewport) - max(row.y, 0)
            return shown > 0 && shown >= min(row.height, viewport) / 2
        }.map(\.row)
        if !isJumping() { anchor = first }
        guard !seen.isEmpty, seen != visible else { return }
        visible = seen
        changed(seen)
    }

    private var viewport: CGFloat {
        guard let scroll else { return 0 }
        return scroll.contentView.bounds.height - scroll.contentView.contentInsets.top
    }

    /// As linhas desenhadas, onde elas estão agora. A que saiu da tela o SwiftUI guarda escondida, com o quadro de
    /// quando saiu: depois de outra largura, ela diz estar onde agora há outra.
    private var frames: [Anchor] { markers.keys.compactMap(frame(of:)) }

    private func frame(of row: String) -> Anchor? {
        guard let scroll, let marker = markers[row], marker.window != nil, marker.enclosingScrollView === scroll,
              !marker.isHiddenOrHasHiddenAncestor, marker.bounds.height > 0 else { return nil }
        let clip = scroll.contentView
        let frame = marker.convert(marker.bounds, to: clip)
        return Anchor(row: row, y: frame.minY - clip.bounds.minY - clip.contentInsets.top, height: frame.height)
    }

    /// A página parou depois do fim do conteúdo, com a coluna em branco. O elástico da rolagem não vai tão longe.
    private var isPastTheEnd: Bool {
        guard let scroll, let page = scroll.documentView else { return false }
        let clip = scroll.contentView
        return page.frame.height > 0 && clip.bounds.minY + clip.contentInsets.top > page.frame.height - 64
    }

    // MARK: - Segurar

    /// Devolve a linha à altura em que ela estava, medindo de novo até a página parar de mudar.
    private func hold() {
        guard holding == nil, anchor != nil else { return }
        holding = Task { @MainActor [weak self] in
            var still = 0, width: CGFloat?
            for _ in 0..<80 where still < 8 {
                try? await Task.sleep(for: .milliseconds(still == 0 ? 16 : 50))
                guard !Task.isCancelled, let self, !isJumping() else { break }
                // Outra mudança de largura no meio, como a do painel que abre: o lugar é o mesmo.
                if width != self.width { width = self.width; still = 0 }
                still = settle() ? still + 1 : 0
            }
            guard !Task.isCancelled, let self else { return }
            holding = nil
            schedule()
        }
    }

    /// Se a linha já está onde estava. Se não, anda o que falta.
    private func settle() -> Bool {
        guard let anchor, let scroll, let page = scroll.documentView else { return true }
        guard !isPastTheEnd, let now = frame(of: anchor.row) else {
            bring(anchor.row)
            return false
        }
        // Do que é mais alto que a tela e já passou em parte, vale a mesma fração.
        let wanted = anchor.y >= 0 ? min(anchor.y, viewport / 2) : anchor.y * now.height / anchor.height
        let clip = scroll.contentView
        let top = -clip.contentInsets.top, end = max(top, page.frame.height - clip.bounds.height)
        let target = min(max(clip.bounds.minY + now.y - wanted, top), end)
        guard abs(target - clip.bounds.minY) >= 1 else { return true }
        clip.scroll(to: NSPoint(x: clip.bounds.minX, y: target))
        scroll.reflectScrolledClipView(clip)
        return false
    }

    /// O aluno começou a rolar, ou vai saltar: a página é dele.
    func release() {
        holding?.cancel()
        holding = nil
    }
}

/// O marcador de uma linha: não desenha nada, não recebe cliques e não aparece para a acessibilidade.
struct RowMarker: NSViewRepresentable {
    let row: String
    let place: PagePlace

    func makeNSView(context: Context) -> Marker { Marker(row: row, place: place) }
    func updateNSView(_ view: Marker, context: Context) {}

    final class Marker: NSView {
        let row: String
        private weak var place: PagePlace?

        init(row: String, place: PagePlace) {
            self.row = row
            self.place = place
            super.init(frame: .zero)
            setAccessibilityElement(false)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window == nil { place?.remove(self) } else { place?.add(self) }
        }
    }
}
