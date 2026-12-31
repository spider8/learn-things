import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// A heap page to scale, 512 bytes per row: the pointers go down from the top, the tuples come up
/// from the end. Choosing a header field highlights what it measures.
struct HeapHeaderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var number = 12
    @State private var page = PageHeader.last
    @State private var field = Field.lower

    private enum Field: CaseIterable { case lower, upper, free, special, flags, ctid }
    /// Inserting turns off the flag the setup's `VACUUM` turned on.
    private var touched: Bool { page != (number == 0 ? .full : .last) }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Page of accounts", "Página de accounts"), selection: Binding { number } set: { new in
                number = new
                page = new == 0 ? .full : .last
            }, options: [(0, lang.t("Page 0 of accounts", "Página 0 de accounts")), (12, lang.t("Page 12", "Página 12"))])
            FlowLayout(spacing: 6) {
                ForEach(Field.allCases, id: \.self) { option in chip(option) }
            }
            drawing
            FlowLayout(spacing: 14) {
                FigureKey(swatch: .fill(Self.header), text: lang.t("header", "cabeçalho"))
                FigureKey(swatch: .fill(Self.pointers), text: "line pointers")
                FigureKey(swatch: .dashed(Theme.secondary), text: lang.t("free", "livre"))
                FigureKey(swatch: .fill(Self.tuples), text: lang.t("tuples", "tuplas"))
            }
            FigureNote(note(field), reserving: Field.allCases.map(note), lines: .center).frame(maxWidth: 560)
            FlowLayout(spacing: 8) {
                Button(lang.t("Insert a row", "Inserir uma linha")) { page.insert() }
                Button(lang.t("Insert 10", "Inserir 10")) { for _ in 0..<10 { page.insert() } }
            }
            .buttonStyle(.bordered)
            .figureControls()
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            .disabled(!page.fits)
        }
    }

    private static let header = TokenPalette.keyword, pointers = TokenPalette.identifier, tuples = TokenPalette.type

    private func name(_ field: Field) -> String {
        switch field {
        case .lower: "lower"
        case .upper: "upper"
        case .free: "upper − lower"
        case .special: "special"
        case .flags: "flags"
        case .ctid: "ctid"
        }
    }

    private func value(_ field: Field) -> String {
        switch field {
        case .lower: "\(page.lower)"
        case .upper: "\(page.upper)"
        case .free: "\(page.free)"
        case .special: "\(PageHeader.size)"
        case .flags: touched ? "0" : "4"
        case .ctid: "(\(number),3)"
        }
    }

    private func chip(_ option: Field) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous), on = option == field
        return Button { field = option } label: {
            HStack(spacing: 6) {
                Text(name(option)).foregroundStyle(Theme.secondary)
                Text(verbatim: value(option)).fontWeight(.semibold).foregroundStyle(Theme.text)
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(on ? Theme.selection : Theme.fill, in: shape)
            .overlay(shape.strokeBorder(on ? Theme.text.opacity(0.5) : Theme.hairline))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: the page

    private var drawing: some View {
        let perRow = 512, s = scale.figureScale, width = 330 * s, row = 13 * s, gap: CGFloat = 2
        let page = page, field = field
        return Canvas { context, _ in
            let scale = width / CGFloat(perRow)
            func rects(_ from: Int, _ to: Int) -> [CGRect] {
                var found: [CGRect] = [], at = from
                while at < to {
                    let line = at / perRow, end = min(to, (line + 1) * perRow)
                    found.append(CGRect(x: CGFloat(at % perRow) * scale, y: CGFloat(line) * (row + gap), width: CGFloat(end - at) * scale, height: row))
                    at = end
                }
                return found
            }
            func fill(_ from: Int, _ to: Int, _ color: Color, inset: CGFloat = 0) {
                for rect in rects(from, to) { context.fill(Path(rect.insetBy(dx: min(inset, rect.width / 3), dy: 0)), with: .color(color)) }
            }
            func level(_ lit: Bool) -> Double { lit ? 0.85 : 0.35 }

            fill(0, PageHeader.bytes, Self.header.opacity(level(field == .flags)), inset: 0.5)
            for number in 1...page.pointers {
                let start = PageHeader.bytes + (number - 1) * PageHeader.pointer
                fill(start, start + PageHeader.pointer, Self.pointers.opacity(level(field == .lower || field == .ctid && number == 3)), inset: 0.4)
                let tuple = page.offset(ofTuple: number)
                fill(tuple, tuple + PageHeader.tuple, Self.tuples.opacity(level(field == .upper || field == .ctid && number == 3)), inset: 0.7)
            }
            for rect in rects(page.lower, page.upper) {
                let shape = Path(rect.insetBy(dx: 0.5, dy: 0.5))
                if field == .free { context.fill(shape, with: .color(Theme.pass.opacity(0.35))) }
                context.stroke(shape, with: .color(field == .free ? Theme.pass : Theme.tertiary.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
            let mark: Int? = switch field { case .lower: page.lower; case .upper: page.upper; case .special: PageHeader.size; default: nil }
            if let mark {
                // The end of the page is the right edge of the last row.
                let line = mark == PageHeader.size ? mark / perRow - 1 : mark / perRow
                let x = CGFloat(mark - line * perRow) * scale, y = CGFloat(line) * (row + gap)
                context.fill(Path(CGRect(x: min(x, width - 2.5) - (x == 0 ? 0 : 1), y: y - 2, width: 2.5, height: row + 4)), with: .color(Theme.text))
            }
        }
        .frame(width: width, height: 16 * (row + gap))
        .accessibilityElement()
        .accessibilityLabel(lang.t("Page \(number) of accounts", "Página \(number) de accounts"))
        .accessibilityValue(lang.t("\(lang.many(page.pointers, "line pointer", "line pointers", "line pointer", "line pointers")), \(page.free) \(lang.noun(page.free, "byte", "bytes", "byte livre", "bytes livres")) free", "\(lang.many(page.pointers, "line pointer", "line pointers", "line pointer", "line pointers")), \(page.free) \(lang.noun(page.free, "byte", "bytes", "byte livre", "bytes livres"))"))
    }

    private func note(_ field: Field) -> String {
        let count = page.pointers
        switch field {
        case .lower:
            return lang.t("`lower` is where the line pointers end: 24 of header plus \(lang.many(count, "pointer", "pointers", "ponteiro", "ponteiros")) of 4 bytes. Each row inserted pushes it 4 to the right.",
                          "`lower` é onde os line pointers acabam: 24 do cabeçalho mais \(lang.many(count, "pointer", "pointers", "ponteiro", "ponteiros")) de 4 bytes. Cada linha inserida o empurra 4 para a direita.")
        case .upper:
            return lang.t("`upper` is where the tuples begin. The first one is at the end of the page, and each new one goes right before the previous: `upper` moves 48 to the left.",
                          "`upper` é onde as tuplas começam. A primeira fica no fim da página, e cada nova vai logo antes da anterior: `upper` anda 48 para a esquerda.")
        case .free:
            return page.fits
                ? lang.t("\(page.free) free bytes. A row asks for 52 here: 48 of the tuple and 4 of its pointer.", "\(page.free) bytes livres. Uma linha pede 52 aqui: 48 da tupla e 4 do ponteiro dela.")
                : lang.t("\(page.free) free bytes, and a row asks for 52: the page is full. The next `INSERT` goes to another one.", "\(page.free) bytes livres, e uma linha pede 52: a página está cheia. O próximo `INSERT` vai para outra.")
        case .special:
            return lang.t("`special` is the end of the page: a heap keeps nothing there. In a B-tree page it is 8176, and the last 16 bytes hold the neighbors and the level.",
                          "`special` é o fim da página: um heap não guarda nada ali. Numa página de B-tree ele é 8176, e os últimos 16 bytes guardam as vizinhas e o nível.")
        case .flags:
            return touched
                ? lang.t("The new row isn't visible to everyone yet, so the `INSERT` cleared the 4. Only the next `VACUUM` puts it back.",
                         "A linha nova ainda não é visível para todos, então o `INSERT` apagou o 4. Só o próximo `VACUUM` o põe de volta.")
                : lang.t("`flags` is in the header, and 4 is `PD_ALL_VISIBLE`: every transaction sees every row on this page. The `VACUUM` of the setup set it.",
                         "`flags` fica no cabeçalho, e 4 é `PD_ALL_VISIBLE`: toda transação vê todas as linhas desta página. O `VACUUM` do setup o ligou.")
        case .ctid:
            return lang.t("The `ctid` `(\(number),3)` is page \(number), line pointer 3. The pointer says where the tuple is, and only it changes if the tuple moves inside the page.",
                          "O `ctid` `(\(number),3)` é a página \(number), line pointer 3. O ponteiro diz onde a tupla está, e só ele muda se a tupla andar dentro da página.")
        }
    }
}

/// The free space map's tree of maximums. The user asks for bytes and the search goes down the side
/// that works; changing a leaf changes the maximums up to the top.
struct FreeSpaceTreeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var tree = FreeSpaceTree.demo
    @State private var bytes = 5_000

    private static let values = [0, 40, 83, 194]

    var body: some View {
        let category = FreeSpaceTree.category(bytes: bytes)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Bytes the tuple needs", "Bytes que a tupla pede"), selection: $bytes, options: [2_000, 5_000, 7_000].map {
                ($0, lang.t("I need \(lang.number($0)) bytes", "Preciso de \(lang.number($0)) bytes"))
            })
            drawing(category)
            FigureNote(note(category), reserving: [longest], lines: .center).frame(maxWidth: 560)
            Button(lang.t("Back to the values of vis_demo", "Voltar aos valores de vis_demo")) { change { tree = .demo } }
                .figureControls()
                .disabled(tree == .demo)
        }
    }

    private func change(_ edit: () -> Void) { withAnimation(still ? nil : .smooth(duration: 0.4), edit) }

    private func drawing(_ category: Int) -> some View {
        let s = min(scale, 1.15), size = CGSize(width: 344 * s, height: 236 * s), path = tree.path(for: category), found = tree.page(for: category)
        let step = size.width / CGFloat(FreeSpaceTree.leaves)
        func center(_ node: Int) -> CGPoint {
            let level = (node + 1).bitWidth - (node + 1).leadingZeroBitCount - 1, first = (1 << level) - 1
            let across = size.width / CGFloat(1 << level)
            return CGPoint(x: across * (CGFloat(node - first) + 0.5), y: CGFloat(level) * 48 * s + 14 * s)
        }
        return ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                for node in 1..<tree.nodes.count {
                    let parent = (node - 1) / 2, lit = path.contains(node) && path.contains(parent)
                    var line = Path()
                    line.move(to: center(parent))
                    line.addLine(to: center(node))
                    context.stroke(line, with: .color(lit ? Theme.pass : Theme.tertiary.opacity(0.45)), lineWidth: lit ? 2 : 1)
                }
            }
            ForEach(tree.nodes.indices, id: \.self) { node in
                let leaf = node >= FreeSpaceTree.leaves - 1, page = node - FreeSpaceTree.leaves + 1, at = center(node)
                let width = leaf ? step - 2 : 30 * s
                Group {
                    if leaf, page < tree.pages {
                        Button { cycle(page) } label: { cell(node, width: width, lit: path.contains(node), leaf: true) }
                            .buttonStyle(.plain)
                            .help(lang.t("Change the free space of page \(page)", "Mudar o espaço livre da página \(page)"))
                            .accessibilityLabel(lang.t("Page \(page), \(tree.nodes[node])", "Página \(page), \(tree.nodes[node])"))
                    } else {
                        cell(node, width: width, lit: path.contains(node), leaf: leaf).accessibilityHidden(true)
                    }
                }
                .position(at)
            }
            ForEach(0..<tree.pages, id: \.self) { page in
                Text("\(page)")
                    .font(Theme.scaled(10, scale: s, weight: found == page ? .bold : .regular, design: .monospaced))
                    .foregroundStyle(found == page ? Theme.pass : Theme.secondary)
                    .position(x: (CGFloat(page) + 0.5) * step, y: 4 * 48 * s + 36 * s)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func cell(_ node: Int, width: CGFloat, lit: Bool, leaf: Bool) -> some View {
        let s = min(scale, 1.15), shape = RoundedRectangle(cornerRadius: 4, style: .continuous), tint = lit ? Theme.pass : TokenPalette.identifier
        return Text("\(tree.nodes[node])")
            .font(Theme.scaled(leaf ? 10 : 11.5, scale: s, weight: lit ? .bold : .medium, design: .monospaced))
            .kerning(leaf ? -0.6 : 0)
            .foregroundStyle(tree.nodes[node] == 0 ? Theme.tertiary : Theme.text)
            .fixedSize()
            .frame(width: width, height: 23 * s)
            .background(tint.opacity(lit ? 0.35 : 0.14), in: shape)
            .background(Theme.panel, in: shape)
            .overlay(shape.strokeBorder(tint.opacity(lit ? 0.95 : 0.4)))
            .contentShape(shape)
    }

    private func cycle(_ page: Int) {
        let now = tree.nodes[FreeSpaceTree.node(ofPage: page)], index = Self.values.firstIndex(of: now) ?? 0
        change { tree.set(page, to: Self.values[(index + 1) % Self.values.count]) }
    }

    private var longest: String {
        lang.t("5,000 bytes are 157 units of 32. The top says 194, so there is a page: at each node the search goes to a side that has it. It reaches page 12. Tap a leaf to change its space.",
               "5.000 bytes são 157 unidades de 32. O topo diz 194, então há uma página: em cada nó, a busca vai para um lado que sirva. Chega à página 12. Toque numa folha para mudar o espaço dela.")
    }

    private func note(_ category: Int) -> String {
        let need = lang.t("\(lang.number(bytes)) bytes are \(lang.many(category, "unit", "units", "unidade", "unidades")) of 32.", "\(lang.number(bytes)) bytes são \(lang.many(category, "unit", "units", "unidade", "unidades")) de 32.")
        guard let page = tree.page(for: category) else {
            return need + " " + lang.t("The top says \(tree.nodes[0]): no page has it. The answer comes from a single number, and the `INSERT` asks for a new page.",
                                       "O topo diz \(tree.nodes[0]): nenhuma página tem. A resposta sai de um número só, e o `INSERT` pede uma página nova.")
        }
        return need + " " + lang.t("The top says \(tree.nodes[0]), so there is a page: at each node the search goes to a side that has it. It reaches page \(page). Tap a leaf to change its space.",
                                   "O topo diz \(tree.nodes[0]), então há uma página: em cada nó, a busca vai para um lado que sirva. Chega à página \(page). Toque numa folha para mudar o espaço dela.")
    }
}
