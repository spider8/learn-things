import LearnCore
import LearnUI
import SwiftUI

enum AwkFigures: String, FigureGroup {
    case fields = "awk-fields"
    case accumulate = "awk-accumulate"

    var body: some View {
        switch self {
        case .fields: AwkFieldsFigure()
        case .accumulate: AwkAccumulateFigure()
        }
    }
}

// MARK: A linha e os campos

/// Um registro do `awk`: como a linha é cortada, e o que `$0` vale depois de mexer num campo. O teste roda o `awk`.
nonisolated struct RecordSketch: Sendable, Equatable {
    enum Action: Int, CaseIterable, Sendable { case read, assign, rebuild }

    let line: String
    let comma: Bool
    let semicolon: Bool
    let action: Action
    let number: Int
    /// Onde cada campo está na linha que chegou.
    let slices: [Range<Int>]
    private(set) var fields: [String]
    private(set) var rebuilt = false
    private(set) var record: String

    /// - comma: `-F,`. Sem ele, qualquer sequência de espaços separa, e os do começo não contam.
    init(_ line: String, comma: Bool, semicolon: Bool, action: Action, number: Int) {
        self.line = line
        self.comma = comma
        self.semicolon = semicolon
        self.action = action
        self.number = number
        slices = Self.split(line, comma: comma)
        let chars = Array(line)
        fields = slices.map { String(chars[$0]) }
        record = line
        if action == .rebuild || (action == .assign && number > 0) {
            let at = action == .rebuild ? 1 : number
            while fields.count < at { fields.append("") }
            if action == .assign { fields[at - 1] = "x" }
            record = fields.joined(separator: semicolon ? ";" : " ")
            rebuilt = true
        } else if action == .assign {
            // Trocar o `$0` corta a linha nova em campos.
            record = "x"
            fields = ["x"]
        }
    }

    static func split(_ line: String, comma: Bool) -> [Range<Int>] {
        let chars = Array(line)
        guard !chars.isEmpty else { return [] }
        var slices: [Range<Int>] = [], from = 0
        for index in 0...chars.count where index == chars.count || chars[index] == (comma ? "," : " ") {
            if comma || index > from { slices.append(from..<index) }
            from = index + 1
        }
        return slices
    }

    /// O valor de `$n` antes de imprimir: vazio, além do último.
    var value: String { number == 0 ? record : number <= fields.count ? fields[number - 1] : "" }

    var command: String {
        let statement = switch action {
        case .read: "v = $\(number); "
        case .assign: "$\(number) = \"x\"; "
        case .rebuild: "$1 = $1; "
        }
        return "awk \(comma ? "-F, " : "")\(semicolon ? "-v OFS=';' " : "")'{ \(statement)print }'"
    }

    /// Os campos dentro do registro remontado.
    var pieces: [Range<Int>] {
        guard rebuilt else { return record == line ? slices : [0..<record.count] }
        var at = 0
        return fields.map { field in
            defer { at += field.count + 1 }
            return at..<at + field.count
        }
    }

    static func sample(comma: Bool, _ lang: AppLanguage) -> String { comma ? lang.t("2026-11-02,South,notebook,12,18.90", "2026-11-02,Sul,caderno,12,18.90") : "  ana   8.5 7.0  9.0" }
}

private struct AwkFieldsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var comma = true
    @State private var semicolon = true
    @State private var action = RecordSketch.Action.read
    @State private var number = 2
    @State private var typed: String?

    var body: some View {
        let sketch = RecordSketch(typed ?? RecordSketch.sample(comma: comma, lang), comma: comma, semicolon: semicolon, action: action, number: number)
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                FigurePicker(label: lang.t("Separator", "Separador"), selection: Binding { comma } set: { comma = $0; typed = nil }, options: [(true, "-F,"), (false, lang.t("spaces", "espaços"))])
                FigurePicker(label: lang.t("Action", "Ação"), selection: $action, options: [(.read, lang.t("read $\(number)", "ler $\(number)")), (.assign, "$\(number) = \"x\""), (.rebuild, "$1 = $1")])
                ToolOption("OFS=';'", $semicolon)
            }
            FlowLayout(spacing: 14) {
                ToolField(lang.t("line", "linha"), Binding { sketch.line } set: { typed = $0 }, limit: 36, width: 270)
                VStack(alignment: .leading, spacing: 3) {
                    ToolLabel(lang.t("field number: ", "número do campo: ") + "`\(number)`")
                    Slider(value: Binding { Double(number) } set: { number = Int($0.rounded()) }, in: 0...7, step: 1)
                        .labelsHidden()
                        .controlSize(.small)
                        .frame(width: 150)
                        .disabled(action == .rebuild)
                        .accessibilityLabel(lang.t("Field number", "Número do campo"))
                        .accessibilityValue("\(number)")
                }
            }
            ToolCommand(sketch.command)
            MeasuredWidth { width in
                VStack(spacing: 12) {
                    ToolLabel(lang.t("the line that came in: `$0`", "a linha que chegou: `$0`"))
                    TextRail(sketch.line, marks: sketch.slices.enumerated().map { .init(id: $0, range: $1, tint: ToolInk.part($0), label: "$\($0 + 1)") }, width: width, size: 14, showsSpaces: true, hasLabels: true)
                    fields(sketch)
                    ToolLabel(sketch.rebuilt ? lang.t("what comes out: `$0`, put together again with OFS", "o que sai: o `$0`, remontado com o OFS") : lang.t("what comes out: `$0`", "o que sai: o `$0`"))
                    TextRail(sketch.record, marks: sketch.pieces.enumerated().map { .init(id: $0, range: $1, tint: sketch.rebuilt ? ToolInk.part($0) : Theme.tertiary, strong: sketch.rebuilt) }, width: width, size: 14, showsSpaces: true)
                        .padding(10)
                        .toolBox(ToolInk.goesOut, lit: false)
                }
            }
            FigureNote(note(sketch), reserving: [String(repeating: "a", count: 160)], lines: .center)
                .frame(maxWidth: 560)
        }
        .glides(sketch)
    }

    private func fields(_ sketch: RecordSketch) -> some View {
        FlowLayout(spacing: 6) {
            VStack(spacing: 3) {
                ToolText("\(sketch.fields.count)", size: 14, weight: .semibold).padding(.horizontal, 10).frame(minHeight: 28 * scale.figureScale).toolBox(ToolInk.key)
                ToolText("NF", ToolInk.key, size: 11, weight: .semibold)
            }
            ForEach(1...max(sketch.fields.count, sketch.number, 1), id: \.self) { index in
                let exists = index <= sketch.fields.count, now = sketch.action != .rebuild && index == sketch.number
                let isNew = exists && index > sketch.slices.count
                VStack(spacing: 3) {
                    ToolText(exists && !sketch.fields[index - 1].isEmpty ? sketch.fields[index - 1] : lang.t("empty", "vazio"), exists && !sketch.fields[index - 1].isEmpty ? Theme.text : Theme.tertiary, size: 12.5)
                        .padding(.horizontal, 8)
                        .frame(minHeight: 28 * scale.figureScale)
                        .toolBox(exists ? ToolInk.part(index - 1) : Theme.tertiary, lit: exists, dashed: !exists)
                        .overlay { if now { RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(ToolInk.now, lineWidth: 2) } }
                    ToolText("$\(index)", exists ? ToolInk.part(index - 1) : Theme.tertiary, size: 11, weight: isNew ? .bold : .semibold)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func note(_ sketch: RecordSketch) -> String {
        let count = sketch.slices.count
        switch action {
        case .read where number == 0: return lang.t("`$0` is the whole line, exactly as it came in. `OFS` plays no part.", "`$0` é a linha inteira, do jeito que chegou. O `OFS` não entra na conta.")
        case .read where number > count: return lang.t("`$\(number)` doesn't exist, and reading it gives an empty text, with no error. `NF` is still \(count).", "`$\(number)` não existe, e ler dá um texto vazio, sem erro. O `NF` continua \(count).")
        case .read where semicolon: return lang.t("Reading a field changes nothing, so `$0` comes out as it came in: the `OFS` you asked for doesn't show up.", "Ler um campo não muda nada, e o `$0` sai como chegou: o `OFS` que você pediu não aparece.")
        case .read: return lang.t("Reading a field changes nothing: `$0` comes out as it came in\(comma ? "" : ", repeated spaces included").", "Ler um campo não muda nada: o `$0` sai como chegou\(comma ? "" : ", com os espaços repetidos").")
        case .assign where number == 0: return lang.t("Changing `$0` swaps the whole line, and `awk` splits the new one: `NF` is now 1.", "Trocar o `$0` troca a linha inteira, e o `awk` corta a nova em campos: o `NF` agora é 1.")
        case .assign where number > count + 1: return lang.t("Writing to `$\(number)` creates the fields in between, empty. `NF` went from \(count) to \(sketch.fields.count).", "Escrever em `$\(number)` cria os campos do meio, vazios. O `NF` foi de \(count) para \(sketch.fields.count).")
        case .assign where number > count: return lang.t("Writing to `$\(number)` adds a field at the end, and `$0` is put together again. `NF` went from \(count) to \(sketch.fields.count).", "Escrever em `$\(number)` acrescenta um campo no fim, e o `$0` é remontado. O `NF` foi de \(count) para \(sketch.fields.count).")
        case .assign: return lang.t("A field changed, so `$0` is put together again, with `OFS` between the fields.", "Um campo mudou, então o `$0` é remontado, com o `OFS` entre os campos.")
        case .rebuild: return lang.t("`$1 = $1` changes no value, but it counts as a change: `$0` is put together again with `OFS`\(comma ? "" : ", and the repeated spaces go away").", "`$1 = $1` não muda valor nenhum, mas conta como mudança: o `$0` é remontado com o `OFS`\(comma ? "" : ", e os espaços repetidos somem").")
        }
    }
}

// MARK: O vetor que acumula

/// Uma soma ou contagem por grupo, linha a linha. A ordem do `for (r in q)` é a do `awk` do macOS, calculada como
/// ele faz: as chaves ficam em 50 gavetas, escolhidas por uma conta com as letras.
nonisolated struct TallySketch: Sendable {
    struct Sale: Sendable, Equatable {
        let region: String
        let quantity: Int
    }

    let sales: [Sale]
    let counts: Bool

    /// As vendas do curso, na ordem do arquivo.
    static func sales(_ lang: AppLanguage) -> [Sale] {
        let names = lang.t("South Southeast Northeast North Midwest", "Sul Sudeste Nordeste Norte Centro-Oeste").split(separator: " ").map(String.init)
        return [(0, 12), (1, 40), (2, 3), (1, 25), (3, 60), (0, 7), (4, 35), (1, 5), (2, 18), (0, 22), (1, 80), (3, 9), (4, 4), (2, 50), (1, 11), (0, 2), (3, 15), (1, 30), (2, 45), (4, 14)]
            .map { Sale(region: names[$0], quantity: $1) }
    }

    /// Os baldes depois de `count` linhas, na ordem em que apareceram.
    func buckets(after count: Int) -> [(key: String, value: Int)] {
        sales.prefix(count).reduce(into: []) { all, sale in
            let more = counts ? 1 : sale.quantity
            if let index = all.firstIndex(where: { $0.key == sale.region }) { all[index].value += more } else { all.append((sale.region, more)) }
        }
    }

    /// O que o `END` imprime, na ordem do `for … in`.
    var output: [(key: String, value: Int)] {
        let all = buckets(after: sales.count)
        return Dictionary(grouping: all.reversed()) { Self.drawer($0.key) }.sorted { $0.key < $1.key }.flatMap(\.value)
    }

    private static func drawer(_ key: String) -> Int { Int(key.utf8.reduce(UInt32(0)) { UInt32($1) &+ 31 &* $0 } % 50) }
}

private struct AwkAccumulateFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var whole = false
    @State private var counts = false

    var body: some View {
        let all = TallySketch.sales(lang), sketch = TallySketch(sales: whole ? all : Array(all.prefix(6)), counts: counts)
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                FigurePicker(label: lang.t("Lines", "Linhas"), selection: $whole, options: [(false, lang.t("6 lines", "6 linhas")), (true, lang.t("the whole file", "o arquivo todo"))])
                FigurePicker(label: lang.t("What it keeps", "O que guarda"), selection: $counts, options: [(false, lang.t("sum: ", "soma: ") + "q[$2] += $4"), (true, lang.t("count: ", "conta: ") + "q[$2]++")])
            }
            ToolCommand("awk -F, 'NR > 1\(whole ? "" : " && NR < 8") { q[$2]\(counts ? "++" : " += $4") } END { for (r in q) print r, q[r] }' \(lang.t("sales.csv", "vendas.csv"))", size: 12)
            TallySteps(sketch: sketch).id("\(whole)\(counts)")
        }
    }
}

private struct TallySteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let sketch: TallySketch
    private static let window = 6

    /// O começo, uma linha por passo e uma volta do `for` por passo.
    private var notes: [String] {
        let output = sketch.output, total = sketch.sales.count
        let lines = (1...total).map { index -> String in
            let sale = sketch.sales[index - 1], before = sketch.buckets(after: index - 1).first { $0.key == sale.region }?.value, now = sketch.buckets(after: index).first { $0.key == sale.region }?.value ?? 0
            let sum = sketch.counts ? "\(before ?? 0) + 1 = \(now)" : "\(before ?? 0) + \(sale.quantity) = \(now)"
            return before == nil ? lang.t("`\(sale.region)` is a new key: its bucket starts out empty, which counts as 0. \(sum).", "`\(sale.region)` é uma chave nova: o balde dela nasce vazio, que vale 0. \(sum).")
                : lang.t("`\(sale.region)` already has a bucket: \(sum). The line itself is thrown away.", "`\(sale.region)` já tem um balde: \(sum). A linha em si é jogada fora.")
        }
        let end = output.enumerated().map { index, item in
            index == 0 ? lang.t("`END`: \(total) lines read, \(lang.many(output.count, "bucket", "buckets", "balde", "baldes")) in memory. The `for` starts with `\(item.key)`, which was not the first to arrive.", "`END`: \(total) linhas lidas, \(lang.many(output.count, "bucket", "buckets", "balde", "baldes")) na memória. O `for` começa por `\(item.key)`, que não foi a primeira a chegar.")
                : index == output.count - 1 ? lang.t("The order depends on how `awk` stores the keys, and changes from one `awk` to another. That is why a `sort` comes next.", "A ordem depende de como o `awk` guarda as chaves, e muda de um `awk` para outro. Por isso o `sort` vem depois.")
                : lang.t("The `for` moves on to `\(item.key)`.", "O `for` passa para `\(item.key)`.")
        }
        return [lang.t("Before the first line there is no bucket at all. Nobody has to create them.", "Antes da primeira linha não há balde nenhum. Ninguém precisa criá-los.")] + lines + end
    }

    var body: some View {
        FigureSteps(notes: notes, pace: .milliseconds(sketch.sales.count > 6 ? 800 : 1500)) { step in
            MeasuredWidth { width in board(step, width: min(width, 660 * scale.figureScale)) }
        }
    }

    private func board(_ step: Int, width: CGFloat) -> some View {
        let unit = scale.figureScale, row = 21 * unit, head = 19 * unit, wide = width > 560 * unit
        let total = sketch.sales.count, read = min(step, total), printed = max(step - total, 0)
        let buckets = sketch.buckets(after: total), now = sketch.buckets(after: read), output = sketch.output
        let most = CGFloat(max(buckets.map(\.value).max() ?? 1, 1))
        let side = wide ? 136 * unit : (width - 14) / 2
        let area = wide ? CGRect(x: side + 20, y: 0, width: width - 2 * side - 40, height: 0) : CGRect(x: 0, y: head + row * CGFloat(Self.window) + 20, width: width, height: 0)
        let bucketRow = 27 * unit, name = 98 * unit, outX = width - side
        let height = max(head + row * CGFloat(Self.window) + 6, area.minY + head + bucketRow * CGFloat(buckets.count) + 4)
        // Numa lista maior que a janela, a linha atual fica no fim dela.
        let scroll = max(read - Self.window, 0)
        let slot = { (line: Int) in head + row * (CGFloat(line - scroll) + 0.5) }
        let bucketY = { (key: String) in area.minY + head + bucketRow * (CGFloat(buckets.firstIndex { $0.key == key } ?? 0) + 0.5) }

        return SpotBoard(width, height) {
            ToolLabel(lang.t("lines", "linhas") + " (\(read)/\(total))").fixedSize().spot(0, 0)
            ToolLabel(lang.t("buckets in memory: ", "baldes na memória: ") + "\(now.count)", ToolInk.kept, strong: true).fixedSize().spot(area.minX, area.minY)
            ToolLabel(lang.t("END prints", "o END imprime")).fixedSize().spot(outX, 0)
            Color.clear.toolBox(ToolInk.goesOut, lit: false).spot(CGRect(x: outX - 6, y: head - 2, width: side + 6, height: row * CGFloat(max(output.count, Self.window)) + 4))

            ForEach(buckets, id: \.key) { bucket in
                let value = now.first { $0.key == bucket.key }?.value, hit = read > 0 && printed == 0 && sketch.sales[read - 1].region == bucket.key
                let full = area.width - name - 8, y = bucketY(bucket.key)
                Color.clear.toolBox(ToolInk.kept, lit: hit, dashed: value == nil)
                    .spot(CGRect(x: area.minX + name, y: y - bucketRow / 2 + 3, width: full, height: bucketRow - 6))
                    .opacity(value == nil ? 0.35 : 1)
                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(ToolInk.kept.opacity(0.4))
                    .spot(CGRect(x: area.minX + name + 3, y: y - bucketRow / 2 + 6, width: max(full - 46 * unit, 0) * CGFloat(value ?? 0) / most, height: bucketRow - 12))
                ToolText(value == nil ? "" : bucket.key, hit ? ToolInk.now : Theme.text, size: 12).spot(area.minX + name - 7, y, .trailing)
                ToolText(value.map(String.init) ?? "", size: 12, weight: .semibold).spot(area.minX + name + 9, y, .leading)
            }
            ForEach(sketch.sales.indices, id: \.self) { line in
                let sale = sketch.sales[line], done = line < read, visible = line >= scroll && line < scroll + Self.window
                let isNow = line == read - 1 && printed == 0
                HStack(spacing: 6) {
                    ToolText(sale.region, isNow ? ToolInk.now : done ? Theme.tertiary : Theme.text)
                    ToolText("\(sale.quantity)", isNow ? ToolInk.now : done || sketch.counts ? Theme.tertiary : Theme.text, weight: .semibold)
                }
                .opacity(visible ? 1 : 0)
                .spot(0, slot(line), .leading)
                // A parcela que vai da linha para o balde.
                ToolText(sketch.counts ? "+1" : "+\(sale.quantity)", ToolInk.now, weight: .bold)
                    .opacity(isNow ? 1 : 0)
                    .spot(done ? area.maxX - 8 : side - 30, done ? bucketY(sale.region) : slot(line), .trailing)
            }
            ForEach(Array(output.enumerated()), id: \.element.key) { index, item in
                let out = index < printed
                ToolText("\(item.key) \(item.value)", index == printed - 1 ? ToolInk.goesOut : Theme.text)
                    .opacity(out ? 1 : 0)
                    .spot(out ? outX : area.minX + name + 9, out ? head + row * (CGFloat(index) + 0.5) : bucketY(item.key), .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Buckets: ", "Baldes: ") + (now.isEmpty ? lang.t("none", "nenhum") : now.map { "\($0.key) \($0.value)" }.joined(separator: ", ")))
    }
}
