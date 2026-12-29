/// As teclas entrando uma a uma no leitor de comandos: a casa que cada uma ocupa e a resposta.
public struct ReaderSketch: Equatable, Sendable {
    /// As casas da gramática, na ordem.
    public enum Slot: Int, CaseIterable, Sendable { case count, op, innerCount, motion, char }
    public enum Answer: String, Sendable { case pending, done, cancel, invalid }

    public let keys: [String]
    /// Nulo para a tecla que não tem casa, como o `<Esc>`.
    public let slots: [Slot?]
    public let answers: [Answer]

    /// O que está numa casa depois de `count` teclas.
    public func text(in slot: Slot, after count: Int) -> String {
        zip(keys, slots).prefix(count).filter { $0.1 == slot }.map(\.0).joined()
    }

    public static let all: [ReaderSketch] = [
        ReaderSketch(keys: ["2", "d", "3", "w"], slots: [.count, .op, .innerCount, .motion], answers: [.pending, .pending, .pending, .done]),
        ReaderSketch(keys: ["c", "i", "w"], slots: [.op, .motion, .motion], answers: [.pending, .pending, .done]),
        ReaderSketch(keys: ["d", "f", "x"], slots: [.op, .motion, .char], answers: [.pending, .pending, .done]),
        ReaderSketch(keys: ["1", "0", "j"], slots: [.count, .count, .motion], answers: [.pending, .pending, .done]),
        ReaderSketch(keys: ["d", "0"], slots: [.op, .motion], answers: [.pending, .done]),
        ReaderSketch(keys: ["d", "i", "5"], slots: [.op, .motion, .motion], answers: [.pending, .pending, .invalid]),
        ReaderSketch(keys: ["2", "d", "<Esc>"], slots: [.count, .op, nil], answers: [.pending, .pending, .cancel]),
    ]
}

/// As duas pilhas do desfazer a cada comando.
public struct HistoryStory: Equatable, Sendable {
    public struct Step: Equatable, Sendable {
        public let keys: String
        public let text: String
        public let cursor: Int
        /// As mudanças, pelo número, com a mais recente no fim.
        public let done: [Int]
        public let undone: [Int]
        /// As que uma mudança nova jogou fora neste passo.
        public let dropped: [Int]
        public let beeps: Bool
    }

    public let steps: [Step]
    /// As teclas de cada mudança, pelo número dela, a contar de 1.
    public let changes: [Int: String]

    /// - commands: as teclas, o texto depois delas e a coluna do cursor.
    init(start: String, cursor: Int, _ commands: [(keys: String, text: String, cursor: Int)]) {
        var done: [Int] = [], undone: [Int] = [], changes: [Int: String] = [:]
        var steps = [Step(keys: "", text: start, cursor: cursor, done: [], undone: [], dropped: [], beeps: false)]
        for command in commands {
            var dropped: [Int] = [], beeps = false
            switch command.keys {
            case "u": if let last = done.popLast() { undone.append(last) } else { beeps = true }
            case "<C-r>": if let last = undone.popLast() { done.append(last) } else { beeps = true }
            case "g-", "g+": break
            default:
                changes[changes.count + 1] = command.keys
                done.append(changes.count)
                dropped = undone
                undone = []
            }
            steps.append(Step(keys: command.keys, text: command.text, cursor: command.cursor, done: done, undone: undone, dropped: dropped, beeps: beeps))
        }
        self.steps = steps
        self.changes = changes
    }

    public static let stacks = HistoryStory(start: "um dois tres", cursor: 0, [
        ("x", "m dois tres", 0), ("dw", "dois tres", 0), ("x", "ois tres", 0),
        ("u", "dois tres", 0), ("u", "m dois tres", 0), ("<C-r>", "dois tres", 0), ("u", "m dois tres", 0),
        ("D", "", 0), ("<C-r>", "", 0),
    ])
}

/// As mesmas teclas na árvore do Vim. Os estados do texto são numerados na ordem em que nasceram.
public enum UndoTree {
    public static let states = ["verde", "azul", "rosa"]
    /// O estado de onde cada um saiu.
    public static let parents: [Int?] = [nil, 0, 0]

    public struct Step: Equatable, Sendable {
        public let keys: String
        public let state: Int
        /// Quantos estados já existem.
        public let born: Int
    }

    public static let steps: [Step] = [
        Step(keys: "", state: 0, born: 1), Step(keys: "cwazul<Esc>", state: 1, born: 2), Step(keys: "u", state: 0, born: 2),
        Step(keys: "cwrosa<Esc>", state: 2, born: 3), Step(keys: "g-", state: 1, born: 3), Step(keys: "g-", state: 0, born: 3),
        Step(keys: "g+", state: 1, born: 3), Step(keys: "g+", state: 2, born: 3),
    ]

    /// O que a pilha do curso tem em cada passo: o `g-` e o `g+` não são teclas dela.
    public static let stack = HistoryStory(start: "cor = verde", cursor: 6, [
        ("cwazul<Esc>", "cor = azul", 9), ("u", "cor = verde", 6), ("cwrosa<Esc>", "cor = rosa", 9),
        ("g-", "cor = rosa", 9), ("g-", "cor = rosa", 9), ("g+", "cor = rosa", 9), ("g+", "cor = rosa", 9),
    ])
}

/// `verde verde verde` com a mesma mudança em cada palavra: a primeira digitada, as outras com o ponto.
public enum DotSketch {
    public static let word = "verde"
    public static let typed = "azul"

    /// - letters: em que letra de cada palavra o cursor está quando a mudança começa.
    /// - inner: `ciw` em vez de `cw`.
    /// Devolve cada palavra partida no que ficou da antiga e no que foi digitado.
    public static func words(_ letters: [Int], inner: Bool) -> [(kept: String, typed: String)] {
        letters.map { (inner ? "" : String(word.prefix($0)), typed) }
    }
}

/// O que há no disco se a luz cai no instante `time`, de 0 a 1, em cada jeito de gravar.
public struct SaveSketch: Equatable, Sendable {
    public enum Way: CaseIterable, Sendable { case over, beside }
    public enum Stage: Equatable, Sendable { case untouched, cut, writing, written, synced, renamed }

    /// O arquivo que o nome aponta: quanto dele é do texto velho e quanto do novo.
    public struct File: Equatable, Sendable {
        public var old: Double
        public var new: Double
        public var whole: Bool { old == 1 && new == 0 || old == 0 && new == 1 }
    }

    public let way: Way
    public let time: Double
    /// Sem `fsync`, o `write` volta com o texto ainda na memória do sistema, e a troca de nome pode
    /// chegar ao disco antes dele.
    public let synced: Bool

    public init(_ way: Way, at time: Double, synced: Bool = true) {
        self.way = way
        self.time = time
        self.synced = synced
    }

    /// Onde cada etapa termina na linha do tempo.
    public static func ends(_ way: Way) -> [Double] {
        way == .over ? [0.16, 0.7, 0.9] : [0.48, 0.72, 0.9]
    }

    public var stage: Stage {
        let ends = Self.ends(way)
        if time <= 0 { return .untouched }
        switch way {
        case .over: return time < ends[0] ? .untouched : time < ends[0] + 0.03 ? .cut : time < ends[1] ? .writing : time < ends[2] ? .written : .synced
        case .beside: return time < ends[0] ? .writing : time < ends[1] ? .written : time < ends[2] ? .synced : .renamed
        }
    }

    /// Quanto do texto novo já saiu do programa.
    public var progress: Double {
        let ends = Self.ends(way)
        let from = way == .over ? ends[0] : 0, to = way == .over ? ends[1] : ends[0]
        return min(max((time - from) / (to - from), 0), 1)
    }

    /// O arquivo ao lado, que some do diretório quando toma o nome do outro.
    public var aside: File? {
        way == .beside && time > 0 && stage != .renamed ? File(old: 0, new: progress) : nil
    }

    /// Entre o fim do `write` e o do `fsync`, o texto do arquivo ao lado pode não ter chegado ao disco.
    public var asideIsCertain: Bool { stage == .writing || stage == .synced && synced }

    /// O arquivo com o nome de sempre, depois de religar. Nulo quando não dá para saber.
    public var file: File? {
        switch way {
        case .over:
            switch stage {
            case .untouched: File(old: 1, new: 0)
            case .written: nil
            case .synced: synced ? File(old: 0, new: 1) : nil
            default: File(old: 0, new: progress)
            }
        case .beside: stage == .renamed ? (synced ? File(old: 0, new: 1) : nil) : File(old: 1, new: 0)
        }
    }
}
