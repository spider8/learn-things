import Foundation
import LearnCore

// O que o bash faz com uma linha, em miniatura: cortar em palavras e passar pelas cinco expansões. As
// figuras desenham isto, e os testes comparam com o bash em centenas de linhas ao acaso.

/// Uma linha cortada em palavras como o bash corta: espaços, aspas, `\` e `;`. O teste compara com o
/// bash em centenas de linhas ao acaso.
nonisolated struct LineSketch: Equatable, Sendable {
    enum Role: Sendable { case bare, protected, quote, space, end }
    struct Glyph: Equatable, Sendable {
        let char: Character
        let role: Role
        /// A palavra de que ele faz parte; nulo no que separa.
        let word: Int?
        /// Protegido só pela metade: dentro de aspas duplas o `$` ainda vale.
        var double = false
    }
    struct Word: Equatable, Sendable {
        var text = ""
        let command: Int
    }
    enum Problem: Equatable, Sendable {
        case openQuote
        case emptyCommand
        /// Um caractere que esta figura não interpreta.
        case beyond(Character)
    }

    let glyphs: [Glyph]
    let words: [Word]
    let problem: Problem?

    /// - expanding: a figura também entende `$`, chaves e padrões; sem isso, eles são "de outro capítulo".
    init(_ line: String, expanding: Bool = false) {
        var glyphs: [Glyph] = [], words: [Word] = [], problem: Problem?
        var open: Character?, inside = false, command = 0, commandHasWords = false
        let chars = Array(line)
        func start() {
            guard !inside else { return }
            inside = true
            commandHasWords = true
            words.append(Word(command: command))
        }
        func add(_ char: Character, _ role: Role, double: Bool = false) {
            start()
            if role == .bare || role == .protected { words[words.count - 1].text.append(char) }
            glyphs.append(Glyph(char: char, role: role, word: words.count - 1, double: double))
        }
        var i = 0
        while i < chars.count {
            let char = chars[i]
            if let quote = open {
                if char == quote {
                    add(char, .quote)
                    open = nil
                } else if quote == "\"", char == "\\", i + 1 < chars.count, "\"\\$`".contains(chars[i + 1]) {
                    add(char, .quote)
                    i += 1
                    add(chars[i], .protected)
                } else {
                    if quote == "\"", char == "`" || char == "$" && !expanding { problem = problem ?? .beyond(char) }
                    add(char, .protected, double: quote == "\"")
                }
            } else if char == "'" || char == "\"" {
                add(char, .quote)
                open = char
            } else if char == "\\", i + 1 < chars.count {
                add(char, .quote)
                i += 1
                add(chars[i], .protected)
            } else if char == " " {
                inside = false
                glyphs.append(Glyph(char: char, role: .space, word: nil))
            } else if char == ";" {
                if !commandHasWords { problem = problem ?? .emptyCommand }
                inside = false
                glyphs.append(Glyph(char: char, role: .end, word: nil))
                command += 1
                commandHasWords = false
            } else {
                if "|&<>()`~".contains(char) || !expanding && "$*?[]{}!".contains(char) || char == "#" && !inside { problem = problem ?? .beyond(char) }
                // Na primeira palavra, o `=` é uma atribuição.
                if char == "=", !commandHasWords || inside && words.count(where: { $0.command == command }) == 1 { problem = problem ?? .beyond(char) }
                add(char, .bare)
            }
            i += 1
        }
        if open != nil { problem = .openQuote }
        self.glyphs = glyphs
        self.words = words
        self.problem = problem
    }

    var commands: [[String]] {
        Dictionary(grouping: words, by: \.command).sorted { $0.key < $1.key }.map { $0.value.map(\.text) }
    }

    /// O que sai na tela, se todos os comandos são `echo` sem opções.
    var output: String? {
        let commands = commands
        guard problem == nil, !commands.isEmpty else { return nil }
        var lines: [String] = []
        for words in commands {
            guard words[0] == "echo" else { return nil }
            if words.count > 1, words[1].wholeMatch(of: /-[neE]+/) != nil { return nil }
            lines.append(words.dropFirst().joined(separator: " "))
        }
        return lines.joined(separator: "\n")
    }

    static func samples(_ lang: AppLanguage) -> [String] {
        lang == .pt
            ? ["echo um   dois      três", "echo \"um   dois      três\"", "echo um\" dois \"três", "echo '' fim", "echo a;echo b"]
            : ["echo one   two      three", "echo \"one   two      three\"", "echo one\" two \"three", "echo '' end", "echo a;echo b"]
    }

    func has(_ role: Role) -> Bool { glyphs.contains { $0.role == role } }
}

/// Uma linha passando pelas expansões do bash, na ordem dele. Conhece chaves, `$name`, `${name}`, divisão
/// em palavras, padrões de nomes de arquivo e aspas.
nonisolated struct ExpansionSketch: Sendable {
    enum Origin: Sendable { case typed, value, file }
    struct Mark: Equatable, Sendable, Identifiable {
        /// O mesmo caractere conserva o número de uma fase para a outra.
        let id: String
        let char: Character
        var origin = Origin.typed
        /// Uma aspa, ou a barra que protege: some na última fase.
        var isQuote = false
        /// Dentro de aspas duplas, o `$` ainda vale.
        var double = false
        var protected = false

        var isBare: Bool { !isQuote && !protected && !double }
    }
    struct Word: Equatable, Sendable, Identifiable {
        let id: String
        var marks: [Mark]
        /// Mesmo sem nenhum caractere dentro, umas aspas fazem um argumento.
        var hadQuotes = false
        var text: String { String(marks.map(\.char)) }
        var origin: Origin { marks.first { !$0.isQuote }?.origin ?? .typed }
    }
    enum Phase: Int, CaseIterable, Sendable { case typed, braces, variables, splitting, globs, quotes }

    private(set) var phases: [[Word]] = []
    private(set) var problem: LineSketch.Problem?

    var argv: [String] { phases.last?.map(\.text) ?? [] }
    /// Os padrões que o shell procurou na pasta, um por palavra que tem `*`, `?` ou `[` fora das aspas.
    var patterns: [GlobPattern] { phases[Phase.splitting.rawValue].compactMap { Self.pattern($0.marks).map { GlobPattern($0) } } }

    init(_ line: String, variables: [String: String], files: [String], folders: [String] = []) {
        let cut = LineSketch(line, expanding: true)
        problem = cut.problem ?? (cut.commands.count > 1 ? .beyond(";") : nil)
        var words: [Word] = []
        for (index, glyph) in cut.glyphs.enumerated() {
            guard let word = glyph.word else { continue }
            if word == words.count { words.append(Word(id: "\(word)", marks: [])) }
            let quote = glyph.role == .quote
            words[word].hadQuotes = words[word].hadQuotes || quote
            words[word].marks.append(Mark(id: "\(index)", char: glyph.char, isQuote: quote, double: glyph.double, protected: glyph.role == .protected && !glyph.double))
        }
        phases = [words]
        guard problem == nil else {
            phases = Array(repeating: words, count: Phase.allCases.count)
            return
        }
        words = words.flatMap { word in
            let all = Self.braces(word.marks)
            if all.count > 60 { problem = .beyond("{") }
            return all.enumerated().map { copy, marks in
                Word(id: copy == 0 ? word.id : "\(word.id)/\(copy)", marks: marks.map { copy == 0 ? $0 : $0.renamed("\($0.id)/\(copy)") }, hadQuotes: marks.contains(where: \.isQuote))
            }
        }
        phases.append(words)
        words = words.map { word in
            var word = word
            word.marks = replaced(word.marks, variables)
            return word
        }
        phases.append(words)
        words = words.flatMap(Self.split)
        phases.append(words)
        words = words.flatMap { word in
            let pattern = Self.pattern(word.marks)
            // O que há dentro das pastas esta figura não conhece.
            if let pattern, pattern.dropLast().contains("/") { problem = problem ?? .beyond("/") }
            let names = pattern.map { pattern in
                (word.text.hasSuffix("/") ? ([".", ".."] + folders).map { $0 + "/" } : [".", ".."] + files + folders).sorted().filter { GlobPattern(pattern).matchesFile($0) }
            } ?? []
            return names.isEmpty ? [word] : names.enumerated().map { index, name in
                Word(id: index == 0 ? word.id : "\(word.id)=\(name)", marks: name.enumerated().map { Mark(id: "\(word.id)=\(name).\($0)", char: $1, origin: .file, protected: true) })
            }
        }
        phases.append(words)
        phases.append(words.map { Word(id: $0.id, marks: $0.marks.filter { !$0.isQuote }, hadQuotes: $0.hadQuotes) })
    }

    // MARK: Chaves

    /// O mesmo caminho do bash 3.2: a primeira chave que fecha é aberta, e o resto da palavra vem depois. Se
    /// o que há dentro dela não é lista nem sequência, a palavra inteira fica como está.
    private static func braces(_ marks: [Mark]) -> [[Mark]] {
        var from = 0, pair: (open: Int, close: Int)?
        while pair == nil, let open = gobble(marks, from: from, until: "{") {
            pair = gobble(marks, from: open + 1, until: "}").map { (open, $0) }
            from = open + 1
        }
        guard let (open, close) = pair else { return [marks] }
        let inside = Array(marks[(open + 1)..<close])
        var items = [[Mark]](), start = 0, level = 0
        for (index, mark) in inside.enumerated() where mark.isBare {
            if mark.char == "{" { level += 1 }
            if mark.char == "}", level > 0 { level -= 1 }
            if mark.char == ",", level == 0 {
                items.append(Array(inside[start..<index]))
                start = index + 1
            }
        }
        if items.isEmpty {
            guard let sequence = sequence(inside) else { return [marks] }
            items = sequence
        } else {
            items = (items + [Array(inside[start...])]).flatMap(braces)
        }
        let before = Array(marks[..<open]), after = braces(Array(marks[(close + 1)...]))
        return items.flatMap { item in after.map { before + item + $0 } }
    }

    private static func gobble(_ marks: [Mark], from: Int, until target: Character) -> Int? {
        var level = 0, separators = target == "{" ? 1 : 0, index = from
        while index < marks.count {
            let mark = marks[index]
            defer { index += 1 }
            guard mark.isBare else { continue }
            // O `${` não abre chaves, e o par dele é pulado inteiro.
            if mark.char == "$", index + 1 < marks.count, marks[index + 1].char == "{" {
                while index < marks.count, marks[index].char != "}" { index += 1 }
                continue
            }
            if mark.char == target, level == 0, separators > 0 {
                if target == "{", index + 1 < marks.count, marks[index + 1].char == "}", index == 0 { continue }
                return index
            }
            if mark.char == "{" { level += 1 } else if mark.char == "}", level > 0 { level -= 1 }
            if target == "}", level == 0 {
                if mark.char == "," { separators += 1 }
                if mark.char == ".", index + 2 < marks.count, marks[index + 1].char == ".", marks[index + 2].char != "}" { separators += 1 }
            }
        }
        return nil
    }

    private static func sequence(_ marks: [Mark]) -> [[Mark]]? {
        let text = String(marks.map(\.char))
        guard marks.allSatisfy(\.isBare), let dots = text.firstRange(of: "..") else { return nil }
        let from = text[..<dots.lowerBound], to = text[dots.upperBound...]
        let values: [String]
        if let from = Int(from), let to = Int(to) {
            guard abs(from) < 1000, abs(to) < 1000 else { return nil }
            values = (from <= to ? Array(from...to) : Array((to...from).reversed())).map(String.init)
        } else if from.count == 1, to.count == 1, let low = from.first?.asciiValue, let high = to.first?.asciiValue, from.first!.isLetter, to.first!.isLetter {
            values = (low <= high ? Array(low...high) : Array((high...low).reversed())).map { String(UnicodeScalar($0)) }
        } else {
            return nil
        }
        return values.map { value in value.enumerated().map { Mark(id: "\(marks[0].id).\($0)", char: $1) } }
    }

    // MARK: Variáveis

    private mutating func replaced(_ marks: [Mark], _ variables: [String: String]) -> [Mark] {
        var result: [Mark] = [], index = 0
        while index < marks.count {
            let mark = marks[index]
            guard mark.char == "$", !mark.isQuote, !mark.protected, index + 1 < marks.count else {
                result.append(mark)
                index += 1
                continue
            }
            let same = { (other: Mark) in !other.isQuote && !other.protected && other.double == mark.double }
            var end = index + 1
            let brace = marks[end].char == "{" && same(marks[end])
            if brace { end += 1 }
            let start = end
            while end < marks.count, same(marks[end]), marks[end].char.isASCII, marks[end].char.isLetter || marks[end].char == "_" || end > start && marks[end].char.isNumber { end += 1 }
            let name = String(marks[start..<end].map(\.char))
            if brace {
                guard end < marks.count, marks[end].char == "}", !name.isEmpty else {
                    problem = problem ?? .beyond("$")
                    return marks
                }
                end += 1
            } else if name.isEmpty {
                if same(marks[start]), marks[start].char.isNumber || "@*#?-$!([".contains(marks[start].char) { problem = problem ?? .beyond("$") }
                result.append(mark)
                index += 1
                continue
            }
            result += (variables[name] ?? "").enumerated().map { Mark(id: "\(mark.id)$\($0)", char: $1, origin: .value, protected: mark.double) }
            index = end
        }
        return result
    }

    /// Só o que veio de uma variável, e está fora de aspas, é dividido.
    private static func split(_ word: Word) -> [Word] {
        var parts: [[Mark]] = [[]]
        for mark in word.marks {
            if mark.origin == .value, !mark.protected, mark.char == " " { parts.append([]) } else { parts[parts.count - 1].append(mark) }
        }
        let kept = parts.filter { !$0.isEmpty }
        return kept.enumerated().map { index, marks in Word(id: index == 0 ? word.id : "\(word.id)-\(index)", marks: marks, hadQuotes: marks.contains(where: \.isQuote)) }
    }

    /// O padrão de nomes que a palavra é, com o que está protegido escapado; nulo se ela não tem nenhum.
    private static func pattern(_ marks: [Mark]) -> String? {
        let marks = marks.filter { !$0.isQuote }
        guard marks.contains(where: { "*?[".contains($0.char) && !$0.protected && !$0.double }) else { return nil }
        return String(marks.flatMap { "*?[]!-\\".contains($0.char) && ($0.protected || $0.double) ? ["\\", $0.char] : [$0.char] })
    }
}

private nonisolated extension ExpansionSketch.Mark {
    func renamed(_ id: String) -> Self { Self(id: id, char: char, origin: origin, isQuote: isQuote, double: double, protected: protected) }
}

/// Um intervalo como `a-z`. No bash 3.2 ele segue a ordem do idioma, `aAbBcC…`, e o app roda tudo em `en_US.UTF-8`. O `grep` e o
/// `sed` só olham essa ordem para recusar um intervalo ao contrário; o que casa sai do código dos caracteres.
nonisolated struct Interval: Sendable, Equatable {
    let low: Character
    let high: Character

    var isValid: Bool { Self.inOrder(low, high) }
    func contains(_ char: Character, byCode: Bool) -> Bool {
        byCode ? low <= char && char <= high : Self.inOrder(low, char) && Self.inOrder(char, high)
    }

    private static let order = Dictionary(uniqueKeysWithValues: #"_-,;:!?.'"()[]{}@*/\&#%`^+<=>|~$0123456789aAbBcCdDeEfFgGhHiIjJkKlLmMnNoOpPqQrRsStTuUvVwWxXyYzZ"#.enumerated().map { ($1, Double($0)) })
    /// As letras com acento vêm logo depois da mesma letra sem ele, a minúscula primeiro.
    private static func place(_ char: Character) -> Double {
        order[char] ?? String(char).folding(options: .diacriticInsensitive, locale: nil).uppercased().first.flatMap { order[$0] }.map { $0 + (char.isLowercase ? 0.3 : 0.6) } ?? .infinity
    }
    private static func inOrder(_ first: Character, _ second: Character) -> Bool {
        let places = (place(first), place(second))
        return places.0 == places.1 ? first <= second : places.0 < places.1
    }
}

/// Um padrão de nomes de arquivo: `*`, `?` e colchetes.
nonisolated struct GlobPattern: Sendable {
    private enum Piece: Sendable { case any, one, literal(Character), list([Interval], classes: [String], negated: Bool) }
    private var pieces: [Piece] = []
    private let source: String
    private let byCode: Bool

    /// - byCode: os intervalos seguem o código dos caracteres, como no `grep` e no `zsh`, e não a ordem do idioma.
    init(_ pattern: String, byCode: Bool = false) {
        source = pattern
        self.byCode = byCode
        let chars = Array(pattern)
        var i = 0
        while i < chars.count {
            switch chars[i] {
            case "*": pieces.append(.any)
            case "?": pieces.append(.one)
            case "\\" where i + 1 < chars.count:
                i += 1
                pieces.append(.literal(chars[i]))
            case "[":
                if let (piece, end) = Self.list(chars, from: i) {
                    pieces.append(piece)
                    i = end
                } else {
                    pieces.append(.literal("["))
                }
            default: pieces.append(.literal(chars[i]))
            }
            i += 1
        }
    }

    /// O nome entra ou sai conforme a ordem dos intervalos: `[A-Z]*` pega o `b1` no bash, e no `zsh` não.
    func dependsOnOrder(_ name: String) -> Bool { !byCode && matchesFile(name) != GlobPattern(source, byCode: true).matchesFile(name) }

    private static func list(_ chars: [Character], from open: Int) -> (Piece, Int)? {
        var i = open + 1, intervals: [Interval] = [], classes: [String] = []
        let negated = i < chars.count && (chars[i] == "!" || chars[i] == "^")
        if negated { i += 1 }
        let first = i
        func char() -> Character {
            if chars[i] == "\\", i + 1 < chars.count { i += 1 }
            defer { i += 1 }
            return chars[i]
        }
        while i < chars.count, chars[i] != "]" || i == first {
            if chars[i...].starts(with: "[:"), let end = (i + 2..<chars.count).first(where: { chars[$0...].starts(with: ":]") }) {
                classes.append(String(chars[i + 2..<end]))
                i = end + 2
                continue
            }
            let low = char()
            if i + 1 < chars.count, chars[i] == "-", chars[i + 1] != "]" {
                i += 1
                intervals.append(Interval(low: low, high: char()))
            } else {
                intervals.append(Interval(low: low, high: low))
            }
        }
        return i < chars.count ? (.list(intervals, classes: classes, negated: negated), i) : nil
    }

    /// Numa lista de arquivos: o ponto do começo só casa com um ponto escrito, e nada atravessa a `/`.
    func matchesFile(_ name: String) -> Bool {
        if name.first == ".", case .literal(".")? = pieces.first {} else if name.first == "." { return false }
        return owners(of: name, crossingSlash: false) != nil
    }

    /// Num corte de texto, tudo casa com o `*`.
    func matches(_ text: some StringProtocol) -> Bool { owners(of: String(text), crossingSlash: true) != nil }

    /// Para cada caractere do texto, se foi uma peça curinga que o cobriu; nulo se o padrão não casa.
    func owners(of text: String, crossingSlash: Bool = false) -> [Bool]? {
        let chars = Array(text)
        var dead = Set<[Int]>()
        func walk(_ piece: Int, _ at: Int) -> [Bool]? {
            if piece == pieces.count { return at == chars.count ? [] : nil }
            if dead.contains([piece, at]) { return nil }
            var found: [Bool]?
            switch pieces[piece] {
            case .any:
                var end = at
                while found == nil, end <= chars.count {
                    found = walk(piece + 1, end).map { Array(repeating: true, count: end - at) + $0 }
                    if end < chars.count, chars[end] == "/", !crossingSlash { break }
                    end += 1
                }
            case .one: if at < chars.count, crossingSlash || chars[at] != "/" { found = walk(piece + 1, at + 1).map { [true] + $0 } }
            case .literal(let char): if at < chars.count, chars[at] == char { found = walk(piece + 1, at + 1).map { [false] + $0 } }
            case .list(let intervals, let classes, let negated):
                if at < chars.count, crossingSlash || chars[at] != "/", (intervals.contains { $0.contains(chars[at], byCode: byCode) } || classes.contains { RegexSketch.classes[$0]?(chars[at]) ?? false }) != negated { found = walk(piece + 1, at + 1).map { [true] + $0 } }
            }
            if found == nil { dead.insert([piece, at]) }
            return found
        }
        return walk(0, 0)
    }
}

/// `${nome#padrão}` e os três irmãos: onde o corte cai.
nonisolated struct TrimSketch: Sendable {
    enum Operator: String, CaseIterable, Sendable {
        case shortStart = "#", longStart = "##", shortEnd = "%", longEnd = "%%"
        var fromStart: Bool { self == .shortStart || self == .longStart }
        var longest: Bool { self == .longStart || self == .longEnd }
    }

    /// O que muda de papel dentro de `${ }`, e que a figura não desenha.
    static let unknown: Set<Character> = ["\\", "}", "'", "\"", "$", "`"]

    let value: String
    /// Os tamanhos de corte que casam com o padrão, do menor para o maior.
    let candidates: [Int]
    /// Quantos caracteres saem.
    let cut: Int
    let result: String

    init(_ value: String, _ op: Operator, _ pattern: String) {
        let glob = GlobPattern(pattern)
        self.value = value
        candidates = (0...value.count).filter { glob.matches(op.fromStart ? value.prefix($0) : value.suffix($0)) }
        cut = (op.longest ? candidates.last : candidates.first) ?? 0
        result = String(op.fromStart ? value.dropFirst(cut) : value.dropLast(cut))
    }
}
