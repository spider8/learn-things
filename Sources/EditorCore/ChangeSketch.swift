/// The keys entering the command reader one by one: the slot each one takes and the answer.
public struct ReaderSketch: Equatable, Sendable {
    /// The grammar's slots, in order.
    public enum Slot: Int, CaseIterable, Sendable { case count, op, innerCount, motion, char }
    public enum Answer: String, Sendable { case pending, done, cancel, invalid }

    public let keys: [String]
    /// Nil for a key that has no slot, such as `<Esc>`.
    public let slots: [Slot?]
    public let answers: [Answer]

    /// What is in a slot after `count` keys.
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

/// The two undo stacks at each command.
public struct HistoryStory: Equatable, Sendable {
    public struct Step: Equatable, Sendable {
        public let keys: String
        public let text: String
        public let cursor: Int
        /// The changes, by number, with the most recent at the end.
        public let done: [Int]
        public let undone: [Int]
        /// Those a new change threw away in this step.
        public let dropped: [Int]
        public let beeps: Bool
    }

    public let steps: [Step]
    /// Each change's keys, by its number, counting from 1.
    public let changes: [Int: String]

    /// - commands: the keys, the text after them and the cursor's column.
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

/// The same keys in Vim's tree. The text states are numbered in the order they were created.
public enum UndoTree {
    public static let states = ["verde", "azul", "rosa"]
    /// The state each one came from.
    public static let parents: [Int?] = [nil, 0, 0]

    public struct Step: Equatable, Sendable {
        public let keys: String
        public let state: Int
        /// How many states exist so far.
        public let born: Int
    }

    public static let steps: [Step] = [
        Step(keys: "", state: 0, born: 1), Step(keys: "cwazul<Esc>", state: 1, born: 2), Step(keys: "u", state: 0, born: 2),
        Step(keys: "cwrosa<Esc>", state: 2, born: 3), Step(keys: "g-", state: 1, born: 3), Step(keys: "g-", state: 0, born: 3),
        Step(keys: "g+", state: 1, born: 3), Step(keys: "g+", state: 2, born: 3),
    ]

    /// What the course's stack has at each step: `g-` and `g+` aren't its keys.
    public static let stack = HistoryStory(start: "cor = verde", cursor: 6, [
        ("cwazul<Esc>", "cor = azul", 9), ("u", "cor = verde", 6), ("cwrosa<Esc>", "cor = rosa", 9),
        ("g-", "cor = rosa", 9), ("g-", "cor = rosa", 9), ("g+", "cor = rosa", 9), ("g+", "cor = rosa", 9),
    ])
}

/// `verde verde verde` with the same change on each word: the first one typed, the others with the dot.
public enum DotSketch {
    public static let word = "verde"
    public static let typed = "azul"

    /// - letters: which letter of each word the cursor is on when the change starts.
    /// - inner: `ciw` instead of `cw`.
    /// Returns each word split into what stayed of the old one and what was typed.
    public static func words(_ letters: [Int], inner: Bool) -> [(kept: String, typed: String)] {
        letters.map { (inner ? "" : String(word.prefix($0)), typed) }
    }
}

/// What is on disk if the power goes out at instant `time`, from 0 to 1, in each way of saving.
public struct SaveSketch: Equatable, Sendable {
    public enum Way: CaseIterable, Sendable { case over, beside }
    public enum Stage: Equatable, Sendable { case untouched, cut, writing, written, synced, renamed }

    /// The file the name points to: how much of it is the old text and how much the new.
    public struct File: Equatable, Sendable {
        public var old: Double
        public var new: Double
        public var whole: Bool { old == 1 && new == 0 || old == 0 && new == 1 }
    }

    public let way: Way
    public let time: Double
    /// Without `fsync`, `write` returns with the text still in the system's memory, and the rename
    /// may reach the disk before it.
    public let synced: Bool

    public init(_ way: Way, at time: Double, synced: Bool = true) {
        self.way = way
        self.time = time
        self.synced = synced
    }

    /// Where each stage ends on the timeline.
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

    /// How much of the new text has left the program.
    public var progress: Double {
        let ends = Self.ends(way)
        let from = way == .over ? ends[0] : 0, to = way == .over ? ends[1] : ends[0]
        return min(max((time - from) / (to - from), 0), 1)
    }

    /// The file beside it, which disappears from the directory when it takes the other one's name.
    public var aside: File? {
        way == .beside && time > 0 && stage != .renamed ? File(old: 0, new: progress) : nil
    }

    /// Between the end of `write` and that of `fsync`, the text of the side file may not have
    /// reached the disk.
    public var asideIsCertain: Bool { stage == .writing || stage == .synced && synced }

    /// The file with the usual name, after powering back on. Nil when there is no way to know.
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
