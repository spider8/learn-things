import CodeUI
import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// O caminho de um `for`, o texto percorrido de dois jeitos e a variável de cada volta.
enum LoopFigures: String, FigureGroup {
    case anatomy = "for-anatomy"
    case text = "range-over-string"
    case variable = "loop-variable"

    var body: some View {
        switch self {
        case .anatomy: ForAnatomyFigure()
        case .text: RangeOverStringFigure()
        case .variable: LoopVariableFigure()
        }
    }
}

// MARK: - As peças do for

private struct ForAnatomyFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let steps = LoopWalk().steps, program = LoopWalk.program
        FigureSteps(notes: steps.map(note)) { index in
            let step = steps[index]
            SketchStage(program: program.code, line: line(step), sketch: sketch(step), size: CGSize(width: 350, height: 176), spoken: note(step),
                        output: step.printed, outputs: [program.output])
        }
    }

    private func line(_ step: LoopWalk.Step) -> Int? {
        switch step.piece {
        case .start, .condition, .post: 1
        case .body: step.i == 2 ? 3 : step.i == 4 ? 6 : 8
        case .exit: nil
        }
    }

    private func note(_ step: LoopWalk.Step) -> String {
        switch (step.piece, step.path) {
        case (.start, _): lang.t("The first part runs once, before everything.", "A primeira parte roda uma vez, antes de tudo.")
        case (.condition, .begin): lang.t("The condition is tested even before the first iteration.", "A condição é testada até antes da primeira volta.")
        case (.condition, _): lang.t("Back to the condition: `\(step.i) <= 5` is true.", "De volta à condição: `\(step.i) <= 5` é verdadeiro.")
        case (.body, _):
            switch step.i {
            case 2: lang.t("With `i` at 2, the body stops at the `continue`.", "Com `i` em 2, o corpo para no `continue`.")
            case 4: lang.t("With `i` at 4, the body stops at the `break`.", "Com `i` em 4, o corpo para no `break`.")
            default: lang.t("The body runs to the end and prints \(step.i).", "O corpo roda até o fim e escreve \(step.i).")
            }
        case (.post, .skip): lang.t("`continue` skips the rest of the body, but **not** the `i++`.", "O `continue` pula o resto do corpo, mas **não** o `i++`.")
        case (.post, _): lang.t("End of the iteration: `i++` runs.", "Fim da volta: roda o `i++`.")
        case (.exit, _): lang.t("`break` goes straight out: no `i++`, no condition.", "O `break` sai direto: sem `i++` e sem condição.")
        }
    }

    private func sketch(_ step: LoopWalk.Step) -> Sketch {
        var sketch = Sketch()
        func piece(_ piece: LoopWalk.Piece, _ text: String, _ rect: CGRect, _ name: String, below: Bool = false, mono: Bool = true) {
            let lit = piece == step.piece
            sketch.cells.append(.init(id: "\(piece)", text: text, rect: rect, tint: piece == .exit ? GoInk.spare : GoInk.function, look: lit ? .lit : .plain, size: 13, mono: mono))
            sketch.labels.append(.init(id: "name-\(piece)", text: name, at: CGPoint(x: rect.midX, y: below ? rect.maxY + 11 : rect.minY - 10), anchor: .center, size: 11))
        }
        piece(.start, "i := 1", CGRect(x: 0, y: 22, width: 76, height: 34), lang.t("start", "início"))
        piece(.condition, "i <= 5", CGRect(x: 128, y: 22, width: 88, height: 34), lang.t("condition", "condição"))
        piece(.exit, lang.t("after", "depois"), CGRect(x: 276, y: 22, width: 74, height: 34), lang.t("outside", "fora"), mono: false)
        piece(.post, "i++", CGRect(x: 0, y: 112, width: 76, height: 34), lang.t("end of iteration", "fim da volta"), below: true)
        piece(.body, "{ … }", CGRect(x: 128, y: 112, width: 88, height: 34), lang.t("body", "corpo"), below: true)

        func wire(_ id: String, _ from: CGPoint, _ to: CGPoint, _ paths: [LoopWalk.Path], bend: Sketch.Wire.Bend = .straight, label: String = "", at: CGPoint = .zero, anchor: UnitPoint = .center, mono: Bool = true) {
            let lit = paths.contains(step.path)
            sketch.wires.append(.init(id: id, from: from, to: to, tint: GoInk.spare, look: lit ? .lit : .plain, bend: bend))
            if !label.isEmpty { sketch.labels.append(.init(id: id, text: label, at: at, anchor: anchor, tint: lit ? GoInk.now : Theme.secondary, size: 11.5, strong: lit, mono: mono)) }
        }
        wire("begin", CGPoint(x: 78, y: 39), CGPoint(x: 125, y: 39), step.piece == .condition ? [.begin] : [])
        wire("yes", CGPoint(x: 172, y: 58), CGPoint(x: 172, y: 109), [.yes], label: "true", at: CGPoint(x: 178, y: 82), anchor: .leading)
        wire("no", CGPoint(x: 218, y: 39), CGPoint(x: 273, y: 39), [.no], label: "false", at: CGPoint(x: 245, y: 28))
        wire("end", CGPoint(x: 126, y: 129), CGPoint(x: 79, y: 129), [.end, .skip], label: step.path == .skip ? "continue" : "", at: CGPoint(x: 103, y: 101))
        wire("again", CGPoint(x: 38, y: 110), CGPoint(x: 146, y: 59), [.again], bend: .down)
        wire("leave", CGPoint(x: 218, y: 129), CGPoint(x: 313, y: 59), [.leave], bend: .corner, label: "break", at: CGPoint(x: 262, y: 141))
        sketch.labels.append(.init(id: "i", text: "i = \(step.i)", at: CGPoint(x: 350, y: 166), anchor: .trailing, tint: GoInk.value, size: 14, strong: true, mono: true))
        return sketch
    }
}

// MARK: - De byte em byte, de runa em runa

private struct RangeOverStringFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var runes = true

    var body: some View {
        let walk = TextWalk(lang.t("décor", "pé de"))
        let program = walk.program(runes: runes), stops = runes ? walk.byRune : walk.byByte
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Walk", "Percurso"), selection: $runes, options: [
                (false, lang.t("byte by byte", "de byte em byte")),
                (true, lang.t("rune by rune", "de runa em runa")),
            ])
            FigureSteps(notes: stops.map { note($0, walk) }) { index in
                SketchStage(program: program.code, line: 3, sketch: sketch(walk, stops[index]), size: CGSize(width: 340, height: 130), spoken: note(stops[index], walk),
                            output: stops.prefix(index + 1).map { "\($0.offset):\($0.text) " }.joined(), outputs: [walk.program(runes: false).output])
            }
            .id(runes)
        }
    }

    private func note(_ stop: TextWalk.Stop, _ walk: TextWalk) -> String {
        let letter = stop.text == " " ? lang.t("a space", "um espaço") : "`\(stop.text)`"
        if stop.size > 1 {
            return lang.t("The rune \(letter) comes whole: \(stop.size) bytes in a single iteration. The next position is \(stop.offset + stop.size).",
                          "A runa \(letter) vem inteira: \(stop.size) bytes numa volta só. A posição seguinte é a \(stop.offset + stop.size).")
        }
        if walk.bytes[stop.offset] >= 0x80 {
            return lang.t("`s[\(stop.offset)]` is only a piece of the `é`. Printed alone, it becomes \(letter).", "`s[\(stop.offset)]` é só um pedaço do `é`. Escrito sozinho, ele vira \(letter).")
        }
        return lang.t("Position \(stop.offset): \(letter), which takes one byte.", "Posição \(stop.offset): \(letter), que ocupa um byte.")
    }

    private func sketch(_ walk: TextWalk, _ stop: TextWalk.Stop) -> Sketch {
        var sketch = Sketch()
        let pitch: CGFloat = 57
        func x(_ i: Int) -> CGFloat { CGFloat(i) * pitch }
        for rune in walk.byRune {
            let current = rune.offset < stop.offset + stop.size && stop.offset < rune.offset + rune.size
            let width = CGFloat(rune.size) * pitch
            sketch.labels.append(.init(id: "rune-\(rune.offset)", text: rune.text == " " ? "␣" : rune.text, at: CGPoint(x: x(rune.offset) + width / 2 - 2, y: 14), anchor: .center, tint: current ? GoInk.now : Theme.text, size: 17, strong: true, mono: true))
            for k in 0..<rune.size {
                let at = rune.offset + k
                let lit = (stop.offset..<stop.offset + stop.size).contains(at)
                sketch.cells.append(.init(id: "byte-\(at)", text: String(walk.bytes[at], radix: 16), rect: CGRect(x: x(at) + 2, y: 40, width: pitch - 8, height: 36), tint: GoInk.rune(rune.size), look: lit ? .lit : .plain, size: 14))
                sketch.labels.append(.init(id: "at-\(at)", text: "\(at)", at: CGPoint(x: x(at) + pitch / 2 - 2, y: 90), anchor: .center, tint: at == stop.offset ? GoInk.now : Theme.secondary, size: 11.5, strong: at == stop.offset, mono: true))
            }
        }
        // O cursor, do tamanho do que a volta lê.
        sketch.boxes.append(.init(id: "cursor", rect: CGRect(x: x(stop.offset) - 2, y: 33, width: CGFloat(stop.size) * pitch, height: 68), look: .lit))
        sketch.labels.append(.init(id: "read", text: "i = \(stop.offset)", at: CGPoint(x: min(max(x(stop.offset) + CGFloat(stop.size) * pitch / 2 - 2, 26), 314), y: 118), anchor: .center, tint: GoInk.now, size: 13, strong: true, mono: true))
        return sketch
    }
}

// MARK: - Um i por volta

private struct LoopVariableFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var fresh = true

    private struct Step {
        let line: Int
        /// Os `i` que existem, do primeiro ao último.
        let values: [Int]
        /// O `i` que cada uma das duas funções guardou; nulo antes de existir.
        var first: Int?
        var last: Int?
        /// O que o passo mexeu.
        var lit: Set<String> = []
        var done = false
        let note: String
    }

    private var first: String { lang.t("first", "primeira") }
    private var last: String { lang.t("last", "ultima") }

    var body: some View {
        let steps = fresh ? new : old
        let program = fresh ? LoopVariable.program(lang) : LoopVariable.old(lang)
        VStack(spacing: 14) {
            FigurePicker(label: "Go", selection: $fresh, options: [
                (true, lang.t("Go 1.22 onwards", "Go 1.22 em diante")),
                (false, lang.t("up to Go 1.21", "até o Go 1.21")),
            ])
            FigureSteps(notes: steps.map(\.note)) { index in
                SketchStage(program: program.code, line: steps[index].line, sketch: sketch(steps[index]), size: CGSize(width: 270, height: 154), spoken: steps[index].note,
                            output: steps[index].done ? program.output : "", outputs: [program.output])
            }
            .id(fresh)
        }
    }

    private var new: [Step] {
        [
            Step(line: 2, values: [0], lit: ["i"], note: lang.t("The `i` of the first iteration is born, with 0.", "Nasce o `i` da primeira volta, com 0.")),
            Step(line: 7, values: [0], first: 0, last: 0, lit: ["first", "last"], note: lang.t("The closure keeps the `i` it sees. For now, both variables hold that closure.", "A closure guarda o `i` que enxerga. Por ora, as duas variáveis têm essa closure.")),
            Step(line: 2, values: [0, 0], first: 0, last: 0, lit: ["i"], note: lang.t("The next iteration gets a new `i`, born with the 0 the previous one left.", "A volta seguinte ganha um `i` novo, que nasce com o 0 que o anterior deixou.")),
            Step(line: 2, values: [0, 1], first: 0, last: 0, lit: ["i"], note: lang.t("Only then does `i++` run, and only on the new one. The first stays at 0.", "Só então roda o `i++`, e só no novo. O primeiro continua em 0.")),
            Step(line: 7, values: [0, 1], first: 0, last: 1, lit: ["last"], note: lang.t("The closure of this iteration keeps the second `i`, and goes to `\(last)`.", "A closure desta volta guarda o segundo `i`, e vai para `\(last)`.")),
            Step(line: 7, values: [0, 1, 2], first: 0, last: 2, lit: ["last"], note: lang.t("Third iteration: another `i`, another closure.", "Terceira volta: outro `i`, outra closure.")),
            Step(line: 2, values: [0, 1, 2, 3], first: 0, last: 2, lit: ["i"], note: lang.t("One more `i` reaches 3, the condition is false, and nobody keeps it.", "Mais um `i` chega a 3, a condição dá falso, e ninguém o guarda.")),
            Step(line: 9, values: [0, 1, 2], first: 0, last: 2, lit: ["first", "last"], done: true, note: lang.t("Each function finds the `i` of its own iteration.", "Cada função acha o `i` da sua volta.")),
        ]
    }

    private var old: [Step] {
        [
            Step(line: 2, values: [0], lit: ["i"], note: lang.t("A single `i` is born for the whole loop.", "Nasce um `i` só, para o laço inteiro.")),
            Step(line: 7, values: [0], first: 0, last: 0, lit: ["first", "last"], note: lang.t("The closure keeps that `i`. Right now, it holds 0.", "A closure guarda esse `i`. Neste momento, ele vale 0.")),
            Step(line: 2, values: [1], first: 0, last: 0, lit: ["i"], note: lang.t("`i++` changes the only `i` there is: whoever kept it now sees 1.", "O `i++` muda o único `i` que há: quem o guardou passa a ver 1.")),
            Step(line: 7, values: [1], first: 0, last: 0, lit: ["last"], note: lang.t("Another closure goes to `\(last)`, and it keeps the same `i`.", "Outra closure vai para `\(last)`, e guarda o mesmo `i`.")),
            Step(line: 7, values: [2], first: 0, last: 0, lit: ["last"], note: lang.t("Third iteration, and still the same place.", "Terceira volta, e ainda o mesmo lugar.")),
            Step(line: 2, values: [3], first: 0, last: 0, lit: ["i"], note: lang.t("The loop ends when `i` reaches 3.", "O laço acaba quando `i` chega a 3.")),
            Step(line: 9, values: [3], first: 0, last: 0, lit: ["first", "last"], done: true, note: lang.t("Both functions look at the same place, which holds 3.", "As duas funções olham o mesmo lugar, que vale 3.")),
        ]
    }

    private func sketch(_ step: Step) -> Sketch {
        var sketch = Sketch()
        let pitch: CGFloat = 40
        func top(_ i: Int) -> CGFloat { fresh ? CGFloat(i) * pitch : pitch * 1.5 }
        for (row, item) in [("first", first, step.first), ("last", last, step.last)].enumerated() {
            let y = 24 + CGFloat(row) * 72, lit = step.lit.contains(item.0)
            sketch.labels.append(.init(id: item.0, text: item.1, at: CGPoint(x: 0, y: y + 16), anchor: .leading, tint: GoInk.function, size: 12.5, strong: true, mono: true))
            sketch.cells.append(.init(id: item.0, text: item.2 == nil ? "nil" : "func", rect: CGRect(x: 74, y: y, width: 60, height: 32), tint: GoInk.function, look: item.2 == nil ? .hollow : lit ? .lit : .plain, size: 12.5))
            guard let kept = item.2 else { continue }
            sketch.wires.append(.init(id: item.0, from: CGPoint(x: 136, y: y + 16), to: CGPoint(x: 193, y: top(kept) + 16), look: lit ? .lit : .plain, bend: .across, tail: true))
        }
        for (i, value) in step.values.enumerated() {
            let newest = i == step.values.count - 1
            sketch.cells.append(.init(id: "i-\(i)", text: "\(value)", rect: CGRect(x: 196, y: top(i), width: 50, height: 32), look: i == 3 ? .lost : step.lit.contains("i") && newest ? .lit : .plain, size: 15))
            sketch.labels.append(.init(id: "name-\(i)", text: "i", at: CGPoint(x: 255, y: top(i) + 16), anchor: .leading, tint: i == 3 ? Theme.tertiary : Theme.text, size: 13, strong: true, mono: true))
        }
        return sketch
    }
}
