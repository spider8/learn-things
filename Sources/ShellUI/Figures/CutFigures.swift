import LearnCore
import LearnUI
import SwiftUI

enum CutFigures: String, FigureGroup {
    case fields = "cut-fields"
    case join = "join-merge"

    var body: some View {
        switch self {
        case .fields: FieldsFigure()
        case .join: JoinFigure()
        }
    }
}

// MARK: Onde os campos começam

/// Os campos que cada jeito de separar por espaço acha na linha. O teste roda os três.
nonisolated struct FieldSplit: Sendable, Equatable {
    enum Way: Int, CaseIterable, Sendable { case cut, squeeze, awk }

    let way: Way
    /// A linha que chega a quem corta: depois do `tr -s ' '`, os espaços já vêm espremidos.
    let line: [Character]
    private(set) var fields: [Range<Int>] = []

    init(_ text: String, way: Way) {
        self.way = way
        var line = Array(text)
        if way == .squeeze { line = line.reduce(into: []) { if !($1 == " " && $0.last == " ") { $0.append($1) } } }
        self.line = line
        var start = 0
        for at in 0...line.count where at == line.count || line[at] == " " {
            if way != .awk || at > start { fields.append(start..<at) }
            start = at + 1
        }
    }

    /// Sem nenhum separador, o `cut` imprime a linha inteira para qualquer campo.
    var isWhole: Bool { way != .awk && !line.contains(" ") }

    func output(_ field: Int) -> String {
        if isWhole { return String(line) }
        return field <= fields.count ? String(line[fields[field - 1]]) : ""
    }

    static func command(_ way: Way, _ field: Int) -> String {
        switch way {
        case .cut: "cut -d' ' -f\(field)"
        case .squeeze: "tr -s ' ' | cut -d' ' -f\(field)"
        case .awk: "awk '{print $\(field)}'"
        }
    }
}

private struct FieldsFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var way = FieldSplit.Way.cut
    @State private var field = 2
    @State private var typed: String?

    var body: some View {
        let samples = [lang.t("   3 Midwest", "   3 Centro-Oeste"), "ana  admin zsh"], text = typed ?? samples[0]
        let sketch = FieldSplit(text, way: way)
        VStack(spacing: 14) {
            ToolSample(lang.t("Line", "Linha"), samples, Binding { text } set: { typed = $0 }, limit: 24)
            FlowLayout(spacing: 10) {
                FigurePicker(label: lang.t("How to split", "Como separar"), selection: $way, options: [(.cut, "cut"), (.squeeze, "tr -s | cut"), (.awk, "awk")])
                FigurePicker(label: lang.t("Field", "Campo"), selection: $field, options: (1...5).map { ($0, "\($0)") })
            }
            ToolCommand(FieldSplit.command(way, field))
            VStack(spacing: 5) {
                ToolLabel(way == .squeeze ? lang.t("what reaches cut, and the fields it finds", "o que chega ao cut, e os campos que ele acha") : lang.t("the line, and the fields it finds", "a linha, e os campos que ele acha"))
                MeasuredWidth { width in
                    TextRail(String(sketch.line), marks: sketch.fields.enumerated().map { at, range in
                        .init(id: at, range: range, tint: at == field - 1 ? ToolInk.now : range.isEmpty ? ToolInk.lost : ToolInk.part(0), label: "\(at + 1)", strong: at == field - 1)
                    }, width: width, size: 18, showsSpaces: true, hasLabels: true)
                }
            }
            ToolOutput(lang.t("what comes out", "o que sai"), [sketch.output(field)])
                .frame(maxWidth: 300)
            FigureNote(note(sketch), reserving: [String(repeating: "a", count: 130)], lines: .center)
                .frame(maxWidth: 540)
        }
        .glides(sketch)
    }

    private func note(_ sketch: FieldSplit) -> String {
        let count = sketch.fields.count
        if sketch.isWhole { return lang.t("There is no space in the line. `cut` prints it whole, whatever field you ask for.", "Não há espaço na linha. O `cut` a imprime inteira, seja qual for o campo pedido.") }
        if field > count { return lang.t("The line has \(count) \(count == 1 ? "field" : "fields"). Field \(field) doesn't exist, and an empty line comes out, with no error.", "A linha tem \(count) \(count == 1 ? "campo" : "campos"). O campo \(field) não existe, e sai uma linha vazia, sem erro.") }
        if way == .awk { return lang.t("`awk` found \(count) \(count == 1 ? "field" : "fields"): a run of spaces is a single separator, and the leading ones don't count.", "O `awk` achou \(count) \(count == 1 ? "campo" : "campos"): uma sequência de espaços é um separador só, e os do começo não contam.") }
        if sketch.fields[field - 1].isEmpty { return lang.t("Field \(field) is empty: there is nothing between one separator and the next, or before the first one.", "O campo \(field) está vazio: não há nada entre um separador e o seguinte, nem antes do primeiro.") }
        return lang.t("Every space ends a field. Field \(field) is `\(sketch.output(field))`.", "Cada espaço termina um campo. O campo \(field) é `\(sketch.output(field))`.")
    }
}

// MARK: join

/// Os dois ponteiros do `join`, com chaves que não se repetem. O teste roda o `join`.
nonisolated struct JoinSketch: Sendable {
    enum Order: Sendable { case before, same, after }

    struct Step: Sendable {
        let left: Int
        let right: Int
        let order: Order
    }

    let left: [String]
    let right: [String]
    private(set) var steps: [Step] = []

    init(_ left: [String], _ right: [String]) {
        self.left = left
        self.right = right
        var a = 0, b = 0
        while a < left.count, b < right.count {
            let order: Order = left[a] == right[b] ? .same : left[a] < right[b] ? .before : .after
            steps.append(Step(left: a, right: b, order: order))
            if order != .after { a += 1 }
            if order != .before { b += 1 }
        }
    }

    /// As chaves que saíram até o passo, na ordem.
    func matched(_ step: Int) -> [String] { steps.prefix(step + 1).filter { $0.order == .same }.map { left[$0.left] } }

    static let keys = ["ana", "bruno", "carla", "davi", "eva", "fabio"]
    static func cities(_ lang: AppLanguage) -> [(key: String, city: String)] {
        [("eva", lang.t("Austin", "Natal")), ("ana", lang.t("Boston", "Recife")), ("carla", lang.t("Denver", "Belém")), ("bruno", lang.t("Miami", "Manaus"))]
    }
}

private struct JoinFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var isSorted = false

    var body: some View {
        let files = [lang.t("grades.txt", "notas.txt"), lang.t("cities.txt", "cidades.txt")]
        VStack(spacing: 14) {
            FlowLayout(spacing: 10) {
                ToolOption("sort \(files[1])", $isSorted)
                ToolCommand(isSorted ? "sort \(files[1]) | join \(files[0]) -" : "join \(files[0]) \(files[1])")
            }
            JoinSteps(isSorted: isSorted, files: files)
        }
    }
}

private struct JoinSteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let isSorted: Bool
    let files: [String]

    var body: some View {
        let cities = JoinSketch.cities(lang), order = isSorted ? cities.map(\.key).sorted() : cities.map(\.key)
        let sketch = JoinSketch(JoinSketch.keys, order)
        FigureSteps(notes: sketch.steps.map { note($0, sketch) } + [summary(sketch)], pace: .milliseconds(1400)) { step in
            MeasuredWidth { width in board(sketch, cities, step, min(width, 460 * scale.figureScale)) }
                .glides(step)
                .glides(isSorted)
        }
        .id(isSorted)
    }

    private func board(_ sketch: JoinSketch, _ cities: [(key: String, city: String)], _ step: Int, _ width: CGFloat) -> some View {
        let unit = scale.figureScale, head = 22 * unit, row = 28 * unit, tall = 23 * unit
        let small = 54 * unit, large = 104 * unit, gap = max((width - small - large * 2) / 2, 8)
        let middle = small + gap, last = width - large
        let now = step < sketch.steps.count ? sketch.steps[step] : nil
        let matched = sketch.matched(step)
        let y = { (at: Int) in head + row * CGFloat(at) }
        // O que cada ponteiro já passou.
        let a = now?.left ?? sketch.left.count, b = now?.right ?? sketch.right.count
        return SpotBoard(width, head + row * CGFloat(sketch.left.count)) {
            ToolLabel(files[0], ToolInk.part(0), strong: true).fixedSize().spot(0, 0)
            ToolLabel(isSorted ? lang.t("cities, sorted", "cidades, em ordem") : files[1], ToolInk.part(3), strong: true).fixedSize().spot(middle, 0)
            ToolLabel(lang.t("comes out", "sai"), ToolInk.goesOut, strong: true).fixedSize().spot(last, 0)
            if let now {
                Wire(from: CGPoint(x: small, y: y(now.left) + tall / 2), to: CGPoint(x: middle, y: y(now.right) + tall / 2))
                    .stroke(now.order == .same ? ToolInk.goesOut : ToolInk.now, lineWidth: 2)
                    .spot(CGRect(x: 0, y: 0, width: width, height: head + row * CGFloat(sketch.left.count)))
                ToolText(now.order == .same ? "=" : now.order == .before ? "<" : ">", now.order == .same ? ToolInk.goesOut : ToolInk.now, size: 15, weight: .bold)
                    .frame(width: 24 * unit, height: 24 * unit)
                    .background(Theme.panel, in: Circle())
                    .overlay(Circle().strokeBorder(now.order == .same ? ToolInk.goesOut : ToolInk.now))
                    .spot((small + middle) / 2, (y(now.left) + y(now.right) + tall) / 2, .center)
            }
            ForEach(sketch.left.indices, id: \.self) { at in
                chip(sketch.left[at], isNow: at == now?.left, isPast: at < a, isMatched: matched.contains(sketch.left[at]), tint: ToolInk.part(0))
                    .spot(CGRect(x: 0, y: y(at), width: small, height: tall))
            }
            ForEach(cities, id: \.key) { item in
                let at = sketch.right.firstIndex(of: item.key) ?? 0, out = matched.firstIndex(of: item.key)
                chip("\(item.key) \(item.city)", isNow: at == now?.right, isPast: at < b, isMatched: out != nil, tint: ToolInk.part(3))
                    .spot(CGRect(x: middle, y: y(at), width: large, height: tall))
                ToolText("\(item.key) \(item.city)", size: 12)
                    .frame(width: large, height: tall)
                    .toolBox(ToolInk.goesOut)
                    .opacity(out == nil ? 0 : 1)
                    .spot(out == nil ? middle : last, y(out ?? at))
            }
        }
    }

    /// Quem o ponteiro passou sem achar par fica riscado.
    private func chip(_ text: String, isNow: Bool, isPast: Bool, isMatched: Bool, tint: Color) -> some View {
        let lost = isPast && !isMatched
        return ToolText(text, isPast && !isNow ? Theme.tertiary : Theme.text, size: 12)
            .strikethrough(lost, color: ToolInk.lost)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .toolBox(lost ? ToolInk.lost : tint, lit: !isPast || isNow)
            .overlay { if isNow { RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(ToolInk.now, lineWidth: 2) } }
            .accessibilityLabel(text)
            .accessibilityValue(isNow ? lang.t("being compared", "em comparação") : lost ? lang.t("dropped", "descartada") : isPast ? lang.t("matched", "com par") : "")
    }

    private func note(_ step: JoinSketch.Step, _ sketch: JoinSketch) -> String {
        let a = "`\(sketch.left[step.left])`", b = "`\(sketch.right[step.right])`"
        switch step.order {
        case .same: return lang.t("The keys are equal: one line comes out, and both lists move on.", "As chaves são iguais: sai uma linha, e as duas listas andam.")
        case .before: return lang.t("\(a) comes before \(b). In a sorted list, \(a) can't appear after \(b), so `join` drops it and moves on in the first list.", "\(a) vem antes de \(b). Numa lista em ordem, \(a) não aparece depois de \(b), e o `join` o descarta e anda na primeira lista.")
        case .after: return lang.t("\(b) comes before \(a), so it can't have a match further on: now it's the second list that moves.", "\(b) vem antes de \(a), e não pode ter par mais adiante: agora é a segunda lista que anda.")
        }
    }

    private func summary(_ sketch: JoinSketch) -> String {
        isSorted ? lang.t("One list is over, and `join` stops. All four cities found their match, and each file was read only once.", "Uma das listas acabou, e o `join` para. As quatro cidades acharam par, e cada arquivo foi lido uma vez só.")
            : lang.t("One list is over, and `join` stops, with exit status 0. `ana`, `bruno` and `carla` are in both files and were lost: it never goes back.", "Uma das listas acabou, e o `join` para, com código 0. `ana`, `bruno` e `carla` estão nos dois arquivos e se perderam: ele nunca volta.")
    }
}
