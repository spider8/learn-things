import Foundation

/// Uma expressão regular pequena: texto, `.`, listas entre colchetes, `^`, `$` e repetições, sem grupos nem alternativas. Conta a
/// busca passo a passo, com a repetição que pega tudo e devolve. O teste compara o que ela acha com o `grep -oE` e
/// com o `sed`.
nonisolated struct RegexSketch: Sendable, Equatable {
    enum Problem: Sendable, Equatable { case empty, group, nothingToRepeat, openBracket, unknownEscape, badCount }

    enum Atom: Sendable, Equatable {
        case text([Character])
        case any
        case list([Interval], classes: [String], negated: Bool)
        case lineStart, lineEnd
    }

    struct Piece: Sendable, Equatable {
        /// Como foi escrita na expressão.
        var source: String
        var atom: Atom
        var min = 1
        var max = 1
        var repeats: Bool { min != 1 || max != 1 }
    }

    let source: String
    /// Maiúscula e minúscula são a mesma letra, como no `grep -i`.
    var foldsCase = false
    private(set) var pieces: [Piece] = []
    private(set) var problem: Problem?

    /// - extended: `+`, `?` e `{ }` repetem, como no `grep -E` e no `awk`. Na básica eles são texto.
    init(_ source: String, extended: Bool = true) {
        self.source = source
        var reader = Reader(Array(source), extended: extended)
        (pieces, problem) = reader.read()
    }

    // MARK: Leitura da expressão

    private struct Reader {
        let chars: [Character]
        let extended: Bool
        var at = 0

        init(_ chars: [Character], extended: Bool) {
            self.chars = chars
            self.extended = extended
        }

        mutating func read() -> ([Piece], Problem?) {
            guard !chars.isEmpty else { return ([], .empty) }
            var pieces: [Piece] = []
            while at < chars.count {
                let from = at
                guard let atom = atom(first: pieces.isEmpty) else { return ([], problem) }
                var piece = Piece(source: "", atom: atom)
                if !repetition(&piece, isFirst: pieces.isEmpty) { return ([], problem) }
                piece.source = String(chars[from..<at])
                // Letras soltas em seguida são uma peça só.
                if case .text(let new) = piece.atom, !piece.repeats, let last = pieces.last, case .text(let old) = last.atom, !last.repeats {
                    pieces[pieces.count - 1] = Piece(source: last.source + piece.source, atom: .text(old + new))
                } else {
                    pieces.append(piece)
                }
            }
            return (pieces, nil)
        }

        private var problem: Problem?

        private mutating func atom(first: Bool) -> Atom? {
            let char = chars[at]
            at += 1
            switch char {
            case ".": return .any
            case "^" where first: return .lineStart
            case "$" where at == chars.count: return .lineEnd
            case "[": return list()
            case "\\":
                guard at < chars.count else { return fail(.unknownEscape) }
                let next = chars[at]
                at += 1
                if next == "n" { return .text(["\n"]) }
                if !extended, "(){}".contains(next) { return fail(.group) }
                return next.isLetter || next.isNumber || next == "<" || next == ">" ? fail(.unknownEscape) : .text([next])
            case "*" where first && !extended: return .text(["*"])
            case "*": return fail(.nothingToRepeat)
            case "+", "?", "{": return extended ? fail(.nothingToRepeat) : .text([char])
            case "(", ")", "|": return extended ? fail(.group) : .text([char])
            // Na estendida, a âncora no meio continua âncora, e só casa se o que está em volta aceitar nada.
            case "^": return extended ? .lineStart : .text([char])
            case "$": return extended ? .lineEnd : .text([char])
            default: return .text([char])
            }
        }

        private mutating func fail(_ why: Problem) -> Atom? {
            problem = why
            return nil
        }

        private mutating func list() -> Atom? {
            var intervals: [Interval] = [], classes: [String] = [], negated = false, first = true
            if at < chars.count, chars[at] == "^" { negated = true; at += 1 }
            while at < chars.count {
                let char = chars[at]
                if char == "]", !first { at += 1; return .list(intervals, classes: classes, negated: negated) }
                first = false
                if char == "[", at + 1 < chars.count, chars[at + 1] == ":" {
                    guard let close = (at + 2..<chars.count).first(where: { chars[$0] == ":" && $0 + 1 < chars.count && chars[$0 + 1] == "]" }) else { return fail(.openBracket) }
                    let name = String(chars[at + 2..<close])
                    guard RegexSketch.classes[name] != nil else { return fail(.openBracket) }
                    classes.append(name)
                    at = close + 2
                } else if at + 2 < chars.count, chars[at + 1] == "-", chars[at + 2] != "]" {
                    let interval = Interval(low: char, high: chars[at + 2])
                    guard interval.isValid else { return fail(.openBracket) }
                    intervals.append(interval)
                    at += 3
                } else {
                    intervals.append(Interval(low: char, high: char))
                    at += 1
                }
            }
            return fail(.openBracket)
        }

        /// Lê `*`, `+`, `?` ou `{n,m}` depois do átomo.
        private mutating func repetition(_ piece: inout Piece, isFirst: Bool) -> Bool {
            guard at < chars.count else { return true }
            switch chars[at] {
            case "*": (piece.min, piece.max) = (0, .max)
            case "+" where extended: (piece.min, piece.max) = (1, .max)
            case "?" where extended: (piece.min, piece.max) = (0, 1)
            case "{" where extended:
                guard let close = chars[at...].firstIndex(of: "}") else { problem = .badCount; return false }
                let parts = String(chars[at + 1..<close]).split(separator: ",", omittingEmptySubsequences: false).map(String.init)
                guard parts.count <= 2, let low = Int(parts[0]), low <= 255 else { problem = .badCount; return false }
                let high = parts.count == 1 ? low : parts[1].isEmpty ? Int.max : Int(parts[1]) ?? -1
                guard high >= max(low, 1) else { problem = .badCount; return false }
                (piece.min, piece.max) = (low, high)
                at = close
            default: return true
            }
            at += 1
            // `^*`, `a**` e parecidos variam de um programa para outro.
            if piece.atom == .lineStart || piece.atom == .lineEnd || (at < chars.count && (chars[at] == "*" || (extended && "+?{".contains(chars[at])))) {
                problem = .nothingToRepeat
                return false
            }
            return true
        }

    }

    /// As classes de `[[:alpha:]]`.
    static let classes: [String: @Sendable (Character) -> Bool] = [
        "alpha": { $0.isLetter }, "digit": { $0.isASCII && $0.isNumber }, "alnum": { $0.isLetter || ($0.isASCII && $0.isNumber) },
        "upper": { $0.isUppercase }, "lower": { $0.isLowercase }, "space": { $0.isWhitespace },
        "blank": { $0 == " " || $0 == "\t" }, "xdigit": { $0.isASCII && $0.isHexDigit },
        "punct": { $0.isASCII && ($0.isPunctuation || $0.isSymbol) },
    ]

    // MARK: O casamento

    /// Quantas vezes seguidas a peça cabe a partir de `at`, até o máximo dela.
    private func run(_ piece: Piece, _ line: [Character], _ at: Int) -> Int {
        var times = 0
        while times < piece.max, let size = size(piece.atom, line, at + times * unit(piece.atom)) {
            times += 1
            if size == 0 { break }
        }
        return times
    }

    private func unit(_ atom: Atom) -> Int {
        switch atom {
        case .text(let text): text.count
        case .any, .list: 1
        case .lineStart, .lineEnd: 0
        }
    }

    private func size(_ atom: Atom, _ line: [Character], _ at: Int) -> Int? {
        switch atom {
        case .text(let text):
            guard at + text.count <= line.count else { return nil }
            return zip(line[at..<at + text.count], text).allSatisfy { $0 == $1 || (foldsCase && $0.lowercased() == $1.lowercased()) } ? text.count : nil
        case .lineStart: return at == 0 ? 0 : nil
        case .lineEnd: return at == line.count ? 0 : nil
        case .any: return at < line.count ? 1 : nil
        case .list(let intervals, let classes, let negated):
            guard at < line.count else { return nil }
            let faces = foldsCase ? [line[at]] + Array(line[at].lowercased()) + Array(line[at].uppercased()) : [line[at]]
            let inside = faces.contains { char in intervals.contains { $0.contains(char, byCode: true) } || classes.contains { Self.classes[$0]?(char) ?? false } }
            return inside != negated ? 1 : nil
        }
    }

    struct Step: Sendable, Equatable {
        enum Kind: Sendable, Equatable {
            /// A busca foi de `from` até onde a primeira peça cabe.
            case seek(from: Int)
            /// A peça pegou `times` repetições.
            case take(times: Int)
            /// A peça não cabe aqui.
            case short
            /// A peça devolveu uma repetição; `fits` diz se a seguinte agora cabe.
            case giveBack(fits: Bool)
            /// Ninguém tem o que devolver: este começo não serve.
            case giveUp
            case match
            case done
        }

        var kind: Kind
        /// O trecho de cada peça até aqui.
        var spans: [Range<Int>]
        var piece: Int?
        var at: Int
        var found: [Range<Int>]
    }

    static let stepLimit = 90

    /// Os trechos achados, da esquerda para a direita, com os vazios.
    func matches(_ line: String) -> [Range<Int>] { walk(line, limit: .max).last?.found ?? [] }

    /// A busca toda. Nula, se passa do limite de passos da figura.
    func steps(_ line: String) -> [Step]? {
        let all = walk(line, limit: Self.stepLimit)
        return all.count > Self.stepLimit ? nil : all
    }

    private func walk(_ text: String, limit: Int) -> [Step] {
        guard problem == nil, let first = pieces.first else { return [] }
        let line = Array(text)
        var steps: [Step] = [], found: [Range<Int>] = [], start = 0
        func add(_ kind: Step.Kind, _ spans: [Range<Int>], _ piece: Int?, _ at: Int) { steps.append(Step(kind: kind, spans: spans, piece: piece, at: at, found: found)) }

        while start <= line.count, steps.count <= limit {
            let from = start
            while start <= line.count, run(first, line, start) < first.min { start += 1 }
            guard start <= line.count else { break }
            add(.seek(from: from), [], 0, start)

            var spans: [Range<Int>] = [], at = start, matched = true
            attempt: while spans.count < pieces.count, steps.count <= limit {
                let piece = pieces[spans.count], times = run(piece, line, at)
                if times >= piece.min {
                    let end = at + times * unit(piece.atom)
                    spans.append(at..<end)
                    at = end
                    add(.take(times: times), spans, spans.count - 1, at)
                    continue
                }
                add(.short, spans, spans.count, at)
                while steps.count <= limit {
                    guard let back = spans.indices.last(where: { spans[$0].count > pieces[$0].min * unit(pieces[$0].atom) }) else {
                        add(.giveUp, [], nil, start)
                        matched = false
                        break attempt
                    }
                    spans.removeSubrange((back + 1)...)
                    at = spans[back].upperBound - unit(pieces[back].atom)
                    spans[back] = spans[back].lowerBound..<at
                    let next = pieces[back + 1], fits = run(next, line, at) >= next.min
                    add(.giveBack(fits: fits), spans, back, at)
                    if fits { break }
                }
            }
            if matched, spans.count == pieces.count {
                // Um casamento vazio encostado no anterior não conta.
                if at > start || found.last?.upperBound != start { found.append(start..<at) }
                add(.match, spans, nil, at)
                start = Swift.max(at, start + 1)
            } else {
                start += 1
            }
        }
        add(.done, [], nil, line.count)
        return steps
    }
}

/// Um padrão de nomes de arquivo, lido como a expressão regular que diz o mesmo: presa nas duas pontas.
nonisolated struct GlobTranslation: Sendable, Equatable {
    let regex: String
    private let source: String

    init(_ glob: String) {
        source = glob
        var out = "^", chars = Array(glob)[...]
        while let char = chars.popFirst() {
            switch char {
            case "*": out += ".*"
            case "?": out += "."
            // A lista só fecha num `]` que não seja o primeiro dela: `[!]` é texto.
            case "[" where chars.dropFirst(chars.first == "!" || chars.first == "^" ? 2 : 1).contains("]"):
                out += "["
                if chars.first == "!" || chars.first == "^" { chars.removeFirst(); out += "^" }
                var first = true
                while let inside = chars.popFirst() {
                    out.append(inside)
                    if inside == "]", !first { break }
                    first = false
                }
            case "\\", ".", "+", "(", ")", "{", "}", "|", "^", "$", "[": out += "\\\(char)"
            default: out.append(char)
            }
        }
        regex = out + "$"
    }

    func matches(_ name: String) -> Bool { RegexSketch(regex).matches(name).contains { $0.count == name.count } }
    /// O intervalo do glob segue a ordem do idioma, e o da expressão regular, o código: aí as duas não dizem o mesmo.
    func isFaithful(_ names: [String]) -> Bool { !names.contains(where: GlobPattern(source).dependsOnOrder) }
}
