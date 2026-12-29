import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// As figuras de "Coleções".
enum CollectionFigures: String, FigureGroup {
    case growth = "vec-growth"
    case buckets = "hashmap-buckets"

    var body: some View {
        switch self {
        case .growth: GrowthFigure()
        case .buckets: BucketsFigure()
        }
    }
}

// MARK: - O Vec que cresce

/// Um `Vec<i32>` que recebe um item por vez. O teste compara as capacidades com as do rustc.
nonisolated struct VecGrowth: Equatable {
    /// Os lugares pedidos no começo, com `with_capacity`; zero é `Vec::new()`.
    var reserved = 0
    /// Quantos itens cada `push` copiou de um bloco para outro.
    private(set) var copies: [Int] = []
    /// As capacidades de cada bloco pedido até aqui.
    private(set) var blocks: [Int]

    init(reserved: Int = 0) {
        self.reserved = reserved
        blocks = reserved == 0 ? [] : [reserved]
    }

    var count: Int { copies.count }
    var capacity: Int { blocks.last ?? 0 }
    var copied: Int { copies.reduce(0, +) }

    mutating func push() {
        if count == capacity {
            copies.append(count)
            blocks.append(max(capacity * 2, 4))
        } else {
            copies.append(0)
        }
    }

    func after(_ pushes: Int) -> VecGrowth {
        var next = self
        for _ in 0..<pushes { next.push() }
        return next
    }

    /// O último `push` trocou de bloco.
    var justMoved: Bool { (copies.last ?? 0) > 0 }
}

private struct GrowthFigure: View {
    /// Até onde cabe desenhar.
    private static let limit = 16

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var vec = VecGrowth()

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Start", "Começo"), selection: Binding(get: { vec.reserved }, set: { vec = VecGrowth(reserved: $0) }), options: [
                (0, "Vec::new()"), (9, "Vec::with_capacity(9)"),
            ])
            HStack(spacing: 8) {
                Button("push") { vec.push() }.disabled(vec.count == Self.limit)
                Button("push × 9") { vec = vec.after(9) }.disabled(vec.count + 9 > Self.limit)
                Button(lang.t("Start over", "Recomeçar")) { vec = VecGrowth(reserved: vec.reserved) }.disabled(vec.count == 0)
            }
            .controlSize(.small)
            WithWidth { board(min($0, 620 * scale.figureScale)) }
            FlowLayout(spacing: 8) {
                ValueChip(name: lang.t("blocks requested", "blocos pedidos"), value: "\(vec.blocks.count)", tint: RustInk.tag)
                ValueChip(name: lang.t("items copied", "itens copiados"), value: "\(vec.copied)", tint: RustInk.number)
                ValueChip(name: lang.t("writes per push", "escritas por push"), value: average, tint: RustInk.data)
            }
            WithWidth { bars(min($0, 620 * scale.figureScale)) }
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
        }
        .moves(vec, .smooth(duration: 0.5))
    }

    private var average: String {
        guard vec.count > 0 else { return "0" }
        return (Double(vec.copied + vec.count) / Double(vec.count)).formatted(.number.precision(.fractionLength(1)).locale(lang.locale))
    }

    // MARK: Os blocos

    private func board(_ width: CGFloat) -> some View {
        let s = scale.figureScale
        let cell = min(width / CGFloat(Self.limit), 30 * s), high = 28 * s
        let current = vec.blocks.count - 1
        // Os blocos se alternam em duas linhas: os itens andam de uma para a outra quando são copiados.
        func top(_ block: Int) -> CGFloat { 74 * s + (block % 2 == 0 ? 0 : 1) * (high + 14 * s) }
        return PinBoard(cell * CGFloat(Self.limit), 74 * s + high * 2 + 16 * s) {
            HStack(spacing: 0) {
                ForEach([("ptr", ""), ("len", "\(vec.count)"), ("cap", "\(vec.capacity)")], id: \.0) { name, value in
                    HStack(spacing: 5) {
                        CodeLabel(name, color: Theme.secondary, size: 12)
                        if value.isEmpty { Circle().fill(Theme.link).frame(width: 7, height: 7) } else { CodeLabel(value, size: 13, strong: true).contentTransition(.numericText()) }
                    }
                    .frame(width: 72 * s, height: 28 * s)
                    .overlay(alignment: .leading) { if name != "ptr" { Rectangle().fill(Theme.link.opacity(0.35)).frame(width: 1) } }
                }
            }
            .inkBox(Theme.link)
            .pin(0, 0)
            if vec.capacity > 0 {
                PointerArrow(from: CGPoint(x: 50 * s, y: 26 * s), to: CGPoint(x: 10 * s, y: top(current) - 3))
                    .stroke(Theme.link, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    .pin(CGRect(x: 0, y: 0, width: width, height: 1))
            } else {
                SmallLabel(lang.t("no block yet: an empty Vec asks for nothing", "ainda sem bloco: um Vec vazio não pede nada")).pin(0, 78 * s)
            }
            ForEach(Array(vec.blocks.enumerated()), id: \.offset) { index, capacity in
                let freed = index < current
                HStack(spacing: 0) {
                    ForEach(0..<capacity, id: \.self) { slot in
                        Color.clear.frame(width: cell).overlay(alignment: .leading) { if slot > 0 { Rectangle().fill(Theme.hairline).frame(width: 1) } }
                    }
                }
                .frame(height: high)
                .background { if freed { Hatching().stroke(Theme.fail.opacity(0.35), lineWidth: 1) } }
                .inkBox(freed ? Theme.fail : RustInk.data, lit: false, dashed: freed)
                .opacity(index >= current - (vec.justMoved ? 1 : 0) ? 1 : 0)
                .transition(.opacity)
                .pin(0, top(index))
            }
            if vec.justMoved, current > 0 {
                SmallLabel(lang.t("given back", "devolvido"), color: Theme.fail, strong: true)
                    .pin(cell * CGFloat(vec.blocks[current - 1]) + 8, top(current - 1) + high / 2, .leading)
            }
            ForEach(0..<vec.count, id: \.self) { item in
                let fresh = item == vec.count - 1
                CodeLabel("\(item + 1)", size: 11.5, strong: true)
                    .frame(width: cell - 4, height: high - 6)
                    .background((fresh ? RustInk.data : vec.justMoved ? RustInk.number : RustInk.data).opacity(fresh ? 0.45 : 0.22), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
                    .pin(CGFloat(item) * cell + 2, top(current) + 3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Vec with \(lang.many(vec.count, "item", "items", "item", "itens")) and room for \(vec.capacity)", "Vec com \(lang.many(vec.count, "item", "items", "item", "itens")) e lugar para \(vec.capacity)"))
    }

    // MARK: O custo de cada push

    private func bars(_ width: CGFloat) -> some View {
        let s = scale.figureScale
        let step = min(width / CGFloat(Self.limit), 30 * s), unit = 5.5 * s, floor = 74 * s
        return PinBoard(step * CGFloat(Self.limit), floor + 18 * s) {
            SmallLabel(lang.t("writes in each push", "escritas em cada push")).pin(0, 0)
            Rectangle().fill(Theme.hairline).pin(CGRect(x: 0, y: floor, width: step * CGFloat(Self.limit), height: 1))
            ForEach(0..<Self.limit, id: \.self) { push in
                let done = push < vec.count
                let copies = done ? vec.copies[push] : 0
                let x = CGFloat(push) * step
                SmallLabel("\(push + 1)", color: done ? Theme.text : Theme.tertiary).pin(x + step / 2, floor + 3, .top)
                Rectangle().fill(RustInk.data).pin(CGRect(x: x + step * 0.2, y: floor - (done ? unit : 0), width: step * 0.6, height: done ? unit : 0))
                Rectangle().fill(RustInk.number).pin(CGRect(x: x + step * 0.2, y: floor - unit * CGFloat(copies + 1), width: step * 0.6, height: unit * CGFloat(copies)))
                    .opacity(copies > 0 ? 1 : 0)
                if copies > 0 {
                    SmallLabel("\(copies + 1)", color: RustInk.number, strong: true).pin(x + step / 2, floor - unit * CGFloat(copies + 1) - 2, .bottom)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var note: String {
        if vec.count == 0 { return vec.reserved == 0 ? notes[0] : notes[1] }
        if vec.justMoved { return notes[2] }
        if vec.count == vec.capacity { return notes[3] }
        return vec.copied == 0 && vec.reserved > 0 ? notes[5] : notes[4]
    }

    private var notes: [String] {
        [
            lang.t("Each bar will be one `push`, and its height, how many items it had to write.", "Cada barra vai ser um `push`, e a altura dela, quantos itens ele teve de escrever."),
            lang.t("Nine places requested at once, before the first item.", "Nove lugares pedidos de uma vez, antes do primeiro item."),
            lang.t("There was no room. A block twice the size, all the items copied to it, and the old one given back.", "Não havia lugar. Um bloco com o dobro do tamanho, todos os itens copiados para ele, e o antigo devolvido."),
            lang.t("Full. The next `push` will have to change blocks.", "Cheio. O próximo `push` vai ter de trocar de bloco."),
            lang.t("There was room: one item written, and nothing else touched.", "Havia lugar: um item escrito, e mais nada foi tocado."),
            lang.t("There was room, and there will be until the ninth. No item has changed places.", "Havia lugar, e vai haver até o nono. Nenhum item mudou de lugar."),
        ]
    }
}

// MARK: - Os lugares do HashMap

/// Um mapa de brinquedo com oito lugares, em que o hash é a soma dos bytes da chave.
nonisolated struct ToyMap: Equatable {
    static let size = 8

    private(set) var keys: [String]

    init(_ keys: [String] = []) {
        self.keys = []
        for key in keys { insert(key) }
    }

    static func sum(_ key: String) -> Int { key.utf8.reduce(0) { $0 + Int($1) } }
    static func bucket(_ key: String) -> Int { sum(key) % size }

    func keys(in bucket: Int) -> [String] { keys.filter { Self.bucket($0) == bucket } }

    mutating func insert(_ key: String) {
        if !key.isEmpty, !keys.contains(key) { keys.append(key) }
    }

    /// Com quantas chaves a busca compara, e se achou.
    func search(_ key: String) -> (compared: Int, found: Bool) {
        let place = keys(in: Self.bucket(key))
        guard let index = place.firstIndex(of: key) else { return (place.count, false) }
        return (index + 1, true)
    }
}

private struct BucketsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var map: ToyMap?
    @State private var typed: String?
    @State private var searching = false

    private var fruits: [String] { lang == .pt ? ["banana", "maçã", "uva", "kiwi", "manga", "pera", "figo"] : ["banana", "apple", "grape", "mango", "peach", "kiwi", "pear"] }
    private var current: ToyMap { map ?? ToyMap(Array(fruits.prefix(3))) }
    private var key: String { typed ?? fruits[3] }

    var body: some View {
        VStack(spacing: 14) {
            FlowLayout(spacing: 6) {
                ForEach(fruits, id: \.self) { fruit in
                    Button { choose(fruit) } label: {
                        CodeLabel(fruit, color: fruit == key ? Theme.text : Theme.secondary, size: 12, strong: fruit == key)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .inkBox(fruit == key ? RustInk.text : Theme.tertiary, lit: fruit == key)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(fruit == key ? .isSelected : [])
                }
            }
            HStack(spacing: 8) {
                TextField(lang.t("another key", "outra chave"), text: Binding(get: { key }, set: { choose(String($0.prefix(12))) }))
                    .accessibilityLabel(lang.t("another key", "outra chave"))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 120 * scale.figureScale)
                Button(lang.t("Insert", "Inserir")) {
                    var next = current
                    next.insert(key)
                    (map, searching) = (next, false)
                }
                .disabled(key.isEmpty || current.keys.contains(key) || current.keys.count >= 9)
                Button(lang.t("Search", "Procurar")) { searching = true }.disabled(key.isEmpty)
            }
            .controlSize(.small)
            WithWidth { board(min($0, 560 * scale.figureScale)) }
                .moves(key, .smooth(duration: 0.3))
                .moves(current)
                .moves(searching, .smooth(duration: 0.3))
            HStack(spacing: 10) {
                ValueChip(name: lang.t("comparisons here", "comparações aqui"), value: searching ? "\(current.search(key).compared)" : "–", tint: RustInk.data)
                ValueChip(name: lang.t("in a list", "numa lista"), value: searching ? "\(current.keys.firstIndex(of: key).map { $0 + 1 } ?? current.keys.count)" : "–", tint: RustInk.number)
            }
            FigureNote(note, reserving: longest, lines: .center).frame(maxWidth: 560)
        }
    }

    private func choose(_ word: String) { (typed, searching) = (word, false) }

    private func board(_ width: CGFloat) -> some View {
        let s = scale.figureScale
        let row = 27 * s, left = min(width * 0.36, 170 * s), gap = 34 * s
        let bucket = ToyMap.bucket(key)
        func y(_ index: Int) -> CGFloat { CGFloat(index) * row }
        let middle = row * CGFloat(ToyMap.size) / 2
        let tint = searching ? (current.search(key).found ? Theme.pass : Theme.fail) : RustInk.text
        return PinBoard(width, row * CGFloat(ToyMap.size)) {
            VStack(spacing: 6) {
                CodeLabel(key.isEmpty ? " " : key, size: 15, strong: true)
                SmallLabel(lang.t("sum of the bytes", "soma dos bytes"))
                CodeLabel("\(ToyMap.sum(key)) % 8", size: 13)
                CodeLabel("= \(bucket)", color: tint, size: 17, strong: true).contentTransition(.numericText())
            }
            .frame(width: left, height: 108 * s)
            .inkBox(RustInk.text, lit: false)
            .pin(0, middle, .leading)
            PointerArrow(from: CGPoint(x: left + 3, y: middle), to: CGPoint(x: left + gap - 4, y: y(bucket) + row / 2), bend: gap * 0.6)
                .stroke(tint, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                .pin(CGRect(x: 0, y: 0, width: width, height: row * CGFloat(ToyMap.size)))
            ForEach(0..<ToyMap.size, id: \.self) { index in
                HStack(spacing: 8) {
                    CodeLabel("\(index)", color: index == bucket ? Theme.text : Theme.tertiary, size: 12, strong: index == bucket).frame(width: 14 * s)
                    ForEach(Array(current.keys(in: index).enumerated()), id: \.element) { place, stored in
                        entry(stored, at: place, compared: searching && index == bucket)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 7)
                .frame(width: width - left - gap, height: row - 3)
                .inkBox(index == bucket ? tint : Theme.tertiary, lit: index == bucket)
                .pin(left + gap, y(index) + 1.5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("\(key) goes to place \(bucket), which holds: ", "\(key) vai para o lugar \(bucket), que guarda: ") + (current.keys(in: bucket).isEmpty ? lang.t("nothing", "nada") : current.keys(in: bucket).joined(separator: ", ")))
    }

    private func entry(_ stored: String, at place: Int, compared: Bool) -> some View {
        let checked = compared && place < current.search(key).compared
        return HStack(spacing: 4) {
            CodeLabel(stored, size: 12)
            if checked {
                Image(systemName: stored == key ? "checkmark" : "xmark")
                    .font(Theme.scaled(9.5, scale: scale, maxFactor: 1.4, weight: .bold))
                    .foregroundStyle(stored == key ? Theme.pass : Theme.fail)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 1)
        .background(RustInk.data.opacity(0.2), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }

    private var note: String {
        guard !key.isEmpty else { return longest[0] }
        let bucket = ToyMap.bucket(key), others = current.keys(in: bucket).filter { $0 != key }
        guard searching else {
            if current.keys.contains(key) { return lang.t("`\(key)` is stored in place \(bucket).", "`\(key)` está guardada no lugar \(bucket).") }
            return others.isEmpty
                ? lang.t("The sum says place \(bucket), and it is empty.", "A conta diz lugar \(bucket), e ele está vazio.")
                : lang.t("The sum says place \(bucket), which `\(others[0])` already uses: a collision.", "A conta diz lugar \(bucket), que `\(others[0])` já usa: uma colisão.")
        }
        let result = current.search(key)
        if result.found {
            return result.compared == 1
                ? lang.t("Straight to place \(bucket), and the first key there is the right one.", "Direto ao lugar \(bucket), e a primeira chave de lá é a certa.")
                : lang.t("Straight to place \(bucket). The first key there is another one, and `==` is what tells them apart.", "Direto ao lugar \(bucket). A primeira chave de lá é outra, e é o `==` que separa as duas.")
        }
        return result.compared == 0
            ? lang.t("Place \(bucket) is empty: `None`, without comparing with anything.", "O lugar \(bucket) está vazio: `None`, sem comparar com nada.")
            : lang.t("Whoever is in place \(bucket) is not `\(key)`. The other places do not need to be looked at: `None`.", "Quem está no lugar \(bucket) não é `\(key)`. Os outros lugares nem precisam ser olhados: `None`.")
    }

    private var longest: [String] {
        [lang.t("Straight to place 4. The first key there is another one, and `==` is what tells them apart. The two of them.", "Quem está no lugar 4 não é `banana`. Os outros lugares nem precisam ser olhados: `None`. E mais nada.")]
    }
}
