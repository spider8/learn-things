import CodeCore
import LearnCore

/// O relatório do detector de corridas (`-race`): os dois acessos à mesma variável e, pelo código do
/// aluno, qual deles está sem trava.
struct DataRace: Equatable {
    struct Access: Hashable {
        let function: String
        let line: Int
        let writes: Bool
        let locked: Bool
    }

    /// Os acessos que caem no arquivo do aluno, na ordem do relatório e sem repetir.
    let accesses: [Access]
    /// Os dois lados têm uma linha do aluno. Num mapa, a pilha de um deles às vezes só tem o runtime.
    private let complete: Bool

    /// Os mesmos acessos com as linhas de um exemplo de capítulo, onde o app mudou algumas de lugar.
    func renumbered(_ line: (Int) -> Int?) -> DataRace {
        DataRace(accesses: accesses.map { Access(function: $0.function, line: line($0.line) ?? $0.line, writes: $0.writes, locked: $0.locked) },
                 complete: complete)
    }

    private init(accesses: [Access], complete: Bool) {
        self.accesses = accesses
        self.complete = complete
    }

    /// O relatório que mais ajuda, porque uma execução traz vários: um com os dois lados e um deles sem
    /// trava, se houver. Nil quando a saída não tem relatório nenhum.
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
            // A trava pode ter sido pega por quem chamou.
            let locked = frames.contains { locks.covers(line: $0.line, writing: writes) }
            let access = Access(function: top.function, line: top.line, writes: writes, locked: locked)
            if !accesses.contains(access) { accesses.append(access) }
        }
        self.accesses = accesses
        complete = sides == 2
    }

    /// A linha a marcar: a do acesso sem trava. O relatório começa pelo acesso mais recente, que
    /// muitas vezes é o que está certo. Se só o travado tem linha, não marca nenhuma.
    var culprit: Access? { accesses.first { !$0.locked } ?? (complete ? accesses.first : nil) }

    func message(in language: AppLanguage) -> String {
        let summary = language.t("Data race: two goroutines touched the same variable at the same time, and at least one was writing.",
                                 "Corrida de dados: duas goroutines mexeram na mesma variável ao mesmo tempo, e pelo menos uma escrevia.")
        // Com os dois acessos travados, o problema é outro (duas travas diferentes): só os lugares.
        let tellsLocks = accesses.contains { !$0.locked }
        let places = accesses.map { access in
            let action = access.writes ? language.t("writes", "escreve") : language.t("reads", "lê")
            let lock = access.locked ? language.t(" with the lock held", " com a trava") : language.t(" without a lock", " sem trava")
            return language.t("Line \(access.line): \(access.function) \(action)", "Linha \(access.line): \(access.function) \(action)")
                + (tellsLocks ? lock : "") + "."
        }
        return ([summary] + places).joined(separator: "\n")
    }

    /// `exercicio.(*Contador).Valor()` e `exercicio.Somar.func1()` viram `Valor` e `Somar`.
    static func functionName(_ frame: String) -> String {
        let path = frame.trimmingPrefix { $0.isWhitespace }.replacing(/\[\.\.\.\]|\(\)$/, with: "")
        let parts = path.split(separator: ".").filter { $0.wholeMatch(of: /(?:func|gowrap)?\d+/) == nil }
        return parts.last.map(String.init) ?? String(path)
    }
}

/// Em que linhas do código uma trava está presa, lido pelos blocos: `Lock` prende até o `Unlock` ou
/// até o bloco fechar, e um `defer` com `Unlock` só solta no fim da função.
private struct LockMap {
    private enum Hold { case none, read, write }
    private var holds: [Hold] = []

    init(_ source: String) {
        var blocks: [Hold] = [.none]
        for line in GoLanguage().withoutCommentsAndStrings(source).components(separatedBy: "\n") {
            // Numa linha que trava e usa ao mesmo tempo, vale a trava.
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
