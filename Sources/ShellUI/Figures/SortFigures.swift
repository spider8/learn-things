import LearnCore
import LearnUI
import SwiftUI

enum SortFigures: String, FigureGroup {
    case keys = "sort-keys"
    case groups = "group-count"
    case columns = "comm-columns"

    var body: some View {
        switch self {
        case .keys: SortKeysFigure()
        case .groups: GroupCountFigure()
        case .columns: CommFigure()
        }
    }
}

// MARK: The sort key

/// `sort -t,` with up to two keys, and who decided the order between each line and the next. The
/// test runs `sort`.
nonisolated struct KeySort: Sendable, Equatable {
    enum First: Int, CaseIterable, Sendable { case field, toEnd }
    enum Second: Int, CaseIterable, Sendable { case none, text, number, numberDown }
    enum Judge: Sendable, Equatable { case first, second, wholeLine }

    let lines: [String]
    let first: First
    let second: Second
    /// The indexes of `lines` in the order they come out.
    let order: [Int]
    let judges: [Judge]

    init(_ lines: [String], first: First, second: Second) {
        self.lines = lines
        self.first = first
        self.second = second
        let keys = lines.map { (one: Self.text($0, Self.span(first, in: $0)), two: Self.text($0, Self.field(4, in: $0))) }
        func compare(_ a: Int, _ b: Int) -> (less: Bool, judge: Judge) {
            if keys[a].one != keys[b].one { return (keys[a].one < keys[b].one, .first) }
            let x = keys[a].two, y = keys[b].two
            if second != .none, x != y {
                switch second {
                case .text: return (x < y, .second)
                case .number: return ((Int(x) ?? 0) < (Int(y) ?? 0), .second)
                default: return ((Int(x) ?? 0) > (Int(y) ?? 0), .second)
                }
            }
            return (lines[a] < lines[b], .wholeLine)
        }
        let order = lines.indices.sorted { compare($0, $1).less }
        self.order = order
        judges = zip(order, order.dropFirst()).map { compare($0, $1).judge }
    }

    var flags: String {
        let one = first == .field ? "-k2,2" : "-k2"
        let two = switch second {
        case .none: ""
        case .text: " -k4,4"
        case .number: " -k4,4n"
        case .numberDown: " -k4,4nr"
        }
        return one + two
    }

    static func span(_ first: First, in line: String) -> Range<Int> { first == .field ? field(2, in: line) : field(2, in: line).lowerBound..<line.count }
    static func field(_ number: Int, in line: String) -> Range<Int> { RecordSketch.split(line, comma: true)[number - 1] }
    private static func text(_ line: String, _ range: Range<Int>) -> String { String(Array(line)[range]) }

    /// Two regions' sales, in file order.
    static func sample(_ lang: AppLanguage) -> [String] {
        let north = lang.t("North", "Norte"), west = lang.t("Midwest", "Centro-Oeste")
        let pencil = lang.t("pencil", "lapis"), pen = lang.t("pen", "caneta"), notebook = lang.t("notebook", "caderno"), pouch = lang.t("pencil-case", "estojo")
        return ["2026-11-04,\(north),\(pencil),60,1.20", "2026-11-05,\(west),\(pen),35,2.50", "2026-11-10,\(north),\(notebook),9,18.90",
                "2026-11-11,\(west),\(pouch),4,24.00", "2026-11-15,\(north),\(pen),15,2.50", "2026-11-18,\(west),\(notebook),14,18.90"]
    }
}

private struct SortKeysFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var first = KeySort.First.toEnd
    @State private var second = KeySort.Second.numberDown

    var body: some View {
        let sketch = KeySort(KeySort.sample(lang), first: first, second: second)
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                FigurePicker(label: lang.t("First key", "Primeira chave"), selection: $first, options: [(.field, "-k2,2"), (.toEnd, "-k2")])
                FigurePicker(label: lang.t("Second key", "Segunda chave"), selection: $second, options: [(.none, lang.t("none", "nenhuma")), (.text, "-k4,4"), (.number, "-k4,4n"), (.numberDown, "-k4,4nr")])
            }
            ToolCommand("sort -t, \(sketch.flags)")
            MeasuredWidth { width in board(sketch, width) }
            FigureNote(note(sketch), reserving: [String(repeating: "a", count: 165)], lines: .center)
                .frame(maxWidth: 560)
        }
        .glides(sketch)
    }

    private func board(_ sketch: KeySort, _ width: CGFloat) -> some View {
        let unit = scale.figureScale, count = sketch.lines.count
        let longest = CGFloat(sketch.lines.map(\.count).max() ?? 1)
        let judge = 112 * unit, wide = width > 480 * unit
        // When narrow, who decided sits between the lines; when wide, beside them.
        let room = wide ? width - judge - 24 : width, size = min(13, (room - 4) / longest / 0.62 / unit)
        let line = max(size * unit, Theme.minimumSize) * 1.5, step = wide ? line + 12 * unit : line + 21 * unit
        let text = TextRail.advance(max(size * unit, Theme.minimumSize)) * longest
        let left = wide ? max((width - text - judge - 24) / 2, 0) : max((width - text) / 2, 0)
        let usesSecond = sketch.judges.contains(.second)
        return SpotBoard(width, step * CGFloat(count) - (wide ? 12 : 21) * unit) {
            ForEach(sketch.lines.indices, id: \.self) { index in
                let content = sketch.lines[index], place = CGFloat(sketch.order.firstIndex(of: index) ?? 0)
                TextRail(content, marks: [.init(id: 0, range: KeySort.span(sketch.first, in: content), tint: ToolInk.key),
                                          .init(id: 1, range: sketch.second == .none ? content.count..<content.count : KeySort.field(4, in: content), tint: sketch.second == .none ? .clear : ToolInk.kept, strong: usesSecond)],
                         width: text + 4, size: size)
                    .spot(left, place * step, .topLeading)
            }
            ForEach(sketch.judges.indices, id: \.self) { index in
                let y = step * CGFloat(index) + line + (step - line) / 2
                HStack(spacing: 5) {
                    if wide { JudgeBracket().stroke(tint(sketch.judges[index]), lineWidth: 1.5).frame(width: 7, height: step * 0.72) } else { Image(systemName: "arrow.up.arrow.down").font(.system(size: 9 * unit)).foregroundStyle(tint(sketch.judges[index])) }
                    ToolLabel(name(sketch.judges[index]), tint(sketch.judges[index]), strong: true).fixedSize()
                }
                .spot(wide ? left + text + 14 : width / 2, y, wide ? .leading : .center)
            }
        }
    }

    private func tint(_ judge: KeySort.Judge) -> Color {
        switch judge {
        case .first: ToolInk.key
        case .second: ToolInk.kept
        case .wholeLine: Theme.secondary
        }
    }

    private func name(_ judge: KeySort.Judge) -> String {
        switch judge {
        case .first: lang.t("first key", "1ª chave")
        case .second: lang.t("second key", "2ª chave")
        case .wholeLine: lang.t("whole line", "linha inteira")
        }
    }

    private func note(_ sketch: KeySort) -> String {
        if first == .toEnd, second != .none { return lang.t("The first key runs to the end of the line, and no two lines tie on it. The second key is never looked at: the order within each region is by product.", "A primeira chave vai até o fim da linha, e não há empate nela. A segunda nunca é consultada: dentro de cada região, a ordem é a do produto.") }
        if first == .toEnd { return lang.t("`-k2` starts at field 2 and runs to the end of the line. Within each region, the product decides.", "`-k2` começa no campo 2 e vai até o fim da linha. Dentro de cada região, quem decide é o produto.") }
        switch second {
        case .none: return lang.t("Within a region the key ties. With no other key, `sort` breaks the tie with the whole line, which starts with the date.", "Dentro de uma região a chave empata. Sem outra chave, o `sort` desempata pela linha inteira, que começa pela data.")
        case .text: return lang.t("The second key breaks the ties, but as text: `15` comes before `9`, because `1` comes before `9`.", "A segunda chave desempata, mas como texto: `15` vem antes de `9`, porque `1` vem antes de `9`.")
        case .number: return lang.t("With `n`, the second key is compared as a number, smallest first.", "Com o `n`, a segunda chave é comparada como número, do menor para o maior.")
        case .numberDown: return lang.t("With `nr`, the largest quantity of each region comes first. The `r` applies only to this key.", "Com `nr`, a maior quantidade de cada região vem primeiro. O `r` vale só para esta chave.")
        }
    }
}

private struct JudgeBracket: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        }
    }
}

// MARK: uniq

/// `uniq` line by line: only the previous one stays in memory. The test compares with the Mac's `uniq`.
nonisolated struct NeighborCount: Sendable, Equatable {
    enum Mode: Int, CaseIterable, Sendable { case plain, count, repeated, single }
    struct Step: Sendable, Equatable {
        /// The stored line and how many times in a row it has appeared.
        var kept: String?
        var times: Int
        var printed: Int
        /// Whether the line read equals the stored one; nil on the first step and on the last.
        var same: Bool?
    }

    /// The line indexes, in the order they arrive.
    let order: [Int]
    let output: [String]
    let steps: [Step]

    init(_ lines: [String], sorted: Bool, mode: Mode) {
        let order = sorted ? lines.indices.sorted { (lines[$0], $0) < (lines[$1], $1) } : Array(lines.indices)
        var kept: String?, times = 0, output: [String] = [], steps = [Step(kept: nil, times: 0, printed: 0)]
        func flush() {
            guard let kept else { return }
            switch mode {
            case .plain: output.append(kept)
            case .count: output.append("\(times) \(kept)")
            case .repeated: if times > 1 { output.append(kept) }
            case .single: if times == 1 { output.append(kept) }
            }
        }
        for index in order {
            let same = kept.map { $0 == lines[index] }
            if same == true { times += 1 } else { flush(); kept = lines[index]; times = 1 }
            steps.append(Step(kept: kept, times: times, printed: output.count, same: same))
        }
        flush()
        steps.append(Step(kept: nil, times: 0, printed: output.count))
        self.order = order
        self.output = output
        self.steps = steps
    }

    static let commands = ["uniq", "uniq -c", "uniq -d", "uniq -u"]
    static func sample(_ lang: AppLanguage) -> [String] { TallySketch.sales(lang).prefix(8).map(\.region) }
}

private struct GroupCountFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var sorted = false
    @State private var mode = NeighborCount.Mode.count

    var body: some View {
        let lines = NeighborCount.sample(lang), sketch = NeighborCount(lines, sorted: sorted, mode: mode)
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                Toggle(lang.t("sort first", "sort antes"), isOn: $sorted).toggleStyle(.namedSwitch).figureControls()
                FigurePicker(label: "uniq", selection: $mode, options: NeighborCount.Mode.allCases.map { ($0, ["uniq", "-c", "-d", "-u"][$0.rawValue]) })
            }
            ToolCommand((sorted ? "sort | " : "") + NeighborCount.commands[mode.rawValue])
            FigureSteps(notes: sketch.steps.indices.map { note($0, sketch, lines) }, pace: .milliseconds(1300)) { step in
                MeasuredWidth { width in board(step, sketch, lines, min(width, 620 * scale.figureScale)) }
            }
        }
        .glides(sorted)
        .glides(mode)
    }

    private func board(_ step: Int, _ sketch: NeighborCount, _ lines: [String], _ width: CGFloat) -> some View {
        let unit = scale.figureScale, row = 25 * unit, head = 20 * unit, now = sketch.steps[step]
        // When narrow, the memory sits below both columns.
        let wide = width > 440 * unit, tall = head + row * CGFloat(lines.count)
        let chip = min(118 * unit, width * 0.42), outX = wide ? width - chip - 14 * unit : width - chip, center = wide ? (chip + outX) / 2 : width * 0.3
        let memory = CGRect(x: center - 62 * unit, y: wide ? head + row * 2.6 : tall + 30 * unit, width: 124 * unit, height: 58 * unit)
        let slot = { (place: Int) in head + row * (CGFloat(place) + 0.5) }
        return SpotBoard(width, wide ? tall : memory.maxY + 2) {
            ToolLabel(lang.t("lines arriving", "linhas que chegam")).fixedSize().spot(0, 0)
            ToolLabel(lang.t("output", "saída")).fixedSize().spot(outX, 0)
            Color.clear.toolBox(ToolInk.goesOut, lit: false).spot(CGRect(x: outX - 8, y: head - 1, width: width - outX + 8, height: row * CGFloat(lines.count) + 1))
            ToolLabel(lang.t("uniq remembers", "o uniq lembra"), ToolInk.kept, strong: true).fixedSize().spot(center, memory.minY - 5, .bottom)
            Color.clear.toolBox(ToolInk.kept, lit: now.kept != nil, dashed: now.kept == nil).spot(memory)
            ToolText(now.kept.map { "\($0)" } ?? "—", now.kept == nil ? Theme.tertiary : Theme.text, weight: .semibold).spot(center, memory.minY + 19 * unit, .center)
            ToolText(now.kept == nil ? "" : "×\(now.times)", ToolInk.kept, size: 15, weight: .bold).spot(center, memory.minY + 40 * unit, .center)
            if let same = now.same {
                HStack(spacing: 4) {
                    Image(systemName: same ? "equal.circle.fill" : "notequal").foregroundStyle(same ? ToolInk.goesOut : ToolInk.now)
                    ToolLabel(same ? lang.t("same: adds 1", "igual: soma 1") : lang.t("different: replaces", "diferente: troca"), same ? ToolInk.goesOut : ToolInk.now, strong: true).fixedSize()
                }
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .spot(wide ? center : memory.maxX + 12, wide ? memory.maxY + 7 : memory.midY, wide ? .top : .leading)
            }
            ForEach(lines.indices, id: \.self) { index in
                let place = sketch.order.firstIndex(of: index) ?? 0, isNow = place == step - 1, done = place < step - 1 || step > lines.count
                ToolText(lines[index], isNow ? Theme.text : done ? Theme.tertiary : Theme.text)
                    .frame(width: chip, height: row - 5)
                    .toolBox(isNow ? ToolInk.now : Theme.tertiary, lit: isNow)
                    .opacity(done ? 0.45 : 1)
                    .spot(isNow ? 8 : 0, slot(place), .leading)
            }
            ForEach(sketch.output.indices, id: \.self) { index in
                let out = index < now.printed
                ToolText(sketch.output[index], out && index == now.printed - 1 && (step == 0 || sketch.steps[step - 1].printed < now.printed) ? ToolInk.goesOut : Theme.text)
                    .opacity(out ? 1 : 0)
                    .spot(out ? outX : center - 40 * unit, out ? slot(index) : memory.minY + 19 * unit, .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Output: ", "Saída: ") + (now.printed == 0 ? lang.t("nothing yet", "nada ainda") : sketch.output.prefix(now.printed).joined(separator: ", ")))
    }

    private func note(_ step: Int, _ sketch: NeighborCount, _ lines: [String]) -> String {
        let now = sketch.steps[step]
        if step == 0 { return sorted ? lang.t("`sort` has put equal lines side by side. `uniq` hasn't read anything yet.", "O `sort` pôs as linhas iguais lado a lado. O `uniq` ainda não leu nada.") : lang.t("The regions of the first 8 sales, in the order of the file. `uniq` remembers a single line.", "As regiões das 8 primeiras vendas, na ordem do arquivo. O `uniq` só lembra uma linha.") }
        if step == sketch.steps.count - 1 {
            let count = sketch.output.count
            if mode == .plain || mode == .count {
                return sorted ? lang.t("\(count) lines came out, one per region: every repeat was next to its equal.", "Saíram \(count) linhas, uma por região: cada repetida estava ao lado da igual.")
                    : lang.t("\(count) lines came out for 5 regions. No repeat was next to its equal, so `uniq` missed them all.", "Saíram \(count) linhas para 5 regiões. Nenhuma repetida estava ao lado da igual, e o `uniq` não viu nenhuma.")
            }
            return mode == .repeated ? (count == 0 ? lang.t("Nothing came out: for `uniq`, no line repeated.", "Não saiu nada: para o `uniq`, nenhuma linha se repetiu.") : lang.t("Only the regions that repeat came out: \(count).", "Saíram só as regiões que se repetem: \(count)."))
                : sorted ? lang.t("Only the regions with a single sale came out: \(count).", "Saíram só as regiões com uma venda: \(count).") : lang.t("All \(count) lines came out as if they were unique, repeats included.", "Saíram as \(count) linhas como se fossem únicas, com as repetidas no meio.")
        }
        let line = lines[sketch.order[step - 1]]
        guard let same = now.same else { return lang.t("The first line: there is nothing to compare it with. `uniq` keeps it.", "A primeira linha: não há com o que comparar. O `uniq` a guarda.") }
        if same { return lang.t("`\(line)` is equal to the one it remembers: it only adds 1.", "`\(line)` é igual à que ele lembra: só soma 1.") }
        let before = lines[sketch.order[step - 2]], seen = sketch.order.prefix(step - 2).contains { lines[$0] == line }
        return seen ? lang.t("`\(line)` has already gone by, but `uniq` only remembers `\(before)`: it starts again from 1.", "`\(line)` já passou por aqui, mas o `uniq` só lembra `\(before)`: recomeça do 1.")
            : lang.t("`\(line)` is different from `\(before)`: the group of `\(before)` is over, and `\(line)` takes its place.", "`\(line)` é diferente de `\(before)`: o grupo de `\(before)` acabou, e `\(line)` toma o lugar.")
    }
}

// MARK: comm

/// `comm` of two sorted lists: each name's column and the text that comes out. The test runs `comm`.
nonisolated struct CommSketch: Sendable, Equatable {
    static let names = ["ana", "bruno", "carla", "davi", "eva"]

    let first: Set<Int>
    let second: Set<Int>
    /// The hidden columns, from 1 to 3.
    let hidden: Set<Int>

    func column(_ name: Int) -> Int? {
        switch (first.contains(name), second.contains(name)) {
        case (true, true): 3
        case (true, false): 1
        case (false, true): 2
        case (false, false): nil
        }
    }

    /// How many tabs come before the column: one per column to the left that isn't hidden.
    func tabs(_ column: Int) -> Int { (1..<column).count { !hidden.contains($0) } }

    var output: [String] {
        Self.names.indices.compactMap { name in
            guard let column = column(name), !hidden.contains(column) else { return nil }
            return String(repeating: "\t", count: tabs(column)) + Self.names[name]
        }
    }

    var flags: String { hidden.isEmpty ? "" : " -" + hidden.sorted().map(String.init).joined() }
}

private struct CommFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var first: Set<Int> = [0, 1, 2]
    @State private var second: Set<Int> = [1, 2, 3]
    @State private var hidden: Set<Int> = []

    var body: some View {
        let sketch = CommSketch(first: first, second: second, hidden: hidden)
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 7) {
                list("a.txt", $first, ToolInk.part(0))
                list("b.txt", $second, ToolInk.part(1))
            }
            HStack(spacing: 8) {
                ForEach(1...3, id: \.self) { column in
                    ToolOption("-\(column)", Binding { hidden.contains(column) } set: { on in if on { hidden.insert(column) } else { hidden.remove(column) } })
                }
                ToolCommand("comm\(sketch.flags) a.txt b.txt")
            }
            MeasuredWidth { width in board(sketch, min(width, 480 * scale.figureScale)) }
            FigureNote(note(sketch), reserving: [String(repeating: "a", count: 140)], lines: .center)
                .frame(maxWidth: 540)
        }
        .glides(sketch)
    }

    private func list(_ file: String, _ names: Binding<Set<Int>>, _ tint: Color) -> some View {
        HStack(spacing: 6) {
            ToolText(file, tint, size: 12, weight: .semibold)
            ForEach(CommSketch.names.indices, id: \.self) { name in
                let isIn = names.wrappedValue.contains(name)
                Button {
                    if isIn { names.wrappedValue.remove(name) } else { names.wrappedValue.insert(name) }
                } label: {
                    ToolText(CommSketch.names[name], isIn ? Theme.text : Theme.tertiary)
                        .padding(.horizontal, 6)
                        .frame(minHeight: 24 * scale.figureScale)
                        .toolBox(isIn ? tint : Theme.tertiary, lit: isIn, dashed: !isIn)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(CommSketch.names[name]), \(file)")
                .accessibilityValue(isIn ? lang.t("in the list", "na lista") : lang.t("not in the list", "fora da lista"))
            }
        }
    }

    private func tint(_ column: Int) -> Color { [ToolInk.part(0), ToolInk.part(1), ToolInk.kept][column - 1] }

    private func board(_ sketch: CommSketch, _ width: CGFloat) -> some View {
        let unit = scale.figureScale, head = 40 * unit, row = 24 * unit, column = width / 3, names = CommSketch.names
        let titles = [lang.t("only in a.txt", "só em a.txt"), lang.t("only in b.txt", "só em b.txt"), lang.t("in both", "nos dois")]
        // One row per name that is in some list, with the hidden ones left out of the count.
        let shown = names.indices.filter { name in sketch.column(name).map { !sketch.hidden.contains($0) } ?? false }
        let x = { (number: Int) in column * CGFloat(sketch.tabs(number)) }
        return SpotBoard(width, head + row * CGFloat(names.count) + 6) {
            Color.clear.toolBox(ToolInk.goesOut, lit: false).spot(CGRect(x: 0, y: 0, width: width, height: head + row * CGFloat(names.count) + 6))
            ForEach(1...3, id: \.self) { number in
                VStack(alignment: .leading, spacing: 1) {
                    ToolText("\(number)", tint(number), size: 13, weight: .bold)
                    ToolLabel(titles[number - 1], tint(number)).fixedSize()
                }
                .opacity(sketch.hidden.contains(number) ? 0 : 1)
                .spot(x(number) + 10, 5)
            }
            ForEach(names.indices, id: \.self) { name in
                let number = sketch.column(name), visible = shown.contains(name)
                ToolText(names[name], size: 13)
                    .padding(.horizontal, 7)
                    .frame(height: row - 4)
                    .toolBox(number.map(tint) ?? Theme.tertiary)
                    .opacity(visible ? 1 : 0)
                    .spot(x(number ?? 1) + 8, head + row * (CGFloat(shown.firstIndex(of: name) ?? name) + 0.5), .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(shown.map { "\(names[$0]): \(titles[(sketch.column($0) ?? 1) - 1])" }.joined(separator: ", "))
    }

    private func note(_ sketch: CommSketch) -> String {
        switch hidden.sorted() {
        case []: return lang.t("All three columns, with tabs between them. A name in the second column has one tab before it, and one in the third has two.", "As três colunas, separadas por tabs. Um nome da segunda coluna tem um tab na frente, e um da terceira tem dois.")
        case [1, 2]: return lang.t("`-12` hides the first two: what's left is what the lists have in common, with no tab in front.", "`-12` esconde as duas primeiras: sobra o que as listas têm em comum, sem tab na frente.")
        case [2, 3]: return lang.t("`-23` leaves only what is in `a.txt` and is missing from `b.txt`.", "`-23` deixa só o que está em `a.txt` e falta em `b.txt`.")
        case [1, 3]: return lang.t("`-13` leaves only what is in `b.txt` and is missing from `a.txt`.", "`-13` deixa só o que está em `b.txt` e falta em `a.txt`.")
        case [1, 2, 3]: return lang.t("With the three columns hidden, nothing comes out.", "Com as três colunas escondidas, não sai nada.")
        default: return lang.t("The options hide, they don't pick. The columns that are left move over, because the tab of the hidden one goes away too.", "As opções escondem, não escolhem. As colunas que sobram andam, porque o tab da escondida some junto.")
        }
    }
}
