import AppKit
import LearnCore
import SwiftUI

/// Onde a leitura está, e quem a segura quando a página muda de forma. O lugar é uma linha da página e a que altura da
/// tela ela estava. Quem manda na rolagem, em cada momento:
///
/// 1. Um salto (`isJumping`): a página é do app até chegar, e aí o lugar é onde ela parou. Na pilha preguiçosa, a linha em
///    que ele parou fica presa (`pin`) até ele terminar: os exemplos de cima rodam nessa hora, e o resultado deles cresce.
/// 2. O leitor: a rolagem mudou e as linhas continuam onde estavam no documento. O lugar passa a ser o que ele vê.
/// 3. Esta classe: as linhas mudaram de lugar no documento, porque a coluna, a letra, o idioma ou uma figura mudaram. A
///    página anda o que a linha andou, na mesma passada de layout, antes de o quadro ser desenhado.
///
/// O terceiro caso se reconhece pelas linhas, e não por uma largura. A barra lateral e o painel são vidro por cima da
/// rolagem, que tem sempre a largura da janela: abrir ou fechar um deles muda o texto sem mudar o tamanho dela.
///
/// Cada linha desenhada tem um marcador, uma `NSView` do tamanho dela, e a pergunta é sempre à vista, na hora: o SwiftUI
/// não avisa toda vez que as linhas à vista mudam. A pilha preguiçosa do SQL (`bring`) só estima a altura do que não
/// desenhou, e a estimativa muda a cada rolagem: lá só conta como outra forma o que a tela diz em `resized`, e a volta
/// leva algumas passadas, porque a linha pode ter saído do que está desenhado.
@MainActor
public final class PagePlace {
    /// As linhas à vista mudaram.
    public var changed: ([String]) -> Void = { _ in }
    /// A leitura está noutro ponto. Não é chamada enquanto a página se acerta.
    var anchored: (ReadingAnchor) -> Void = { _ in }
    /// A página acabou de se acertar depois de mudar de coluna, de letra ou de idioma.
    var settled: () -> Void = {}
    /// Traz ao topo uma linha que não está desenhada. `nil` na coluna que desenha todas.
    public var bring: ((String) -> Void)?
    /// Durante um salto quem manda é ele.
    public var isJumping: () -> Bool = { false }

    public init() {}

    /// Por linha, e o último é o que vale. Um bloco trocado por outro sai da tela devagar, e até lá a linha tem dois
    /// marcadores, em alturas diferentes: o SwiftUI só atualiza o que está ficando.
    private var markers: [String: [RowMarker.Marker]] = [:]
    private weak var scroll: NSScrollView?
    private var observers: [any NSObjectProtocol] = []
    private var anchor: ReadingAnchor?
    /// Como a página era quando se soube o lugar pela última vez.
    private var known: Shape?
    /// A largura de cada linha: se nenhuma mudou, o texto não quebrou de outro jeito.
    private var widths: [String: CGFloat] = [:]
    /// Na pilha preguiçosa, onde a linha ficou quando a página se acertou. Perto do fim ela não chega ao lugar pedido:
    /// enquanto ninguém rola, o lugar continua a ser a linha de antes.
    private var settledY: Double?
    /// A linha que o salto segura, e onde.
    private var pinned: ReadingAnchor?
    private var visible: [String] = []
    private var holding: Task<Void, Never>?
    private var isScheduled = false
    private var isMoving = false
    /// Como a linha do lugar estava escrita quando ele foi lido. `nil`, o texto pode ser outro.
    private var anchorLook: RowMarker.Look?
    /// Onde a rolagem estava quando o lugar foi lido ou reposto. O AppKit a arredonda depois para um ponto inteiro, e isso
    /// não é o leitor rolando: ler de novo a cada arredondamento faria a linha andar um pouco a cada ⌘+.
    private var placedAt: CGFloat?
    /// O leitor acabou de rolar, e as linhas que entraram na tela ainda podem ter o quadro de quando saíram dela.
    private var isFresh = false
    /// Quantas vezes a letra, o idioma ou a coluna mudaram: outra mudança no meio recomeça a espera.
    private var changes = 0

    /// A página ainda se acerta: o que passa pela tela ninguém leu.
    var isHolding: Bool { holding != nil }

    private struct Shape: Equatable {
        var page: CGSize
        var row: CGRect?
    }

    // MARK: - Os marcadores

    fileprivate func add(_ marker: RowMarker.Marker) {
        if !markers[marker.row, default: []].contains(where: { $0 === marker }) { markers[marker.row, default: []].append(marker) }
        if let found = marker.enclosingScrollView, found !== scroll { watch(found) }
        schedule()
    }

    fileprivate func updated(_ marker: RowMarker.Marker) {
        guard let all = markers[marker.row], all.last !== marker, all.contains(where: { $0 === marker }) else { return }
        markers[marker.row] = all.filter { $0 !== marker } + [marker]
        schedule()
    }

    fileprivate func remove(_ marker: RowMarker.Marker) {
        markers[marker.row]?.removeAll { $0 === marker }
        if markers[marker.row]?.isEmpty == true { markers[marker.row] = nil }
        schedule()
    }

    private func watch(_ found: NSScrollView) {
        stopWatching()
        scroll = found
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
        observe(NSView.boundsDidChangeNotification, clip) { $0.scrolled() }
        observe(NSView.frameDidChangeNotification, clip) { $0.reshaped() }
        observe(NSView.frameDidChangeNotification, found.documentView) { $0.reshaped() }
        observe(NSScrollView.willStartLiveScrollNotification, found) { $0.release() }
    }

    public func stopWatching() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        scroll = nil
        known = nil
        release()
    }

    // MARK: - A leitura

    /// A página rolou. Com as linhas onde estavam, foi o leitor, ou alguém por ele: o lugar é lido na hora, antes que
    /// uma mudança de forma que venha logo atrás o devolva ao de antes.
    private func scrolled() {
        guard !isMoving else { return }
        keepPinned()
        if bring == nil, !isJumping(), !isWherePlaced, let known, known == shape {
            readAnchor()
            isFresh = true
        }
        schedule()
    }

    /// O documento ou a janela da rolagem mudou de tamanho. Neste instante as linhas ainda podem estar no lugar antigo:
    /// o marcador é avisado quando a passada de layout chega nele, com todas já postas e nada desenhado.
    private func reshaped() {
        if bring == nil { (anchor.flatMap { marker(of: $0.row) } ?? markers.values.first?.last)?.needsLayout = true }
        schedule()
    }

    fileprivate func laidOut() {
        bring == nil ? keep() : keepPinned()
    }

    private func keepPinned() {
        if let pinned, isJumping() { move(to: pinned, isSameText: true) }
    }

    /// Mede depois que a passada de layout acabar.
    private func schedule() {
        guard !isScheduled else { return }
        isScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            isScheduled = false
            guard bring == nil else { return holding == nil ? readLazily() : () }
            keep()
            if isFresh { readAnchor() }
            readVisible()
        }
    }

    /// A tela apareceu, ou um salto acabou: o lugar é onde a página está.
    public func refresh() {
        visible = []
        pinned = nil
        settledY = nil
        known = nil
        anchor = nil
        schedule()
    }

    private func readAnchor() {
        // Dois cartões lado a lado começam na mesma altura: o desempate não pode sair da ordem de um dicionário.
        let first = frames.filter { $0.y + $0.height > 1 }.min { ($0.y.rounded(), $0.row) < ($1.y.rounded(), $1.row) }
        guard let first else { return }
        anchor = first
        anchorLook = marker(of: first.row)?.look
        isFresh = false
        placedAt = scroll?.contentView.bounds.minY
        known = shape
        widths = rowWidths
        anchored(first)
    }

    private func readVisible() {
        let seen = frames.sorted { ($0.y.rounded(), $0.row) < ($1.y.rounded(), $1.row) }.filter { row in
            // Um título que só começa a aparecer embaixo não é onde a leitura está.
            let shown = min(row.y + row.height, viewport) - max(row.y, 0)
            return shown > 0 && shown >= min(row.height, viewport) / 2
        }.map(\.row)
        guard !seen.isEmpty, seen != visible else { return }
        visible = seen
        changed(seen)
    }

    private func readLazily() {
        guard scroll != nil else { return }
        if isPastTheEnd { return hold() }
        if !isJumping(), !isWhereItSettled {
            settledY = nil
            readAnchor()
        }
        readVisible()
    }

    private var isWherePlaced: Bool {
        guard let placedAt, let scroll else { return false }
        return abs(scroll.contentView.bounds.minY - placedAt) < 1
    }

    private var isWhereItSettled: Bool {
        guard let settledY, let anchor, let now = frame(of: anchor.row) else { return false }
        return abs(now.y - settledY) < 1
    }

    private var viewport: CGFloat {
        guard let scroll else { return 0 }
        return scroll.contentView.bounds.height - scroll.contentView.contentInsets.top
    }

    private var shape: Shape? {
        guard let page = scroll?.documentView else { return nil }
        return Shape(page: page.frame.size, row: anchor.flatMap { marker(of: $0.row) }.map { $0.convert($0.bounds, to: page) })
    }

    private var rowWidths: [String: CGFloat] { markers.compactMapValues { $0.last?.bounds.width } }

    private func marker(of row: String) -> RowMarker.Marker? { markers[row]?.last }

    /// As linhas desenhadas, onde elas estão agora. A que saiu da tela o SwiftUI guarda escondida, com o quadro de
    /// quando saiu: depois de outra largura, ela diz estar onde agora há outra.
    private var frames: [ReadingAnchor] { markers.keys.compactMap(frame(of:)) }

    private func frame(of row: String) -> ReadingAnchor? {
        guard let scroll, let marker = marker(of: row), marker.window != nil, marker.enclosingScrollView === scroll,
              !marker.isHiddenOrHasHiddenAncestor, marker.bounds.height > 0 else { return nil }
        let clip = scroll.contentView
        let frame = marker.convert(marker.bounds, to: clip)
        return ReadingAnchor(row: row, y: frame.minY - clip.bounds.minY - clip.contentInsets.top, height: frame.height)
    }

    /// A pilha preguiçosa parou depois do fim do conteúdo, com a coluna em branco. O elástico da rolagem não vai tão longe.
    private var isPastTheEnd: Bool {
        guard let scroll, let page = scroll.documentView else { return false }
        let clip = scroll.contentView
        return page.frame.height > 0 && clip.bounds.minY + clip.contentInsets.top > page.frame.height - 64
    }

    // MARK: - Segurar

    /// A letra, o idioma ou a coluna mudou: a página fica na linha em que estava.
    public func resized() {
        changes += 1
        bring == nil ? waitForQuiet() : hold()
    }

    /// Reabre a página na linha em que a leitura parou, com a coluna e o texto de agora.
    func resume(at saved: ReadingAnchor) {
        anchor = saved
        // O texto pode ser outro desde então: do que já tinha passado em parte, vale a mesma fração.
        anchorLook = nil
        isFresh = false
        known = nil
        settledY = nil
        bring == nil ? schedule() : hold()
    }

    /// Na coluna que desenha tudo: se as linhas mudaram de lugar, a página anda o que a do alto andou.
    private func keep() {
        guard !isJumping(), let now = shape, now != known else { return }
        guard let anchor, frame(of: anchor.row) != nil else { return readAnchor() }
        let look = marker(of: anchor.row)?.look, isReflow = rowWidths != widths
        // A página tem o mesmo tamanho e o texto é o mesmo: a linha não mudou de lugar, só o quadro dela estava velho.
        if isFresh, now.page == known?.page, look == anchorLook { return readAnchor() }
        isFresh = false
        move(to: anchor, isSameText: look == anchorLook)
        known = shape
        if isReflow { waitForQuiet() }
    }

    /// O lugar não depende disto, que só diz quando a página parou de mudar.
    private func waitForQuiet() {
        holding?.cancel()
        holding = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled, let self else { return }
            holding = nil
            widths = rowWidths
            settled()
        }
    }

    /// Na pilha preguiçosa: devolve a linha à altura em que ela estava, medindo de novo até a página parar de mudar.
    private func hold() {
        guard holding == nil, anchor != nil else { return }
        holding = Task { @MainActor [weak self] in
            var still = 0, changes: Int?
            for _ in 0..<80 where still < 8 {
                try? await Task.sleep(for: .milliseconds(still == 0 ? 16 : 50))
                guard !Task.isCancelled, let self, !isJumping() else { break }
                // Outra mudança no meio, como a do painel que abre ou outro ⌘+: o lugar é o mesmo.
                if changes != self.changes { changes = self.changes; still = 0 }
                still = bringBack() ? still + 1 : 0
            }
            guard !Task.isCancelled, let self else { return }
            holding = nil
            if !isJumping() { settledY = anchor.flatMap { self.frame(of: $0.row)?.y } }
            settled()
            schedule()
        }
    }

    private func bringBack() -> Bool {
        guard let anchor else { return true }
        // Depois do fim, o quadro de uma linha não vale.
        guard !isPastTheEnd, frame(of: anchor.row) != nil else {
            bring?(anchor.row)
            return false
        }
        return move(to: anchor, isSameText: false)
    }

    /// Se a linha já está onde estava. Se não, anda o que falta.
    @discardableResult private func move(to anchor: ReadingAnchor, isSameText: Bool) -> Bool {
        guard let scroll, let page = scroll.documentView, let now = frame(of: anchor.row) else { return true }
        // Do que é mais alto que a tela e já passou em parte, vale a mesma fração; de uma figura que cresceu no lugar, a
        // mesma distância.
        let wanted: CGFloat = anchor.y >= 0 ? min(anchor.y, viewport / 2)
            : isSameText ? max(anchor.y, 1 - now.height) : anchor.y * now.height / anchor.height
        let clip = scroll.contentView
        let top = -clip.contentInsets.top, end = max(top, page.frame.height - clip.bounds.height)
        let target = min(max(clip.bounds.minY + now.y - wanted, top), end)
        placedAt = target
        guard abs(target - clip.bounds.minY) >= 1 else { return true }
        isMoving = true
        clip.scroll(to: NSPoint(x: clip.bounds.minX, y: target))
        scroll.reflectScrolledClipView(clip)
        isMoving = false
        return false
    }

    /// O salto parou nesta linha: até ele terminar, o que mudar de altura acima dela é descontado antes de o quadro ser
    /// desenhado. Perto do fim da página a linha não chega ao alto, e aí quem a leva é o salto.
    public func pin(_ row: String) {
        pinned = frame(of: row).flatMap { $0.y < viewport / 2 ? $0 : nil }
    }

    /// A linha está desenhada no alto da página. É a `NSView` que responde: a medida do SwiftUI já diz que chegou quando
    /// as linhas de cima ainda vão crescer.
    public func isAtTop(_ row: String) -> Bool {
        frame(of: row).map { abs($0.y) < 3 } ?? false
    }

    /// A linha presa está na tela, e a página não depende da rolagem do salto.
    public var isPinned: Bool { pinned.map { frame(of: $0.row) != nil } ?? false }

    /// O aluno começou a rolar, ou vai saltar: a página é dele.
    public func release() {
        settledY = nil
        pinned = nil
        guard bring != nil else { return }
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

    /// O que faz o texto da linha quebrar de outro jeito.
    struct Look: Equatable {
        var width: CGFloat
        var scale: CGFloat
        var language: AppLanguage
    }

    public func makeNSView(context: Context) -> Marker { Marker(row: row, place: place) }
    public func updateNSView(_ view: Marker, context: Context) {
        view.scale = context.environment.textScale
        view.language = context.environment.appLanguage
        place.updated(view)
    }

    public final class Marker: NSView {
        public let row: String
        private weak var place: PagePlace?
        fileprivate var scale: CGFloat = 1
        fileprivate var language = AppLanguage.en
        fileprivate var look: Look { Look(width: bounds.width, scale: scale, language: language) }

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

        override public func layout() {
            super.layout()
            place?.laidOut()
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
