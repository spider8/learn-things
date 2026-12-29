import Foundation

/// Um `sed` pequeno: endereços de linha, `$`, expressão e faixa, `!`, e os comandos `p d s N h H g G x = q`. Guarda o estado depois
/// de cada passo da volta. O teste roda o `sed` do Mac com os mesmos scripts.
nonisolated struct SedSketch: Sendable {
    enum Problem: Sendable, Equatable { case empty, unknown(String), address, substitution, tooLong }

    enum Address: Sendable, Equatable { case line(Int), last, regex(RegexSketch) }

    enum Action: Sendable, Equatable {
        case print, delete, join, hold, holdAppend, get, getAppend, exchange, number, quit
        case substitute(RegexSketch, String, all: Bool, print: Bool)
    }

    struct Command: Sendable, Equatable {
        var source: String
        var from: Address?
        var to: Address?
        var negated = false
        var action: Action
    }

    struct Step: Sendable, Equatable {
        enum Kind: Sendable, Equatable {
            case read
            /// O comando de número `index` rodou, ou o endereço não escolheu a linha.
            case command(Int, ran: Bool)
            /// O fim da volta, com a impressão automática.
            case autoPrint
            /// O fim da volta com `-n`: nada sai.
            case quietEnd
            case done
        }

        var kind: Kind
        /// Quantas linhas da entrada já foram lidas.
        var read: Int
        var pattern: [String]?
        var hold: [String]
        var output: [String]
        /// Um `s` que não achou nada.
        var missed = false
    }

    static let stepLimit = 60

    let script: String
    let quiet: Bool
    let input: [String]
    private(set) var commands: [Command] = []
    private(set) var problem: Problem?
    private(set) var steps: [Step] = []

    init(_ script: String, quiet: Bool = false, input: [String]) {
        self.script = script
        self.quiet = quiet
        self.input = input
        var reader = Reader(chars: Array(script))
        switch reader.read() {
        case .success(let commands):
            self.commands = commands
            run()
        case .failure(let failure): problem = failure.problem
        }
    }

    var output: [String] { steps.last?.output ?? [] }

    // MARK: Leitura do script

    private struct Failure: Error { let problem: Problem }

    private struct Reader {
        let chars: [Character]
        var at = 0

        private var next: Character? { at < chars.count ? chars[at] : nil }

        mutating func read() -> Result<[Command], Failure> {
            var commands: [Command] = []
            do {
                while true {
                    while let char = next, char == " " || char == ";" || char == "\n" { at += 1 }
                    guard next != nil else { break }
                    commands.append(try command())
                    while next == " " { at += 1 }
                    if let char = next, char != ";", char != "\n" { throw Failure(problem: .unknown(String(chars[at...]))) }
                }
            } catch let failure as Failure { return .failure(failure) } catch { return .failure(Failure(problem: .empty)) }
            return commands.isEmpty ? .failure(Failure(problem: .empty)) : .success(commands)
        }

        private mutating func command() throws -> Command {
            let start = at
            let from = try address()
            var to: Address?
            if from != nil, next == "," {
                at += 1
                to = try address()
                if to == nil { throw Failure(problem: .address) }
            }
            var negated = false
            while next == " " || next == "!" { negated = negated || next == "!"; at += 1 }
            guard let letter = next else { throw Failure(problem: .unknown("")) }
            at += 1
            let simple: [Character: Action] = ["p": .print, "d": .delete, "N": .join, "h": .hold, "H": .holdAppend, "g": .get, "G": .getAppend, "x": .exchange, "=": .number, "q": .quit]
            let action = letter == "s" ? try substitution() : simple[letter]
            guard let action else { throw Failure(problem: .unknown(String(letter))) }
            if action == .quit || action == .number, to != nil { throw Failure(problem: .address) }
            return Command(source: String(chars[start..<at]), from: from, to: to, negated: negated, action: action)
        }

        private mutating func address() throws -> Address? {
            guard let char = next else { return nil }
            if char == "$" { at += 1; return .last }
            if char == "/" {
                at += 1
                let source = try part(until: "/")
                let regex = RegexSketch(source, extended: false)
                guard regex.problem == nil else { throw Failure(problem: .address) }
                return .regex(regex)
            }
            guard char.isASCII, char.isNumber else { return nil }
            var digits = ""
            while let digit = next, digit.isASCII, digit.isNumber { digits.append(digit); at += 1 }
            guard let line = Int(digits), line > 0, line < 1000 else { throw Failure(problem: .address) }
            return .line(line)
        }

        /// O texto até o delimitador; `\/` é uma barra comum.
        private mutating func part(until end: Character) throws -> String {
            var text = ""
            while let char = next {
                at += 1
                if char == end { return text }
                if char == "\n" { break }
                if char == "\\", let after = next {
                    at += 1
                    text += after == end ? String(after) : "\\" + String(after)
                } else {
                    text.append(char)
                }
            }
            throw Failure(problem: .substitution)
        }

        private mutating func substitution() throws -> Action {
            guard let mark = next, mark != " ", mark != "\\", !mark.isLetter, !mark.isNumber else { throw Failure(problem: .substitution) }
            at += 1
            let regex = RegexSketch(try part(until: mark), extended: false), text = try part(until: mark)
            guard regex.problem == nil, !text.contains(/\\[0-9]/) else { throw Failure(problem: .substitution) }
            var all = false, print = false
            while let flag = next, flag == "g" || flag == "p" {
                if flag == "g" { all = true } else { print = true }
                at += 1
            }
            return .substitute(regex, text, all: all, print: print)
        }
    }

    // MARK: A volta

    private mutating func run() {
        var number = 0, hold = [""], output: [String] = []
        var open = Array(repeating: false, count: commands.count)

        func matches(_ address: Address, _ pattern: [String]) -> Bool {
            switch address {
            case .line(let line): number == line
            case .last: number == input.count
            case .regex(let regex): !regex.matches(pattern.joined(separator: "\n")).isEmpty
            }
        }
        /// Se o endereço escolhe esta volta. A faixa lembra que está aberta.
        func applies(_ index: Int, _ pattern: [String]) -> Bool {
            let command = commands[index]
            guard let from = command.from else { return true }
            var chosen: Bool
            if let to = command.to {
                if open[index] {
                    if matches(to, pattern) { open[index] = false; chosen = true } else if case .line(let end) = to, number > end { open[index] = false; chosen = false } else { chosen = true }
                } else {
                    chosen = matches(from, pattern)
                    if case .line(let end) = to, number >= end {} else { open[index] = chosen }
                }
            } else {
                chosen = matches(from, pattern)
            }
            return chosen != command.negated
        }

        lines: while number < input.count {
            number += 1
            var pattern = [input[number - 1]]
            steps.append(Step(kind: .read, read: number, pattern: pattern, hold: hold, output: output))
            for index in commands.indices {
                if steps.count > Self.stepLimit { problem = .tooLong; return }
                let ran = applies(index, pattern)
                func log(_ pattern: [String]?, missed: Bool = false) { steps.append(Step(kind: .command(index, ran: ran), read: number, pattern: pattern, hold: hold, output: output, missed: missed)) }
                guard ran else { log(pattern); continue }
                var missed = false
                switch commands[index].action {
                case .print: output += pattern
                case .delete: log(nil); continue lines
                case .number: output.append("\(number)")
                case .hold: hold = pattern
                case .holdAppend: hold += pattern
                case .get: pattern = hold
                case .getAppend: pattern += hold
                case .exchange: swap(&pattern, &hold)
                case .join:
                    guard number < input.count else {
                        // Sem próxima linha, o `sed` do macOS acaba ali e a que estava no espaço se perde. O GNU a imprime.
                        log(pattern)
                        break lines
                    }
                    number += 1
                    pattern.append(input[number - 1])
                case .quit:
                    log(pattern)
                    endOfLap(pattern)
                    break lines
                case .substitute(let regex, let text, let all, let print):
                    let before = pattern.joined(separator: "\n"), found = regex.matches(before)
                    missed = found.isEmpty
                    pattern = Self.replace(before, all ? found : Array(found.prefix(1)), with: text).components(separatedBy: "\n")
                    if print, !missed { output += pattern }
                }
                log(pattern, missed: missed)
            }
            endOfLap(pattern)
        }
        steps.append(Step(kind: .done, read: number, pattern: nil, hold: hold, output: output))
        if steps.count > Self.stepLimit { problem = .tooLong }

        func endOfLap(_ pattern: [String]) {
            if !quiet { output += pattern }
            steps.append(Step(kind: quiet ? .quietEnd : .autoPrint, read: number, pattern: pattern, hold: hold, output: output))
        }
    }

    private static func replace(_ text: String, _ found: [Range<Int>], with replacement: String) -> String {
        let chars = Array(text)
        var out = "", at = 0
        for range in found {
            out += String(chars[at..<range.lowerBound])
            var rest = Array(replacement)[...]
            while let char = rest.popFirst() {
                if char == "&" { out += String(chars[range]) } else if char == "\\", let next = rest.popFirst() { out.append(next == "n" ? "\n" : next) } else { out.append(char) }
            }
            at = range.upperBound
        }
        return out + String(chars[at...])
    }

    /// O script e o `-n` de cada exemplo da figura.
    static let examples: [(script: String, quiet: Bool)] = [("2p", false), ("2p", true), ("2d", false), ("s/ana/ANA/;1p", false), ("N;s/\\n/ + /", false), ("1!G;h;$!d", false)]
}

/// A troca `s|^(ano)-(mês)-(dia)|…|` numa data, com o lugar de cada pedaço na saída.
nonisolated struct GroupSwap: Sendable, Equatable {
    static let line = "2026-11-02"
    static let groups = [0..<4, 5..<7, 8..<10]
    static let pattern = "^([0-9]{4})-([0-9]{2})-([0-9]{2})"
    static let samples = [#"\3/\2/\1"#, #"\2-\1"#, "[&]", #"\1"#]

    /// Um pedaço da saída: o grupo de onde veio (0 é o trecho todo; nulo, texto da troca) e onde ficou.
    struct Piece: Sendable, Equatable {
        var group: Int?
        var range: Range<Int>
    }

    let output: String
    let pieces: [Piece]
    /// Um retrovisor sem grupo: o `sed` recusa.
    let missing: Int?
    /// O que tira a troca do lugar ou que este desenho não conhece: um `|` solto, uma `\` no fim, um `'`, um `\n`.
    let unknown: String?

    init(_ replacement: String) {
        let source = Array(Self.line)
        var unknown: String?
        var out: [Character] = [], pieces: [Piece] = [], missing: Int?, rest = Array(replacement)[...]
        func add(_ text: [Character], _ group: Int?) {
            if group == nil, let last = pieces.last, last.group == nil { pieces[pieces.count - 1].range = last.range.lowerBound..<out.count + text.count } else { pieces.append(Piece(group: group, range: out.count..<out.count + text.count)) }
            out += text
        }
        while let char = rest.popFirst() {
            if char == "&" { add(source, 0); continue }
            if char == "|" || char == "'" { unknown = unknown ?? String(char) }
            guard char == "\\" else { add([char], nil); continue }
            guard let next = rest.popFirst() else { unknown = unknown ?? "\\"; continue }
            if next.isLetter || next == "'" { unknown = unknown ?? "\\\(next)" }
            if let digit = next.wholeNumberValue, digit > 0 {
                if digit <= Self.groups.count { add(Array(source[Self.groups[digit - 1]]), digit) } else { missing = missing ?? digit }
            } else {
                add([next], nil)
            }
        }
        output = String(out)
        self.pieces = pieces
        self.missing = missing
        self.unknown = unknown
    }
}

/// `sed -n '/INI/,/FIM/p'`: o que a faixa procura em cada linha e o que sai.
nonisolated struct RangeSketch: Sendable {
    enum Line: Int, CaseIterable, Sendable { case plain, start, end, both }
    struct Row: Sendable, Equatable {
        /// O que o `sed` procurava ao chegar à linha: o fim, se a faixa já estava aberta.
        var wasOpen: Bool
        var isOpen: Bool
        var prints: Bool
    }

    let rows: [Row]

    init(_ lines: [Line]) {
        var open = false
        rows = lines.map { line in
            let was = open
            if open { open = line != .end && line != .both } else { open = line == .start || line == .both }
            return Row(wasOpen: was, isOpen: open, prints: was || open)
        }
    }

    static let sample: [Line] = [.plain, .start, .plain, .end, .plain, .both, .plain, .end, .start, .plain]
}
