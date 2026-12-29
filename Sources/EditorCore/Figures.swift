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
    /// Quantos caracteres a última ação copiou de um lugar do array para outro.
    public private(set) var copied = 0
    private var nextID: Int

    public init(before: String, gap: Int, after: String) {
        let chars = before.map(Optional.some) + Array(repeating: nil, count: gap) + after.map(Optional.some)
        cells = chars.enumerated().map { Cell(id: $0.offset, char: $0.element) }
        gapStart = before.count
        gapEnd = before.count + gap
        nextID = chars.count
    }

    public var text: String { String(cells.compactMap(\.char)) }

    /// Como no `insert` da peça: um buraco cheio dobra o array, e isso copia o texto inteiro.
    public mutating func type(_ char: Character) {
        copied = 0
        if gapStart == gapEnd {
            copied = cells.count
            let extra = cells.count
            cells.insert(contentsOf: (0..<extra).map { Cell(id: nextID + $0, char: nil) }, at: gapEnd)
            nextID += extra
            gapEnd += extra
        }
        cells[gapStart] = Cell(id: cells[gapStart].id, char: char)
        gapStart += 1
    }

    /// Leva o buraco `distance` caracteres para a direita (ou para a esquerda, se negativo).
    public mutating func move(_ distance: Int) {
        let target = min(max(gapStart + distance, 0), cells.count - (gapEnd - gapStart))
        copied = abs(target - gapStart)
        while gapStart > target {
            cells.insert(cells.remove(at: gapStart - 1), at: gapEnd - 1)
            gapStart -= 1
            gapEnd -= 1
        }
        while gapStart < target {
            cells.insert(cells.remove(at: gapEnd), at: gapStart)
            gapStart += 1
            gapEnd += 1
        }
    }
}

/// A piece table da figura, num dos quatro momentos que ela mostra.
public struct PieceSketch: Equatable, Sendable {
    public struct Piece: Equatable, Sendable {
        public let added: Bool
        public let start: Int
        public let end: Int
    }

    public static let original = "um dois tres"
    public let added: String
    public let pieces: [Piece]

    public func text(of piece: Piece) -> String {
        String(Array(piece.added ? added : Self.original)[piece.start..<piece.end])
    }

    public var text: String { pieces.map(text(of:)).joined() }

    public static let opened = PieceSketch(added: "", pieces: [.init(added: false, start: 0, end: 12)])
    /// Depois de inserir " e" na posição 2.
    public static let inserted = PieceSketch(added: " e", pieces: [
        .init(added: false, start: 0, end: 2), .init(added: true, start: 0, end: 2), .init(added: false, start: 2, end: 12),
    ])
    /// Depois de digitar " mais" em seguida, na posição 4.
    public static let typedOn = PieceSketch(added: " e mais", pieces: [
        .init(added: false, start: 0, end: 2), .init(added: true, start: 0, end: 7), .init(added: false, start: 2, end: 12),
    ])
    /// Depois de apagar "dois ", de 10 a 15.
    public static let deleted = PieceSketch(added: " e mais", pieces: [
        .init(added: false, start: 0, end: 2), .init(added: true, start: 0, end: 7),
        .init(added: false, start: 2, end: 3), .init(added: false, start: 8, end: 12),
    ])
}

/// O índice das linhas da figura: onde cada linha começa.
public struct LineIndexSketch: Sendable {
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
