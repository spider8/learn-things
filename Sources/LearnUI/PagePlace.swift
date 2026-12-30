import AppKit
import LearnCore
import SwiftUI

/// Onde a leitura está, medido nas vistas que a tela mostra, e o que a segura quando a largura ou o tamanho do
/// texto mudam. Serve às duas páginas do app: a pilha preguiçosa do SQL e a coluna inteira dos outros cursos.
///
/// A pilha preguiçosa só estima a altura do que não desenhou, e a estimativa de um capítulo muda em dezenas de
/// milhares de pontos a cada largura: a mesma distância do topo passa a ser outra seção. O SwiftUI também não
/// avisa toda vez que as linhas à vista mudam. Por isso nada aqui vem de um aviso dele nem de uma distância
/// guardada: cada linha desenhada tem um marcador, uma `NSView` do tamanho dela, e a pergunta é sempre à vista,
/// na hora. O lugar é uma linha e a que altura da tela ela estava.
@MainActor
public final class PagePlace {
    /// As linhas à vista mudaram.
    public var changed: ([String]) -> Void = { _ in }
    /// A leitura está noutro ponto. Não é chamada enquanto a página se acerta.
    var anchored: (ReadingAnchor) -> Void = { _ in }
    /// A página acabou de se acertar depois de mudar de largura ou de texto.
    var settled: () -> Void = {}
    /// Traz ao topo uma linha que não está desenhada. `nil` na coluna que desenha todas.
    public var bring: ((String) -> Void)?
    /// Durante um salto quem manda é ele.
    public var isJumping: () -> Bool = { false }

    public init() {}

    private var markers: [String: RowMarker.Marker] = [:]
    private weak var scroll: NSScrollView?
    private var observers: [any NSObjectProtocol] = []
    private var anchor: ReadingAnchor?
    /// Onde a página pôs a linha ao se acertar. Perto do fim ela não chega ao lugar pedido: enquanto ninguém rola, o
    /// lugar continua a ser a linha de antes, e o texto que volta ao tamanho antigo volta também à leitura.
    private var settledY: Double?
    private var visible: [String] = []
    private var width: CGFloat?
    private var holding: Task<Void, Never>?
    private var isScheduled = false
    /// Quantas vezes a largura ou o texto mudaram: outra mudança no meio recomeça a espera.
    private var changes = 0

    var isHolding: Bool { holding != nil }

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

    public func stopWatching() {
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
            resized()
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
    public func refresh() {
        visible = []
        settledY = nil
        schedule()
    }

    private func read() {
        guard let scroll, scroll.contentView.bounds.width == width else { return moved() }
        if isPastTheEnd { return hold() }
        // Dois cartões lado a lado começam na mesma altura: o desempate não pode sair da ordem de um dicionário.
        let rows = frames.sorted { ($0.y.rounded(), $0.row) < ($1.y.rounded(), $1.row) }
        guard let first = rows.first(where: { $0.y + $0.height > 1 }) else { return }
        // Um título que só começa a aparecer embaixo não é onde a leitura está.
        let seen = rows.filter { row in
            let shown = min(row.y + row.height, viewport) - max(row.y, 0)
            return shown > 0 && shown >= min(row.height, viewport) / 2
        }.map(\.row)
        if !isJumping(), !isWhereItSettled {
            settledY = nil
            anchor = first
            anchored(first)
        }
        guard !seen.isEmpty, seen != visible else { return }
        visible = seen
        changed(seen)
    }

    private var isWhereItSettled: Bool {
        guard let settledY, let anchor, let now = frame(of: anchor.row) else { return false }
        return abs(now.y - settledY) < 1
    }

    private var viewport: CGFloat {
        guard let scroll else { return 0 }
        return scroll.contentView.bounds.height - scroll.contentView.contentInsets.top
    }

    /// As linhas desenhadas, onde elas estão agora. A que saiu da tela o SwiftUI guarda escondida, com o quadro de
    /// quando saiu: depois de outra largura, ela diz estar onde agora há outra.
    private var frames: [ReadingAnchor] { markers.keys.compactMap(frame(of:)) }

    private func frame(of row: String) -> ReadingAnchor? {
        guard let scroll, let marker = markers[row], marker.window != nil, marker.enclosingScrollView === scroll,
              !marker.isHiddenOrHasHiddenAncestor, marker.bounds.height > 0 else { return nil }
        let clip = scroll.contentView
        let frame = marker.convert(marker.bounds, to: clip)
        return ReadingAnchor(row: row, y: frame.minY - clip.bounds.minY - clip.contentInsets.top, height: frame.height)
    }

    /// A página parou depois do fim do conteúdo, com a coluna em branco. O elástico da rolagem não vai tão longe.
    private var isPastTheEnd: Bool {
        guard let scroll, let page = scroll.documentView else { return false }
        let clip = scroll.contentView
        return page.frame.height > 0 && clip.bounds.minY + clip.contentInsets.top > page.frame.height - 64
    }

    // MARK: - Segurar

    /// O tamanho do texto mudou: a página fica na linha em que estava. O da largura a página percebe sozinha.
    public func resized() {
        changes += 1
        hold()
    }

    /// Reabre a página na linha em que a leitura parou, com a largura e o texto de agora.
    func resume(at saved: ReadingAnchor) {
        anchor = saved
        settledY = nil
        hold()
    }

    /// Devolve a linha à altura em que ela estava, medindo de novo até a página parar de mudar.
    private func hold() {
        guard holding == nil, anchor != nil else { return }
        holding = Task { @MainActor [weak self] in
            var still = 0, changes: Int?
            for _ in 0..<80 where still < 8 {
                try? await Task.sleep(for: .milliseconds(still == 0 ? 16 : 50))
                guard !Task.isCancelled, let self, !isJumping() else { break }
                // Outra mudança no meio, como a do painel que abre ou outro ⌘+: o lugar é o mesmo.
                if changes != self.changes { changes = self.changes; still = 0 }
                still = settle() ? still + 1 : 0
            }
            guard !Task.isCancelled, let self else { return }
            holding = nil
            if !isJumping() { settledY = anchor.flatMap { self.frame(of: $0.row)?.y } }
            settled()
            schedule()
        }
    }

    /// Se a linha já está onde estava. Se não, anda o que falta.
    private func settle() -> Bool {
        guard let anchor, let scroll, let page = scroll.documentView else { return true }
        // Na pilha preguiçosa, depois do fim, o quadro de uma linha não vale.
        guard bring == nil || !isPastTheEnd, let now = frame(of: anchor.row) else {
            bring?(anchor.row)
            return bring == nil
        }
        // Do que é mais alto que a tela e já passou em parte, vale a mesma fração.
        let wanted: CGFloat = anchor.y >= 0 ? min(anchor.y, viewport / 2) : anchor.y * now.height / anchor.height
        let clip = scroll.contentView
        let top = -clip.contentInsets.top, end = max(top, page.frame.height - clip.bounds.height)
        let target = min(max(clip.bounds.minY + now.y - wanted, top), end)
        guard abs(target - clip.bounds.minY) >= 1 else { return true }
        clip.scroll(to: NSPoint(x: clip.bounds.minX, y: target))
        scroll.reflectScrolledClipView(clip)
        return false
    }

    /// O aluno começou a rolar, ou vai saltar: a página é dele.
    public func release() {
        settledY = nil
        holding?.cancel()
        holding = nil
    }
}

/// O marcador de uma linha: não desenha nada, não recebe cliques e não aparece para a acessibilidade.
public struct RowMarker: NSViewRepresentable {
    let row: String
    let place: PagePlace

    public init(row: String, place: PagePlace) {
        self.row = row
        self.place = place
    }

    public func makeNSView(context: Context) -> Marker { Marker(row: row, place: place) }
    public func updateNSView(_ view: Marker, context: Context) {}

    public final class Marker: NSView {
        public let row: String
        private weak var place: PagePlace?

        init(row: String, place: PagePlace) {
            self.row = row
            self.place = place
            super.init(frame: .zero)
            setAccessibilityElement(false)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

        override public func hitTest(_ point: NSPoint) -> NSView? { nil }

        override public func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window == nil { place?.remove(self) } else { place?.add(self) }
        }
    }
}

extension EnvironmentValues {
    /// Quem segura a página de leitura aberta, posto pelo `tracksReading`.
    @Entry var pagePlace: PagePlace?
    /// O trecho da página em que um `MarkdownText` está: cada bloco dele é uma linha. Fora de uma leitura, `nil`.
    @Entry var pageSegment: String?
}

public extension View {
    /// Uma linha da página de leitura: um bloco que não é prosa, o cabeçalho, o rodapé.
    func pageRow(_ id: String) -> some View { modifier(PageRow(id: id)) }

    /// Um trecho de prosa da página de leitura, em que cada parágrafo é uma linha.
    func pageSegment(_ id: String) -> some View { environment(\.pageSegment, id) }
}

private struct PageRow: ViewModifier {
    @Environment(\.pagePlace) private var place
    let id: String

    func body(content: Content) -> some View {
        content.background { if let place { RowMarker(row: id, place: place) } }
    }
}

/// Um bloco do `MarkdownText`: só é linha dentro de um trecho da página de leitura.
struct SegmentRow: ViewModifier {
    @Environment(\.pagePlace) private var place
    @Environment(\.pageSegment) private var segment
    let index: Int

    func body(content: Content) -> some View {
        content.background { if let place, let segment { RowMarker(row: "\(segment)/\(index)", place: place) } }
    }
}
