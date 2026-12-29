/// As figuras dos capítulos e enunciados. No Markdown, cada uma é um bloco ```` ```figure <id> ````
/// com a legenda dentro; o desenho mora no EditorUI.
public enum EditorFigure: String, CaseIterable, Sendable {
    case bytes, openText = "open-text", bufferContract = "buffer-contract"
    case lineArray = "line-array", gapBuffer = "gap-buffer", pieceTable = "piece-table", lineIndex = "line-index", costs
    case editorLoop = "editor-loop", editorState = "editor-state", kiloLoop = "kilo-loop", cursorModes = "cursor-modes"
    case commandSentence = "command-sentence", verbNoun = "verb-noun", commandPipeline = "command-pipeline"
    case rangeKinds = "range-kinds", rangeExceptions = "range-exceptions", registerPut = "register-put", cursorLanding = "cursor-landing"
    case changeRecorder = "change-recorder", undoDot = "undo-dot"
    case commandGrammar = "command-grammar", commandWords = "command-words"
}

public struct TextPos: Equatable, Sendable {
    public let row: Int
    public let col: Int

    public init(_ row: Int, _ col: Int) {
        self.row = row
        self.col = col
    }
}

/// Um trecho de texto: caracteres, com o fim de fora, ou linhas inteiras.
public enum TextSpan: Equatable, Sendable {
    case chars(TextPos, TextPos)
    case lines(Int, Int)

    public var isLines: Bool {
        if case .lines = self { true } else { false }
    }

    public func contains(row: Int, col: Int) -> Bool {
        switch self {
        case .lines(let first, let last): row >= first && row <= last
        case .chars(let a, let b): (row, col) >= (a.row, a.col) && (row, col) < (b.row, b.col)
        }
    }
}

/// Um comando rodado num texto pequeno, com tudo o que uma figura mostra dele. Os testes rodam cada
/// um no editor de referência e comparam.
public struct EditExample: Equatable, Sendable {
    public let keys: String
    public let before: [String]
    public let cursor: TextPos
    public let after: [String]
    public let landing: TextPos
    /// O que o operador levou, em `before`.
    public let taken: TextSpan?
    /// O que a colagem pôs, em `after`.
    public let added: TextSpan?
    public let register: String
    /// Se o comando termina no modo Inserção.
    public let inserting: Bool

    init(_ keys: String, _ before: [String], _ cursor: TextPos, to after: [String], _ landing: TextPos,
         taken: TextSpan? = nil, added: TextSpan? = nil, register: String = "", inserting: Bool = false) {
        self.keys = keys
        self.before = before
        self.cursor = cursor
        self.after = after
        self.landing = landing
        self.taken = taken
        self.added = added
        self.register = register
        self.inserting = inserting
    }
}

extension EditExample {
    private static let text = ["um dois tres", "mais uma", "fim"]

    public static let dw = EditExample("dw", text, .init(0, 3), to: ["um tres", "mais uma", "fim"], .init(0, 3),
                                       taken: .chars(.init(0, 3), .init(0, 8)), register: "dois ")
    public static let de = EditExample("de", text, .init(0, 3), to: ["um  tres", "mais uma", "fim"], .init(0, 3),
                                       taken: .chars(.init(0, 3), .init(0, 7)), register: "dois")
    public static let dj = EditExample("dj", text, .init(0, 3), to: ["fim"], .init(0, 0),
                                       taken: .lines(0, 1), register: "um dois tres\nmais uma\n")
    public static let dft = EditExample("dft", text, .init(0, 3), to: ["um res", "mais uma", "fim"], .init(0, 3),
                                        taken: .chars(.init(0, 3), .init(0, 9)), register: "dois t")
    public static let diw = EditExample("diw", text, .init(0, 3), to: ["um  tres", "mais uma", "fim"], .init(0, 3),
                                        taken: .chars(.init(0, 3), .init(0, 7)), register: "dois")

    // As exceções do Vim.
    public static let cw = EditExample("cw", ["um dois tres"], .init(0, 3), to: ["um  tres"], .init(0, 3),
                                       taken: .chars(.init(0, 3), .init(0, 7)), register: "dois", inserting: true)
    public static let dwAtLineEnd = EditExample("dw", ["um dois", "tres"], .init(0, 3), to: ["um ", "tres"], .init(0, 2),
                                                taken: .chars(.init(0, 3), .init(0, 7)), register: "dois")
    public static let dbAtLineStart = EditExample("db", ["um dois", "tres"], .init(1, 0), to: ["um ", "tres"], .init(0, 2),
                                                  taken: .chars(.init(0, 3), .init(0, 7)), register: "dois")
    public static let d3w = EditExample("d3w", ["  um dois", "tres", "fim"], .init(0, 2), to: ["fim"], .init(0, 0),
                                        taken: .lines(0, 1), register: "  um dois\ntres\n")
    public static let dh = EditExample("dh", ["um"], .init(0, 0), to: ["um"], .init(0, 0))
    public static let dl = EditExample("dl", ["um"], .init(0, 1), to: ["u"], .init(0, 0),
                                       taken: .chars(.init(0, 1), .init(0, 2)), register: "m")

    // O registrador e a colagem.
    public static let yyp = EditExample("yyp", ["um", "dois"], .init(0, 1), to: ["um", "um", "dois"], .init(1, 0),
                                        taken: .lines(0, 0), added: .lines(1, 1), register: "um\n")
    public static let ywp = EditExample("ywp", ["um dois"], .init(0, 0), to: ["uum m dois"], .init(0, 3),
                                        taken: .chars(.init(0, 0), .init(0, 3)), added: .chars(.init(0, 1), .init(0, 4)), register: "um ")

    // Onde o cursor cai.
    public static let dd = EditExample("dd", ["um", "  dois"], .init(0, 0), to: ["  dois"], .init(0, 2),
                                       taken: .lines(0, 0), register: "um\n")
    public static let yiw = EditExample("yiw", ["um dois"], .init(0, 5), to: ["um dois"], .init(0, 3),
                                        taken: .chars(.init(0, 3), .init(0, 7)), register: "dois")
    public static let yy = EditExample("yy", ["um dois"], .init(0, 5), to: ["um dois"], .init(0, 5),
                                       taken: .lines(0, 0), register: "um dois\n")
    public static let y2wp = EditExample("y2wp", ["um dois", "tres"], .init(0, 3), to: ["um ddois", "tresois", "tres"], .init(0, 4),
                                         taken: .chars(.init(0, 3), .init(1, 4)), added: .chars(.init(0, 4), .init(1, 4)), register: "dois\ntres")
    public static let yypIndented = EditExample("yyp", ["um", "  dois"], .init(1, 4), to: ["um", "  dois", "  dois"], .init(2, 2),
                                                taken: .lines(1, 1), added: .lines(2, 2), register: "  dois\n")

    // O laço do editor, uma tecla por volta.
    public static let l = EditExample("l", ["um dois"], .init(0, 0), to: ["um dois"], .init(0, 1))
    public static let x = EditExample("x", ["um dois"], .init(0, 1), to: ["u dois"], .init(0, 1),
                                      taken: .chars(.init(0, 1), .init(0, 2)), register: "m")

    /// `cwazul<Esc>`, uma tecla a mais de cada vez.
    public static let recorded: [EditExample] = [
        ("cw", "cor = ", 6), ("cwa", "cor = a", 7), ("cwaz", "cor = az", 8), ("cwazu", "cor = azu", 9),
        ("cwazul", "cor = azul", 10), ("cwazul<Esc>", "cor = azul", 9),
    ].map { keys, line, col in
        EditExample(keys, ["cor = verde"], .init(0, 6), to: [line], .init(0, col),
                    taken: .chars(.init(0, 6), .init(0, 11)), register: "verde", inserting: !keys.hasSuffix("<Esc>"))
    }

    public static let all: [EditExample] = [
        dw, de, dj, dft, diw, cw, dwAtLineEnd, dbAtLineStart, d3w, dh, dl, yyp, ywp, dd, yiw, yy, y2wp, yypIndented, l, x,
    ] + recorded + RangeExample.all.map(\.edit)
}

/// O gap buffer da figura: células com identidade, para o desenho saber qual caractere andou.
public struct GapSketch: Sendable {
    public struct Cell: Identifiable, Equatable, Sendable {
        public let id: Int
        public let char: Character?
    }

    public private(set) var cells: [Cell]
    public private(set) var gapStart: Int
    public private(set) var gapEnd: Int
    /// As células dos caracteres que a última ação copiou de um lugar do array para outro.
    public private(set) var moved: Set<Int> = []
    /// Quantos caracteres todas as ações copiaram até aqui.
    public private(set) var total = 0
    private var nextID: Int

    public init(before: String, gap: Int, after: String) {
        let chars = before.map(Optional.some) + Array(repeating: nil, count: gap) + after.map(Optional.some)
        cells = chars.enumerated().map { Cell(id: $0.offset, char: $0.element) }
        gapStart = before.count
        gapEnd = before.count + gap
        nextID = chars.count
    }

    public var text: String { String(cells.compactMap(\.char)) }
    public var copied: Int { moved.count }
    public var isFull: Bool { gapStart == gapEnd }

    /// Como no `insert` da peça: um buraco cheio dobra o array, e isso copia o texto inteiro.
    public mutating func type(_ char: Character) {
        moved = []
        if isFull {
            moved = Set(cells.map(\.id))
            let extra = cells.count
            cells.insert(contentsOf: (0..<extra).map { Cell(id: nextID + $0, char: nil) }, at: gapEnd)
            nextID += extra
            gapEnd += extra
        }
        total += copied
        cells[gapStart] = Cell(id: cells[gapStart].id, char: char)
        gapStart += 1
    }

    /// Apaga o caractere antes do buraco: a casa dele passa a ser do buraco, e nada se move.
    public mutating func erase() {
        guard gapStart > 0 else { return }
        moved = []
        gapStart -= 1
        cells[gapStart] = Cell(id: cells[gapStart].id, char: nil)
    }

    /// Leva o buraco para a posição `target` do texto.
    public mutating func move(to target: Int) {
        moved = []
        while gapStart > target {
            moved.insert(cells[gapStart - 1].id)
            cells.insert(cells.remove(at: gapStart - 1), at: gapEnd - 1)
            gapStart -= 1
            gapEnd -= 1
        }
        while gapStart < target {
            moved.insert(cells[gapEnd].id)
            cells.insert(cells.remove(at: gapEnd), at: gapStart)
            gapStart += 1
            gapEnd += 1
        }
        total += copied
    }
}

/// A piece table da figura: as duas strings, a lista de pedaços e o que a última edição fez dela.
public struct PieceSketch: Equatable, Sendable {
    public struct Piece: Identifiable, Equatable, Sendable {
        /// O pedaço que cresce ou perde uma ponta continua o mesmo; o que nasce de um corte é outro.
        public let id: Int
        public let added: Bool
        public let start: Int
        public let end: Int
        public var length: Int { end - start }
    }

    public enum Outcome: Equatable, Sendable {
        case opened
        /// A inserção caiu no meio de um pedaço, numa divisa, ou onde o último texto digitado acabou.
        case split, border, grew
        /// Quantos pedaços a remoção cortou e quantos ela tirou da lista.
        case removed(cut: Int, gone: Int)
    }

    public static let original = "um dois tres"
    public private(set) var added = ""
    public private(set) var pieces = [Piece(id: 0, added: false, start: 0, end: 12)]
    public private(set) var outcome = Outcome.opened
    private var nextID = 1

    public init() {}

    public func text(of piece: Piece) -> String {
        String(Array(piece.added ? added : Self.original)[piece.start..<piece.end])
    }

    public var text: String { pieces.map(text(of:)).joined() }
    public var length: Int { pieces.reduce(0) { $0 + $1.length } }

    private mutating func piece(_ added: Bool, _ start: Int, _ end: Int) -> Piece {
        defer { nextID += 1 }
        return Piece(id: nextID, added: added, start: start, end: end)
    }

    public mutating func insert(_ at: Int, _ text: String) {
        let start = added.count
        added += text
        var index = 0, inside = at
        while index < pieces.count, inside > pieces[index].length {
            inside -= pieces[index].length
            index += 1
        }
        let fresh = piece(true, start, start + text.count)
        guard index < pieces.count else {
            pieces.append(fresh)
            return outcome = .border
        }
        let old = pieces[index]
        if inside == 0 {
            pieces.insert(fresh, at: index)
            outcome = .border
        } else if inside < old.length {
            pieces.replaceSubrange(index...index, with: [
                Piece(id: old.id, added: old.added, start: old.start, end: old.start + inside), fresh, piece(old.added, old.start + inside, old.end),
            ])
            outcome = .split
        } else if old.added, old.end == start {
            pieces[index] = Piece(id: old.id, added: true, start: old.start, end: old.end + text.count)
            outcome = .grew
        } else {
            pieces.insert(fresh, at: index + 1)
            outcome = .border
        }
    }

    public mutating func delete(_ from: Int, _ to: Int) {
        var kept: [Piece] = [], position = 0, cut = 0, gone = 0
        for old in pieces {
            let a = position, b = position + old.length
            position = b
            guard b > from, a < to else {
                kept.append(old)
                continue
            }
            if a < from { kept.append(Piece(id: old.id, added: old.added, start: old.start, end: old.start + from - a)) }
            if b > to {
                let start = old.start + to - a
                kept.append(a < from ? piece(old.added, start, old.end) : Piece(id: old.id, added: old.added, start: start, end: old.end))
            }
            if a >= from, b <= to { gone += 1 } else { cut += 1 }
        }
        pieces = kept
        outcome = .removed(cut: cut, gone: gone)
    }

    /// Os quatro momentos que a figura guarda como atalho: abrir, inserir no meio, digitar em seguida, apagar.
    public static let moments: [PieceSketch] = {
        var sketch = PieceSketch(), all = [sketch]
        sketch.insert(2, " e"); all.append(sketch)
        sketch.insert(4, " mais"); all.append(sketch)
        sketch.delete(10, 15); all.append(sketch)
        return all
    }()
}

/// O índice das linhas da figura: onde cada linha começa.
public struct LineIndexSketch: Sendable {
    public static let example = "um\ndois\ntres"

    public let text: String
    public let starts: [Int]

    public init(_ text: String) {
        self.text = text
        starts = [0] + text.enumerated().filter { $0.element == "\n" }.map { $0.offset + 1 }
    }

    /// A linha de uma posição: o último começo que não passa dela.
    public func row(of position: Int) -> Int {
        var low = 0, high = starts.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if starts[middle] <= position { low = middle } else { high = middle - 1 }
        }
        return low
    }
}

/// Uma edição vista pelo índice das linhas: que começos ficam, quais são somados, quais somem e quais nascem.
public struct LineIndexEdit: Sendable {
    public struct Start: Equatable, Sendable {
        /// - shifted: o quanto a edição somou. - gone: a linha perdeu a quebra que vinha antes. - born: veio de uma quebra nova.
        public enum Fate: Equatable, Sendable { case kept, shifted(Int), gone, born }
        public let value: Int
        public let fate: Fate

        public init(value: Int, fate: Fate) {
            self.value = value
            self.fate = fate
        }
    }

    public let before: LineIndexSketch
    public let after: LineIndexSketch
    /// Os começos de antes, com o que acontece com cada um, e os de depois, com o que os trouxe.
    public let old: [Start]
    public let new: [Start]

    public init(_ text: String, insert added: String, at position: Int) {
        let chars = Array(text)
        before = LineIndexSketch(text)
        after = LineIndexSketch(String(chars[..<position]) + added + String(chars[position...]))
        let row = before.row(of: position)
        func fate(_ line: Int) -> Start.Fate { line <= row ? .kept : .shifted(added.count) }
        old = before.starts.enumerated().map { Start(value: $0.element, fate: fate($0.offset)) }
        let born = added.enumerated().filter { $0.element == "\n" }.map { Start(value: position + $0.offset + 1, fate: .born) }
        let kept = before.starts.enumerated().map { line, start in Start(value: line <= row ? start : start + added.count, fate: fate(line)) }
        new = Array(kept[...row]) + born + Array(kept[(row + 1)...])
    }

    public init(_ text: String, deleteFrom from: Int, to: Int) {
        let chars = Array(text)
        before = LineIndexSketch(text)
        after = LineIndexSketch(String(chars[..<from]) + String(chars[to...]))
        old = before.starts.map { Start(value: $0, fate: $0 <= from ? .kept : $0 <= to ? .gone : .shifted(from - to)) }
        new = old.filter { $0.fate != .gone }.map { start in
            if case .shifted(let by) = start.fate { Start(value: start.value + by, fate: start.fate) } else { start }
        }
    }
}
