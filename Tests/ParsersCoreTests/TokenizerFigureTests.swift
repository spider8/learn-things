import Foundation
import LearnCore
import Testing
@testable import ParsersCore

// As figuras do tokenizador contra as soluções dos exercícios: são dois programas, em duas linguagens, que leem os
// mesmos textos sorteados.

private let runner = ExerciseRunner(sources: try! RuntimeSources.load(for: .en), language: .en)
private let book = try! ExerciseBook.load(from: ResourceLocator.directory(for: .en))

private func samples(_ alphabet: String, _ odd: [String], count: Int = 90) -> [String] {
    var seed: UInt64 = 0x9E37_79B9
    func next(_ bound: Int) -> Int {
        seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
        return Int(seed % UInt64(bound))
    }
    let letters = Array(alphabet)
    return ["", " "] + odd + (0..<count).map { _ in String((0..<next(14)).map { _ in letters[next(letters.count)] }) }
}

/// O que a solução devolve, sem os espaços da formatação, ou a posição do erro.
private func solution(_ id: String, _ input: String) async -> String {
    let exercise = book.exercise(id: id)!
    let result = await runner.trace(code: exercise.solution, exercise: exercise, input: input)
    return result.ok ? squeezed(result.got ?? "") : "error at \(result.error?.pos ?? -1)"
}

private func squeezed(_ text: String) -> String { text.filter { !$0.isWhitespace } }

private func json(_ text: String) -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .withoutEscapingSlashes
    return String(decoding: try! encoder.encode(text), as: UTF8.self)
}

private func list(_ items: [String]) -> String { squeezed("[" + items.map(json).joined(separator: ",") + "]") }

/// Um token escrito como a função `show` dos exercícios escreve.
private func shown(_ token: CellToken, _ cells: TextCells) -> String {
    let units = cells.units(token.range), text = cells.text(token.range)
    let value = switch token.type {
    case "num": Double(text)!.formatted(.number.grouping(.never).precision(.fractionLength(0...12)).locale(Locale(identifier: "en_US")))
    case "str": json(String(text.dropFirst().dropLast(text.count > 1 && text.hasSuffix("\"") ? 1 : 0)))
    default: text
    }
    return "\(token.type):\(value)@\(units.lowerBound)-\(units.upperBound)"
}

@Test(.timeLimit(.minutes(1))) func theLoopReadsLikeTheOperatorsExercise() async {
    for input in samples("ab1 2.<=!&|+(;@", ["if x1<=12.5", "iffy=1.x", "12ab", "a@b", "let x", "constructor", "a===b", "1.", "é", "a 😀"]) {
        let cells = TextCells(input), steps = TokenLoop.trace(input), last = steps.last!
        let figure = last.kind == .error ? "error at \(cells.offsets[last.from])" : list(last.tokens.map { shown($0, cells) })
        #expect(await solution("tok-operadores", input) == figure, "\(input)")
        // Cada volta anda, e o caminho aceso é o do primeiro caractere.
        for (look, next) in zip(steps, steps.dropFirst()) where look.kind == .look && next.kind != .error {
            #expect(next.head > look.head && next.path == look.path, "\(input)")
        }
    }
}

@Test func theLineTableFindsWhatCountingFinds() {
    for text in samples("ab\n\n \t", ["let a = 1;\nif a {\n\n\tb = 2;\n\t// 😀 ok\n}\nc = b;", "\n", "a\r\nb", "\n\n\n\n\n"]) {
        let table = LineTable(text), units = Array(text.utf16)
        for position in 0...units.count {
            let before = units[..<position], line = before.count { $0 == 10 } + 1
            let column = position - ((before.lastIndex(of: 10) ?? -1) + 1) + 1
            #expect(table.place(of: position) == (line, column), "\(text) \(position)")
            // A busca termina na mesma linha, e cada pergunta corta as candidatas.
            var left = 0...table.starts.count - 1
            for probe in table.probes(for: position) {
                #expect(probe.candidates == left && left.contains(probe.middle))
                left = probe.startsBefore ? probe.middle...left.upperBound : left.lowerBound...probe.middle - 1
            }
            #expect(left == line - 1...line - 1, "\(text) \(position)")
        }
    }
}

@Test(.timeLimit(.minutes(1))) func theEscapesAreTheOnesOfTheExercise() async {
    let odd = [#""a\n\"b\"""#, #""\u0041\\""#, #""a\qb""#, #""abc"#, #""\ud83d\ude00""#, #""\u12""#, #""\"#, #""\\"#, "\"😀\"", #""\u00g0""#, #""\"""#]
    for body in samples(#"ab\\\nu01""#, odd) {
        // A figura lê só o primeiro texto da linha: o exercício recebe até onde ela foi.
        let input = body.hasPrefix("\"") ? body : "\"" + body
        let cells = TextCells(input), reading = StringReading(input)
        let until: String, figure: String
        switch reading.ending {
        case .noString: Issue.record("\(input)"); continue
        case .closed(let end):
            until = cells.text(0..<end + 1)
            let value = String(decoding: reading.value, as: UTF16.self)
            figure = list(["str:\(json(value))@0-\(cells.offsets[end + 1])"])
        case .unclosed: (until, figure) = (input, "error at 0")
        case .badEscape(let at): (until, figure) = (input, "error at \(cells.offsets[at])")
        }
        #expect(await solution("tok-strings", until) == figure, "\(input)")
        #expect(reading.pieces.map(\.range.lowerBound) == reading.pieces.indices.map { $0 == 0 ? 1 : reading.pieces[$0 - 1].range.upperBound }, "\(input)")
    }
    #expect(StringReading("abc").ending == .noString && StringReading(#"x = "a" + "b""#).ending == .closed(6))
}

@Test(.timeLimit(.minutes(1))) func groupingReadsLikeTheRecoveryExercise() async {
    for input in samples("ab1 =\"@#€", ["a = 1 €€€ b", "x @ y # z", "a 😀 b", "s = \"oi;", "\"", "😀😀", "@\"@\"@"]) {
        let cells = TextCells(input), grouped = LexerRecovery(input, policy: .grouped)
        let tokens = grouped.tokens.map { json(shown($0, cells)) }.joined(separator: ",")
        #expect(await solution("tok-erros", input) == squeezed("{tokens:[\(tokens)],errors:[\(grouped.errors.map(String.init).joined(separator: ","))]}"), "\(input)")

        // Agrupar não muda os tokens, só as mensagens; parar dá o começo da mesma lista.
        let each = LexerRecovery(input, policy: .each), stop = LexerRecovery(input, policy: .stop)
        #expect(each.tokens == grouped.tokens && Set(grouped.errors).isSubset(of: each.errors), "\(input)")
        #expect(grouped.tokens.starts(with: stop.tokens) && stop.errors == Array(grouped.errors.prefix(1)), "\(input)")
        #expect(each.end == cells.chars.count && grouped.end == cells.chars.count, "\(input)")
    }
}

@Test(.timeLimit(.minutes(1))) func theModesAreTheOnesOfTheInterpolationExercise() async {
    for input in samples("\"\"{}a1 +\\", ["\"{ {x} } oi\"", "\"oi, {name}!\"", "\"a{\"b\"}\"", "\"a{b\"", "}", "\"\\{a}\"", "{", "\"\\n\"", "\"a\\", "a ; b", "\"😀{é}\""]) {
        let cells = TextCells(input), steps = ModeStack.trace(input), last = steps.last!
        let figure = switch last.kind {
        case .end: list(last.tokens.map { token in
            let text = cells.text(token.range)
            return switch token.type {
            case "begin", "end", "open", "close": token.type
            case "text": "text:" + json(text.replacing(/\\(.)/) { String($0.output.1) })
            default: "\(token.type):\(text)"
            }
        })
        default: "error at \(cells.offsets[last.range.lowerBound])"
        }
        #expect(await solution("tok-interpolacao", input) == figure, "\(input)")
        // A pilha só muda um andar por passo.
        for (a, b) in zip(steps, steps.dropFirst()) { #expect(abs(a.stack.count - b.stack.count) == (b.kind == .push || b.kind == .pop ? 1 : 0), "\(input)") }
    }
}
