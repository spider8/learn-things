import CodeCore
import LearnCore

/// The race detector's (`-race`) report: the two accesses to the same variable and, in the
/// learner's code, which of them is unlocked.
struct DataRace: Equatable {
    struct Access: Hashable {
        let function: String
        let line: Int
        let writes: Bool
        let locked: Bool
        /// The access is in the anonymous function run by a goroutine created in `function`, and
        /// not in `function`.
        var inGoroutine = false
    }

    /// The accesses that fall in the learner's file, in the report's order and without repeats.
    let accesses: [Access]
    /// Both sides have a line of the learner's. In a map, the stack of one of them sometimes only
    /// has the runtime.
    private let complete: Bool

    /// The same accesses with the lines of a chapter example, where the app moved some of them.
    func renumbered(_ line: (Int) -> Int?) -> DataRace {
        DataRace(accesses: accesses.map { Access(function: $0.function, line: line($0.line) ?? $0.line, writes: $0.writes, locked: $0.locked, inGoroutine: $0.inGoroutine) },
                 complete: complete)
    }

    private init(accesses: [Access], complete: Bool) {
        self.accesses = accesses
        self.complete = complete
    }

    /// The most helpful report, because a run brings several: one with both sides and one of them
    /// unlocked, if there is one. Nil when the output has no report at all.
    init?(in output: String, file: String, source: String) {
        let locks = LockMap(source)
        let races = output.components(separatedBy: "WARNING: DATA RACE").dropFirst().map {
            DataRace(report: $0, file: file, locks: locks)
        }
        func unlocked(_ race: DataRace) -> Bool { race.accesses.contains { !$0.locked } }
        guard let best = races.first(where: { $0.complete && unlocked($0) }) ?? races.first(where: unlocked)
            ?? races.first(where: \.complete) ?? races.first else { return nil }
        self = best
    }

    private init(report: String, file: String, locks: LockMap) {
        let sections = report.components(separatedBy: "\n").drop(while: \.isEmpty).prefix { !$0.hasPrefix("=====") }
            .split(separator: "")
        var accesses: [Access] = []
        var sides = 0
        for section in sections {
            guard let header = section.first,
                  let m = header.firstMatch(of: /^(?:Previous )?(?:atomic )?(read|write) at 0x/.ignoresCase()) else { continue }
            let writes = m.output.1.lowercased() == "write"
            let stack = Array(section)
            let frames = stack.indices.dropFirst().compactMap { i -> (function: String, line: Int)? in
                TestOutput.frames(in: stack[i], file: file).first.map { (Self.functionName(stack[i - 1]), $0.line) }
            }
            guard let top = frames.first else { continue }
            sides += 1
            // The lock may have been taken by the caller.
            let locked = frames.contains { locks.covers(line: $0.line, writing: writes) }
            let access = Access(function: top.function, line: top.line, writes: writes, locked: locked,
                                inGoroutine: Self.startsAnonymousGoroutine(stack, file: file))
            if !accesses.contains(access) { accesses.append(access) }
        }
        self.accesses = accesses
        complete = sides == 2
    }

    /// The line to mark: that of the unlocked access. The report starts with the most recent
    /// access, which is often the correct one. If only the locked one has a line, it marks none.
    var culprit: Access? { accesses.first { !$0.locked } ?? (complete ? accesses.first : nil) }

    func message(in language: AppLanguage) -> String {
        let summary = language.t("Data race: two goroutines touched the same variable at the same time, and at least one was writing.",
                                 "Corrida de dados: duas goroutines mexeram na mesma variável ao mesmo tempo, e pelo menos uma escrevia.")
        // With both accesses locked, the problem is another one (two different locks): only the places.
        let tellsLocks = accesses.contains { !$0.locked }
        let places = accesses.enumerated().map { i, access in
            let again = accesses[..<i].contains { $0.inGoroutine && $0.function == access.function }
            let who = !access.inGoroutine ? access.function
                : again ? language.t("another anonymous goroutine created in ", "outra goroutine anônima criada em ") + access.function
                : language.t("an anonymous goroutine created in ", "uma goroutine anônima criada em ") + access.function
            let action = access.writes ? language.t("writes", "escreve") : language.t("reads", "lê")
            let lock = access.locked ? language.t(" with the lock held", " com a trava") : language.t(" without a lock", " sem trava")
            return language.t("Line \(access.line): \(who) \(action)", "Linha \(access.line): \(who) \(action)")
                + (tellsLocks ? lock : "") + "."
        }
        return ([summary] + places).joined(separator: "\n")
    }

    /// The access is in an anonymous function (`main.main.func1`) and the goroutine started in it:
    /// below it on the stack there is only the `go` wrapper (`gowrap1`). An anonymous one called by
    /// another function still carries the name of the one containing it.
    private static func startsAnonymousGoroutine(_ stack: [String], file: String) -> Bool {
        guard let header = stack.first, !header.contains("main goroutine") else { return false }
        // The functions have two spaces in front; the files, six.
        let names = stack.dropFirst().filter { $0.hasPrefix("  ") && !$0.hasPrefix("   ") }
        let places = stack.dropFirst().filter { $0.hasPrefix("   ") }
        guard names.count == places.count,
              let top = places.firstIndex(where: { !TestOutput.frames(in: $0, file: file).isEmpty }) else { return false }
        let start = Array(names)[places.distance(from: places.startIndex, to: top)...]
        return start.first?.contains(/\.func\d+(?:\.\d+)*\(\)$/) == true
            && start.dropFirst().allSatisfy { $0.contains(/\.gowrap\d+\(\)$/) || $0.contains(" sync.") }
    }

    /// `exercise.(*Counter).Value()` and `exercise.Add.func1()` become `Value` and `Add`.
    static func functionName(_ frame: String) -> String {
        let path = frame.trimmingPrefix { $0.isWhitespace }.replacing(/\[\.\.\.\]|\(\)$/, with: "")
        let parts = path.split(separator: ".").filter { $0.wholeMatch(of: /(?:func|gowrap)?\d+/) == nil }
        return parts.last.map(String.init) ?? String(path)
    }
}

/// On which lines of the code a lock is held, read by blocks: `Lock` holds until `Unlock` or until
/// the block closes, and a `defer` with `Unlock` only releases at the end of the function.
private struct LockMap {
    private enum Hold { case none, read, write }
    private var holds: [Hold] = []

    init(_ source: String) {
        var blocks: [Hold] = [.none]
        for line in GoLanguage().withoutCommentsAndStrings(source).components(separatedBy: "\n") {
            // On a line that locks and uses at the same time, the lock counts.
            var held = blocks.last ?? .none
            for token in line.matches(of: /defer\s+[\w.]+\.R?Unlock\(\)|\.(?:RLock|Lock|RUnlock|Unlock)\(\)|[{}]/) {
                switch token.output {
                case "{": blocks.append(blocks.last ?? .none)
                case "}": if blocks.count > 1 { blocks.removeLast() }
                case ".Lock()": blocks[blocks.count - 1] = .write
                case ".RLock()": blocks[blocks.count - 1] = .read
                case ".Unlock()", ".RUnlock()": blocks[blocks.count - 1] = .none
                default: continue
                }
                if let last = blocks.last, last != .none { held = last }
            }
            holds.append(held)
        }
    }

    func covers(line: Int, writing: Bool) -> Bool {
        guard holds.indices.contains(line - 1) else { return false }
        return holds[line - 1] == .write || (holds[line - 1] == .read && !writing)
    }
}
