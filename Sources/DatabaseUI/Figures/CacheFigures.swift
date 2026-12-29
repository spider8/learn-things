import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// O que o pager guarda na memória, o que tira dela e as páginas que ninguém usa.
enum CacheFigures: String, FigureGroup {
    case pages = "page-cache"
    case scan = "cache-vs-scan"
    case freelist = "freelist-trunk-page"

    var body: some View {
        switch self {
        case .pages: PageCacheFigure()
        case .scan: ScanFigure()
        case .freelist: FreelistFigure()
        }
    }
}

/// O cache do pager: sai a página usada há mais tempo, e uma suja espera o `flush`.
nonisolated struct PageCache: Equatable, Sendable {
    enum Request: Equatable, Sendable { case page(Int), change(Int), flush }
    enum Outcome: Equatable, Sendable {
        case hit
        /// - evicted: a página que saiu. - spared: a mais antiga, que ficou porque está suja.
        case read(evicted: Int?, spared: Int?)
        case written([Int])
    }

    let capacity: Int
    /// Da usada há mais tempo para a mais recente.
    private(set) var pages: [Int] = []
    private(set) var dirty: Set<Int> = []
    private(set) var reads = 0
    private(set) var writes = 0

    init(capacity: Int) { self.capacity = capacity }

    mutating func handle(_ request: Request) -> Outcome {
        switch request {
        case .page(let n): return touch(n)
        case .change(let n):
            let outcome = touch(n)
            dirty.insert(n)
            return outcome
        case .flush:
            // A página 1 guarda o contador de mudanças, então todo flush a grava também.
            _ = touch(1)
            let written = dirty.union([1]).sorted()
            writes += written.count
            dirty = []
            return .written(written)
        }
    }

    private mutating func touch(_ n: Int) -> Outcome {
        if let i = pages.firstIndex(of: n) {
            pages.append(pages.remove(at: i))
            return .hit
        }
        reads += 1
        pages.append(n)
        guard pages.count > capacity, let i = pages.firstIndex(where: { !dirty.contains($0) && $0 != n }) else { return .read(evicted: nil, spared: nil) }
        let spared = i > 0 ? pages[0] : nil
        return .read(evicted: pages.remove(at: i), spared: spared)
    }

    static let story: [Request] = [.page(2), .page(5), .page(2), .page(6), .change(2), .page(7), .page(8), .page(5), .flush, .page(3)]

    /// O cache antes e depois de cada pedido da história.
    static let frames: [(request: Request?, outcome: Outcome?, cache: PageCache)] = {
        var cache = PageCache(capacity: 3)
        return [(nil, nil, cache)] + story.map { request in
            let outcome = cache.handle(request)
            return (request, outcome, cache)
        }
    }()
}

private struct PageCacheFigure: View {
    @Environment(\.appLanguage) private var lang
    private static let size = CGSize(width: 366, height: 170)

    var body: some View {
        FigureSteps(notes: PageCache.frames.indices.map(note), pace: .milliseconds(2200)) { step in
            let frame = PageCache.frames[step]
            VStack(spacing: 12) {
                LiveCode([call(frame.request)], reserving: PageCache.story.map { [call($0)] })
                StageView(scene: scene(step), size: Self.size, growth: 1.35, spoken: spoken(frame.cache))
                FlowLayout(spacing: 8) {
                    ValueChip(name: lang.t("read from disk", "lidas do disco"), value: "\(frame.cache.reads)", tint: PagePalette.cells)
                    ValueChip(name: lang.t("written to disk", "gravadas no disco"), value: "\(frame.cache.writes)", tint: Theme.warn)
                }
                .monospacedDigit()
            }
        }
    }

    private func call(_ request: PageCache.Request?) -> String {
        switch request {
        case nil: "new Pager(disk, 3)"
        case .page(let n): "pager.page(\(n))"
        case .change(let n): "pager.markDirty(pager.page(\(n)))"
        case .flush: "pager.flush()"
        }
    }

    private func slot(_ i: Int) -> CGRect { CGRect(x: 15 + CGFloat(i) * 116, y: 24, width: 104, height: 36) }
    private func shelf(_ page: Int) -> CGRect { CGRect(x: 6 + CGFloat(page - 1) * 45, y: 116, width: 39, height: 28) }

    private func scene(_ step: Int) -> StageScene {
        let frame = PageCache.frames[step], cache = frame.cache
        var scene = StageScene()
        scene.labels = [
            .init(id: "memory", text: lang.t("memory", "memória"), at: CGPoint(x: Self.size.width / 2 + (lang == .pt ? 14 : 4), y: 12), tint: Theme.text),
            .init(id: "old", text: lang.t("oldest use", "usada há mais tempo"), at: CGPoint(x: lang == .pt ? 72 : 47, y: 12), tint: Theme.secondary),
            .init(id: "new", text: lang.t("latest use", "mais recente"), at: CGPoint(x: lang == .pt ? 314 : 322, y: 12), tint: Theme.secondary),
            .init(id: "disk", text: lang.t("disk: one place per page", "disco: um lugar por página"), at: CGPoint(x: Self.size.width / 2, y: 158), tint: Theme.secondary),
        ]
        for i in 0..<3 { scene.boxes.append(.init(id: "slot\(i)", rect: slot(i).insetBy(dx: -4, dy: -4), tint: Theme.tertiary, look: .empty)) }
        for page in 1...8 {
            // A cópia que o disco tem é a mesma forma que sobe quando a página é lida; outra fica no lugar dela.
            let loads = loads(of: page, upTo: step), dirty = cache.dirty.contains(page), slotted = cache.pages.firstIndex(of: page)
            scene.chips.append(.init(id: "page\(page)-\(loads + 1)", text: "\(page)", rect: shelf(page), tint: PagePalette.cells, look: dirty ? .dim : .plain))
            if let slotted {
                scene.chips.append(.init(id: "page\(page)-\(loads)", text: dirty ? lang.t("\(page), dirty", "\(page), suja") : "\(page)", rect: slot(slotted), tint: PagePalette.cells, look: dirty ? .lit : isAsked(page, frame.request) ? .fresh : .plain))
                if dirty { scene.chips.append(.init(id: "write\(page)", text: "", rect: slot(slotted).insetBy(dx: 32, dy: 4), tint: .clear)) }
            }
            if case .written(let pages) = frame.outcome, pages.contains(page) {
                scene.chips.append(.init(id: "write\(page)", text: "\(page)", rect: shelf(page), tint: PagePalette.cells, look: .lit))
            }
        }
        return scene
    }

    /// Quantas vezes a página já veio do disco: cada leitura é uma cópia nova, que sai do lugar dela.
    private func loads(of page: Int, upTo step: Int) -> Int {
        (1..<max(step + 1, 1)).filter { i in
            PageCache.frames[i].cache.pages.contains(page) && !PageCache.frames[i - 1].cache.pages.contains(page)
        }.count
    }

    private func isAsked(_ page: Int, _ request: PageCache.Request?) -> Bool {
        switch request {
        case .page(page), .change(page): true
        default: false
        }
    }

    private func note(_ step: Int) -> String {
        let frame = PageCache.frames[step]
        switch (frame.request, frame.outcome) {
        case (.change(let n), _):
            return lang.t("Page \(n) is used again and **changed**. It is dirty now: the disk still has the old version.", "A página \(n) é usada de novo e **mudada**. Agora ela está suja: o disco ainda tem a versão velha.")
        case (.page(let n), .hit):
            return lang.t("Page \(n) is already in memory. Nothing is read; it only becomes the latest used.", "A página \(n) já está na memória. Nada é lido; ela só passa a ser a mais recente.")
        case (.page(let n), .read(let out?, let spared?)):
            return lang.t("Page \(spared) is the oldest, but it is dirty and cannot go. Page **\(out)** leaves in its place, and \(n) comes in.", "A \(spared) é a mais antiga, mas está suja e não pode sair. Sai a **\(out)** no lugar dela, e entra a \(n).")
        case (.page(let n), .read(let out?, nil)) where step == PageCache.frames.count - 1:
            return lang.t("Page \(n) is read, and now **\(out)** leaves: it was the oldest and, once written, it is clean.", "A \(n) é lida, e agora a **\(out)** sai: era a mais antiga e, depois de gravada, está limpa.")
        case (.page(let n), .read(let out?, nil)):
            return lang.t("The cache is full. Page **\(out)**, the one unused the longest, leaves, and \(n) comes in. Nothing is written: \(out) was clean.", "O cache está cheio. Sai a **\(out)**, usada há mais tempo, e entra a \(n). Nada é gravado: a \(out) estava limpa.")
        case (.page(let n), _):
            return lang.t("Page \(n) is not in memory, so it is read from the disk.", "A página \(n) não está na memória, então é lida do disco.")
        case (.flush, _):
            return lang.t("Page 1 comes in, because it keeps the counter of changes. Pages 1 and 2 are written, and **none is dirty** any more.", "A página 1 entra, porque guarda o contador de mudanças. A 1 e a 2 são gravadas, e **nenhuma está mais suja**.")
        default:
            return lang.t("A cache with room for three pages, still empty. The file has eight.", "Um cache em que cabem três páginas, ainda vazio. O arquivo tem oito.")
        }
    }

    private func spoken(_ cache: PageCache) -> String {
        let pages = cache.pages.map { "\($0)" + (cache.dirty.contains($0) ? lang.t(" dirty", " suja") : "") }.joined(separator: ", ")
        return lang.t("In memory, from the oldest use to the latest: ", "Na memória, da usada há mais tempo para a mais recente: ") + (pages.isEmpty ? lang.t("nothing", "nada") : pages)
    }
}

/// Uma tabela de quatro páginas varrida duas vezes, com o cache depois de cada pedido.
nonisolated enum RepeatedScan {
    static let requests = [2, 3, 4, 5, 2, 3, 4, 5]
    static let capacities = 2...4

    static func run(_ capacity: Int) -> [(pages: [Int], hit: Bool)] {
        var cache = PageCache(capacity: capacity)
        return requests.map { page in
            let outcome = cache.handle(.page(page))
            return (cache.pages, outcome == .hit)
        }
    }
}

private struct ScanFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var capacity = 3

    var body: some View {
        let run = RepeatedScan.run(capacity), reads = run.filter { !$0.hit }.count
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                FigureNote(lang.t("Slots in the cache", "Lugares no cache")).fixedSize()
                FigurePicker(label: lang.t("Slots in the cache", "Lugares no cache"), selection: $capacity, options: RepeatedScan.capacities.map { ($0, "\($0)") })
            }
            Grid(horizontalSpacing: 3, verticalSpacing: 3) {
                GridRow {
                    Color.clear.frame(width: 1, height: 1)
                    FigureTitle(lang.t("first scan", "primeira varredura"), color: Theme.secondary).gridCellColumns(4)
                    Color.clear.frame(width: 6, height: 1)
                    FigureTitle(lang.t("second scan", "segunda varredura"), color: Theme.secondary).gridCellColumns(4)
                }
                row(lang.t("asks for", "pedido")) { cell("\(RepeatedScan.requests[$0])", Theme.text, strong: true) }
                row(lang.t("disk", "disco")) { i in
                    Text(run[i].hit ? lang.t("no", "não") : lang.t("reads", "lê"))
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.3, weight: .semibold))
                        .foregroundStyle(run[i].hit ? Theme.pass : Theme.warn)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                ForEach(0..<RepeatedScan.capacities.upperBound, id: \.self) { slot in
                    row(slot == 0 ? "cache" : "") { i in
                        let pages = run[i].pages
                        cell(slot < pages.count ? "\(pages[slot])" : "", tint(run[i], slot), strong: slot < pages.count && pages[slot] == RepeatedScan.requests[i])
                            .overlay { if slot < capacity, slot >= pages.count { outline(Theme.tertiary.opacity(0.35), dashed: true) } }
                            .opacity(slot < capacity ? 1 : 0)
                    }
                }
            }
            .frame(maxWidth: 470 * scale.figureScale)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(lang.t("Requests 2 3 4 5 2 3 4 5: ", "Pedidos 2 3 4 5 2 3 4 5: ") + lang.many(reads, "read", "reads", "leitura", "leituras"))
            FlowLayout(spacing: 8) {
                ValueChip(name: lang.t("read from disk", "lidas do disco"), value: lang.t("\(reads) of 8", "\(reads) de 8"), tint: Theme.warn)
                ValueChip(name: lang.t("found in memory", "achadas na memória"), value: "\(8 - reads)", tint: Theme.pass)
            }
            FigureNote(note(capacity), reserving: RepeatedScan.capacities.map(note), lines: .center).frame(maxWidth: 540)
        }
        .animation(.smooth(duration: 0.3), value: capacity)
    }

    private func row(_ name: String, @ViewBuilder cell: @escaping (Int) -> some View) -> some View {
        GridRow {
            FigureNote(name).fixedSize().gridColumnAlignment(.leading).padding(.trailing, 5)
            ForEach(0..<4, id: \.self) { cell($0).frame(maxWidth: .infinity) }
            Color.clear.frame(width: 6, height: 1)
            ForEach(4..<8, id: \.self) { cell($0).frame(maxWidth: .infinity) }
        }
    }

    private func tint(_ step: (pages: [Int], hit: Bool), _ slot: Int) -> Color {
        guard slot < step.pages.count else { return .clear }
        return slot == step.pages.count - 1 ? (step.hit ? Theme.pass : Theme.warn) : PagePalette.cells
    }

    private func cell(_ text: String, _ tint: Color, strong: Bool) -> some View {
        Text(text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: strong ? .bold : .regular, design: .monospaced))
            .foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity, minHeight: 23 * scale.figureScale)
            .background(tint == Theme.text ? .clear : tint.opacity(strong ? 0.35 : 0.14), in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
            .overlay { outline(tint == Theme.text ? .clear : tint.opacity(strong ? 0.9 : 0.4)) }
    }

    private func outline(_ color: Color, dashed: Bool = false) -> some View {
        RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).strokeBorder(color, style: StrokeStyle(lineWidth: 1, dash: dashed ? [3, 3] : []))
    }

    private func note(_ capacity: Int) -> String {
        switch capacity {
        case ..<4: lang.t("The table has 4 pages. When the second scan asks for page 2, page 2 has just been pushed out, and so it goes for every page after it.",
                          "A tabela tem 4 páginas. Quando a segunda varredura pede a 2, a 2 acabou de ser expulsa, e o mesmo acontece com todas as outras.")
        default: lang.t("The whole table fits. The second scan reads nothing from the disk.", "A tabela inteira cabe. A segunda varredura não lê nada do disco.")
        }
    }
}

/// A lista de livres de brinquedo, com 3 folhas por tronco no lugar das 1.016 de uma página de verdade.
nonisolated struct ToyFreelist: Equatable, Sendable {
    struct Trunk: Equatable, Identifiable, Sendable {
        let id: Int
        var leaves: [Int] = []
    }

    enum Event: Equatable, Sendable {
        case start
        case becameTrunk(Int, full: Bool)
        case becameLeaf(Int, of: Int)
        case tookLeaf(Int, of: Int)
        case tookTrunk(Int)
        case grew(Int)
    }

    static let order = [5, 9, 4, 7, 6, 10, 3, 8]

    /// O primeiro é o que o cabeçalho do arquivo aponta.
    private(set) var trunks: [Trunk] = []
    private(set) var pageCount: Int
    let leavesPerTrunk: Int
    private(set) var last = Event.start

    init(leavesPerTrunk: Int = 3, pageCount: Int = 10) {
        self.leavesPerTrunk = leavesPerTrunk
        self.pageCount = pageCount
    }

    var count: Int { trunks.reduce(0) { $0 + 1 + $1.leaves.count } }
    /// A próxima página a liberar, na ordem do exemplo.
    var candidate: Int? { Self.order.first { page in !trunks.contains { $0.id == page || $0.leaves.contains(page) } } }

    mutating func free(_ n: Int) {
        if let first = trunks.first, first.leaves.count < leavesPerTrunk {
            trunks[0].leaves.append(n)
            last = .becameLeaf(n, of: first.id)
        } else {
            last = .becameTrunk(n, full: !trunks.isEmpty)
            trunks.insert(Trunk(id: n), at: 0)
        }
    }

    mutating func allocate() -> Int {
        guard let first = trunks.first else {
            pageCount += 1
            last = .grew(pageCount)
            return pageCount
        }
        if let leaf = trunks[0].leaves.popLast() {
            last = .tookLeaf(leaf, of: first.id)
            return leaf
        }
        trunks.removeFirst()
        last = .tookTrunk(first.id)
        return first.id
    }

    /// Depois de liberar as primeiras páginas do exemplo.
    static func freed(_ count: Int) -> ToyFreelist {
        var list = ToyFreelist()
        for page in order.prefix(count) { list.free(page) }
        return list
    }

    static let full = freed(order.count)
    /// Um tronco cheio e outro na frente dele: a figura começa com a corrente à vista.
    static let example: ToyFreelist = {
        var list = freed(5)
        list.last = .start
        return list
    }()
}

private struct FreelistFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var list = ToyFreelist.example

    var body: some View {
        VStack(spacing: 14) {
            FlowLayout(spacing: 8) {
                Button("free(\(list.candidate.map(String.init) ?? ""))") { if let page = list.candidate { list.free(page) } }
                    .disabled(list.candidate == nil)
                Button("allocate()") { _ = list.allocate() }
                Button { list = .example } label: { Image(systemName: "arrow.counterclockwise") }
                    .accessibilityLabel(lang.t("Start over", "Recomeçar"))
                    .help(lang.t("Start over", "Recomeçar"))
                    .disabled(list == .example)
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.3, design: .monospaced))
            .controlSize(.small)
            ZStack(alignment: .top) {
                chain(.full).hidden().accessibilityHidden(true)
                chain(list)
            }
            .animation(.smooth(duration: 0.35), value: list)
            FigureNote(note(list.last), reserving: [note(.becameTrunk(6, full: true)), note(.tookLeaf(7, of: 5)), note(.start)], lines: .center)
        }
        .frame(maxWidth: 380 * scale.figureScale)
    }

    private func chain(_ list: ToyFreelist) -> some View {
        VStack(spacing: 5) {
            card(lang.t("Page 1", "Página 1"), Theme.tertiary) {
                field(lang.t("byte 32: first trunk", "byte 32: primeiro tronco"), [list.trunks.first?.id ?? 0], TokenPalette.keyword)
                field(lang.t("byte 36: free pages", "byte 36: páginas livres"), [list.count], PagePalette.header)
            }
            ForEach(Array(list.trunks.enumerated()), id: \.element.id) { i, trunk in
                VStack(spacing: 5) {
                    FigureArrow(symbol: "arrow.down")
                    card(lang.t("Page \(trunk.id), a trunk", "Página \(trunk.id), um tronco"), TokenPalette.keyword) {
                        field(lang.t("bytes 0–3: next trunk", "bytes 0–3: próximo tronco"), [i + 1 < list.trunks.count ? list.trunks[i + 1].id : 0], TokenPalette.keyword)
                        field(lang.t("bytes 4–7: leaf count", "bytes 4–7: quantas folhas"), [trunk.leaves.count], PagePalette.header)
                        field(lang.t("byte 8 on", "byte 8 em diante"), trunk.leaves, TokenPalette.identifier, slots: list.leavesPerTrunk)
                    }
                }
                .transition(.scale(scale: 0.9, anchor: .top).combined(with: .opacity))
            }
        }
    }

    private func card(_ title: String, _ tint: Color, @ViewBuilder fields: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 5) {
            FigureTitle(title)
            fields()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(tint.opacity(0.08), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.5)))
    }

    private func field(_ name: String, _ numbers: [Int], _ tint: Color, slots: Int = 1) -> some View {
        HStack(spacing: 3) {
            FigureNote(name)
            Spacer(minLength: 6)
            ForEach(numbers, id: \.self) { ByteSlot(text: "\($0)", tint: tint, side: 26).transition(.scale.combined(with: .opacity)) }
            ForEach(numbers.count..<max(slots, numbers.count), id: \.self) { _ in ByteSlot(text: "", tint: tint, side: 26, empty: true) }
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ event: ToyFreelist.Event) -> String {
        switch event {
        case .start: lang.t("Pages 5, 9, 4 and 7 were freed and filled trunk 5. Page 6 came next and became the first trunk.", "As páginas 5, 9, 4 e 7 foram liberadas e encheram o tronco 5. A 6 veio depois e virou o primeiro tronco.")
        case .becameTrunk(let n, false): lang.t("The list was empty, so page \(n) becomes its first trunk.", "A lista estava vazia, então a \(n) vira o primeiro tronco dela.")
        case .becameTrunk(let n, true): lang.t("The first trunk is full. Page \(n) becomes a trunk, goes to the front and points to the old one.", "O primeiro tronco está cheio. A \(n) vira tronco, passa para a frente e aponta para o antigo.")
        case .becameLeaf(let n, let trunk): lang.t("Trunk \(trunk) has room: it writes down the number \(n). Nothing is kept in page \(n).", "O tronco \(trunk) tem lugar: ele anota o número \(n). Na página \(n) não se guarda nada.")
        case .tookLeaf(let n, let trunk): lang.t("The last leaf of trunk \(trunk) goes out: `allocate()` returns page \(n), and the file does not grow.", "Sai a última folha do tronco \(trunk): `allocate()` devolve a página \(n), e o arquivo não cresce.")
        case .tookTrunk(let n): lang.t("Trunk \(n) has no leaves left, so it goes out itself: `allocate()` returns page \(n).", "O tronco \(n) não tem mais folhas, então sai ele mesmo: `allocate()` devolve a página \(n).")
        case .grew(let n): lang.t("There is no free page. The file grows, and `allocate()` returns page \(n).", "Não há página livre. O arquivo cresce, e `allocate()` devolve a página \(n).")
        }
    }
}
