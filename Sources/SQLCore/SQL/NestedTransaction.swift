import Foundation
import LearnCore

/// As transações do aluno dentro de uma que o app desfaz no fim.
///
/// Enquanto o script não gravou nada, cada BEGIN dele fecha a do app (não há o que desfazer) e abre uma de
/// verdade: o nível de isolamento, o READ ONLY e o que só dura uma transação valem como no servidor. Depois
/// da primeira gravação a do app não pode mais acabar, e as do aluno viram savepoints dentro dela: o
/// ROLLBACK desfaz o que veio depois do BEGIN, e o COMMIT confere as constraints adiadas. Só o nível de
/// isolamento não muda mais; o que ficou sem efeito sai em `unmet`.
///
/// Fora de um BEGIN, o bloco é a transação do app: um SAVEPOINT ou um SET LOCAL sem BEGIN funciona.
struct NestedTransaction {
    /// Os modos em que uma parte do script rodaria e que não valeram, na ordem dele.
    private(set) var unmet: [String] = []

    private struct Block {
        /// Uma transação do servidor, e não um pedaço da do app.
        let isReal: Bool
        var modes: TransactionModes
        /// Existe o savepoint do BEGIN.
        var hasSavepoint = false
        /// Já rodou uma consulta: o nível não muda mais.
        var isTouched = false
        var hasFailed = false
        var checkedLevel = false
        /// Os savepoints abertos, do mais antigo ao mais novo.
        var savepoints: [String] = []
        /// O que cada SET LOCAL mudou, com o valor de antes, e como ele foi escrito.
        var locals: [(name: String, before: String)] = []
        var localTexts: [String] = []
    }

    private static let begin = "app_begin", readOnly = "app_read_only", commit = "app_commit"
    /// O BEGIN do app. O primeiro nível que o script pede já vale para o cenário do exercício, que grava
    /// antes dele.
    let opening: String
    private let canRestart: Bool
    private let keepsLocals: Bool
    private let undoes: Bool
    private let controls: Bool
    /// O que vale na transação do app inteira, e se repete em cada uma que se abre no lugar dela.
    private var prologue: [String]
    private var block: Block?
    private var session: [[String?]]?
    private var restarted = false
    /// Uma transação do aluno já acabou.
    private var hasClosed = false

    /// `hasSetup`: um cenário entra na transação antes do script. `keepsLocals`: o que o corretor roda depois
    /// da resposta ainda vê os SET LOCAL dela e o que ela segurava. `continues`: o script segue depois de um erro.
    init(_ statements: [Statement], prologue: [String] = [], hasSetup: Bool = false, keepsLocals: Bool = false, continues: Bool = false) {
        let commands = statements.map { TransactionCommand($0.text) }
        controls = statements.contains { SQLText.isTxControl($0.text) }
        undoes = continues || commands.contains { if case .rollback = $0 { true } else { false } }
        canRestart = !hasSetup
        self.keepsLocals = keepsLocals
        self.prologue = prologue
        var level: TransactionModes.Level?
        for (statement, command) in zip(statements, commands) {
            if case .begin(let modes) = command { level = modes.level } else if case .setTransaction(let modes) = command { level = modes.level }
            if level != nil || SQLText.takesSnapshot(statement.text) { break }
        }
        opening = "BEGIN" + (hasSetup ? level.map { " ISOLATION LEVEL \($0.rawValue)" } ?? "" : "")
    }

    /// Abre a transação do app.
    mutating func open(on c: PGConnection) throws {
        // Um COMMIT de verdade guarda os SET de sessão do script, que o ROLLBACK do fim desfaria.
        if controls, canRestart {
            session = try c.execNow("SELECT name, pg_catalog.current_setting(name) FROM pg_catalog.pg_settings WHERE source = 'session' AND name NOT LIKE 'transaction%'").result.rows
        }
        try reopen(on: c)
    }

    private func reopen(on c: PGConnection) throws {
        try c.execNow(opening)
        for text in prologue { try c.execNow(text) }
    }

    /// Desfaz tudo e devolve a sessão como estava.
    func close(on c: PGConnection) {
        _ = try? c.execNow("ROLLBACK")
        guard restarted else { return }
        for text in ["RESET SESSION AUTHORIZATION", "RESET ROLE", "RESET ALL", "CLOSE ALL", "UNLISTEN *"] { _ = try? c.execNow(text) }
        for row in session ?? [] {
            guard let name = row[0], let value = row[1] else { continue }
            _ = try? c.execNow("SELECT pg_catalog.set_config(\(Self.literal(name)), \(Self.literal(value)), false)")
        }
    }

    /// Um comando do script: os que não controlam a transação vão direto para o servidor.
    mutating func execute(_ text: String, on c: PGConnection) throws -> (result: PGResult, notices: [String]) {
        switch TransactionCommand(text) {
        case .begin(let modes): try begin(modes, text, c)
        case .commit(let chain): try end(chain: chain, undo: false, text, c)
        case .rollback(let chain): try end(chain: chain, undo: true, text, c)
        case .prepare: try prepare(text, c)
        case .setTransaction(let modes): try setTransaction(modes, text, c)
        case .savepoint(let name): try send(text, c) { $0.savepoints.append(name) }
        case .release(let name): try send(text, c) { $0.savepoints.removeLast(from: name, inclusive: true) }
        case .rollbackTo(let name): try send(text, c) {
            $0.savepoints.removeLast(from: name, inclusive: false)
            $0.hasFailed = false
        }
        case .finishPrepared: try send(text, c)
        case nil: try run(text, c)
        }
    }

    /// Manda o comando como veio. Um erro deixa a transação do aluno falha até um ROLLBACK, como no servidor.
    private mutating func send(_ text: String, _ c: PGConnection, then update: (inout Block) -> Void = { _ in }) throws -> (result: PGResult, notices: [String]) {
        do {
            let out = try c.execNow(text)
            if var current = block { update(&current); block = current }
            return out
        } catch {
            block?.hasFailed = true
            throw error
        }
    }

    private mutating func run(_ text: String, _ c: PGConnection) throws -> (result: PGResult, notices: [String]) {
        if block?.hasFailed != true { try checkLevel(text, c) }
        let setting = SQLText.setting(text)
        var before: String?
        if let setting, setting.isLocal, block?.hasFailed == false, !keepsLocals {
            // Um parâmetro com ponto pode não existir, e o SHOW daria erro. A consulta fixaria o nível de
            // isolamento, então antes da primeira do aluno vale o valor vazio, que é o de quem nunca o definiu.
            if !setting.name.contains(".") { before = try c.execNow("SHOW \(setting.name)").result.rows.first?.first ?? nil }
            else if block?.isTouched == true { before = try c.execNow("SELECT pg_catalog.current_setting(\(Self.literal(setting.name)), true)").result.rows.first?.first ?? "" }
            else { before = "" }
        }
        let touches = SQLText.takesSnapshot(text)
        let isBlock = block != nil
        let out = try send(text, c) {
            if touches { $0.isTouched = true }
            guard let setting else { return }
            if setting.isLocal { $0.localTexts.append(text) } else { $0.locals.removeAll { $0.name == setting.name } }
            if let before { $0.locals.append((setting.name, before)) }
        }
        if !isBlock, let setting {
            prologue.removeAll { !setting.isLocal && SQLText.setting($0)?.name == setting.name }
            if setting.isLocal { prologue.append(text) }
        }
        return out
    }

    // MARK: - Abrir

    private mutating func begin(_ modes: TransactionModes, _ text: String, _ c: PGConnection) throws -> (result: PGResult, notices: [String]) {
        let tag = SQLWords(text, limit: 1).words.first == "start" ? "START TRANSACTION" : "BEGIN"
        if let current = block {
            guard !current.hasFailed else { return try c.execNow("SELECT 1") }
            if !modes.sql.isEmpty { _ = try setTransaction(modes, "SET TRANSACTION " + modes.sql, c) }
            return (PGResult(command: tag), ["WARNING:  there is already a transaction in progress"])
        }
        guard canRestart, try !hasWritten(c) else {
            try nest(modes, c)
            return (PGResult(command: tag), [])
        }
        restarted = true
        try c.execNow("COMMIT")
        let out = try c.execNow(text)
        for text in prologue { try c.execNow(text) }
        block = Block(isReal: true, modes: modes, checkedLevel: true)
        return out
    }

    private mutating func nest(_ modes: TransactionModes, _ c: PGConnection) throws {
        block = Block(isReal: false, modes: modes)
        if undoes || modes.readOnly == true {
            try c.execNow("SAVEPOINT \(Self.begin)")
            block?.hasSavepoint = true
        }
        if modes.readOnly == true { try c.execNow("SET TRANSACTION READ ONLY") }
    }

    private mutating func setTransaction(_ modes: TransactionModes, _ text: String, _ c: PGConnection) throws -> (result: PGResult, notices: [String]) {
        // Uma transação de verdade que gravou não acaba mais sozinha: só um savepoint tira dela o READ ONLY.
        guard let current = block, !current.hasFailed, try !current.isReal || current.isTouched && hasWritten(c) else {
            return try send(text, c) { $0.modes = $0.modes.overridden(by: modes) }
        }
        if let level = modes.level, current.isTouched || !current.savepoints.isEmpty, level != (try currentLevel(c)) { return try send(text, c) }
        if modes.readOnly == true, current.modes.readOnly != true {
            try c.execNow("SAVEPOINT \(Self.readOnly)")
            block?.savepoints.append(Self.readOnly)
            try c.execNow("SET TRANSACTION READ ONLY")
        } else if modes.readOnly == false, current.modes.readOnly == true {
            if current.isTouched {
                do { return try send(text, c) } catch var e as PGError {
                    // O savepoint é do app: sem ele a recusa do servidor seria esta.
                    if current.savepoints.isEmpty { e.message = "transaction read-write mode must be set before any query" }
                    throw e
                }
            }
            try leaveReadOnly(c)
        }
        block?.modes = current.modes.overridden(by: modes)
        if modes.level != nil { block?.checkedLevel = current.isReal }
        return (PGResult(command: "SET"), [])
    }

    /// O nível desta transação é o da do app, e o que o aluno pediu pode ser outro.
    /// Sem um nível escrito, a diferença só existe para quem a procura.
    private mutating func checkLevel(_ text: String, _ c: PGConnection) throws {
        let asked = block?.modes.level
        guard controls, block?.checkedLevel != true, asked != nil || text.contains(/transaction_isolation|SIReadLock/.ignoresCase()) else { return }
        let current = block ?? Block(isReal: false, modes: TransactionModes())
        // Antes do primeiro BEGIN quem manda é a transação do app, que o aluno pode ter mudado.
        guard block != nil || hasClosed else { return }
        block?.checkedLevel = true
        var missing = TransactionModes()
        let wanted = try asked ?? level(of: "default_transaction_isolation", c)
        if let wanted, wanted != (try currentLevel(c)) { missing.level = wanted }
        // Fora de uma serializável só de leitura o DEFERRABLE não faz nada.
        if current.modes.deferrable == true, wanted == .serializable, current.modes.readOnly == true { missing.deferrable = true }
        if missing != TransactionModes(), !unmet.contains(missing.sql) { unmet.append(missing.sql) }
    }

    private func currentLevel(_ c: PGConnection) throws -> TransactionModes.Level? { try level(of: "transaction_isolation", c) }

    /// Com SHOW, que não conta como a primeira consulta da transação.
    private func level(of setting: String, _ c: PGConnection) throws -> TransactionModes.Level? {
        (try c.execNow("SHOW \(setting)").result.rows.first?.first ?? nil).flatMap { TransactionModes.Level(rawValue: $0.uppercased()) }
    }

    // MARK: - Fechar

    private mutating func end(chain: Bool, undo: Bool, _ text: String, _ c: PGConnection) throws -> (result: PGResult, notices: [String]) {
        defer { hasClosed = true }
        guard let current = block else {
            guard !chain else {
                throw PGError(code: "25P01", message: "\(undo ? "ROLLBACK" : "COMMIT") AND CHAIN can only be used in transaction blocks")
            }
            return (PGResult(command: undo ? "ROLLBACK" : "COMMIT"), ["WARNING:  there is no transaction in progress"])
        }
        let undone = undo || current.hasFailed
        // O corretor confere depois da resposta o que a última transação dela segurava, como um lock: o COMMIT de
        // verdade o soltaria. Uma só de leitura acaba mesmo, ou o que vem depois não gravaria.
        let isHeld = keepsLocals && !chain && current.modes.readOnly != true
        if current.isReal, try undone || !isHeld && !hasWritten(c) {
            block = nil
            do {
                let out = try c.execNow(text)
                if !undone, keepsLocals { prologue += current.localTexts }
                if chain { block = Block(isReal: true, modes: current.modes, checkedLevel: true) } else { try reopen(on: c) }
                return out
            } catch {
                try reopen(on: c)
                throw error
            }
        }
        if undone { try undoNested(current, c) } else {
            try keepNested(current, c)
            if keepsLocals { prologue += current.localTexts }
        }
        block = nil
        if chain { try nest(current.modes, c) }
        return (PGResult(command: undone ? "ROLLBACK" : "COMMIT"), [])
    }

    private func undoNested(_ current: Block, _ c: PGConnection) throws {
        try c.execNow("ROLLBACK TO SAVEPOINT \(Self.begin); RELEASE SAVEPOINT \(Self.begin)")
    }

    /// O COMMIT de uma transação que gravou: ela continua aberta até o app a desfazer, mas o que só durava até
    /// o COMMIT acaba aqui.
    private mutating func keepNested(_ current: Block, _ c: PGConnection) throws {
        do {
            // Desfeito em seguida: o SET CONSTRAINTS valeria também para o que vem depois do COMMIT.
            try c.execNow("SAVEPOINT \(Self.commit); SET CONSTRAINTS ALL IMMEDIATE; ROLLBACK TO SAVEPOINT \(Self.commit); RELEASE SAVEPOINT \(Self.commit)")
        } catch {
            block = nil
            if current.isReal { try c.execNow("ROLLBACK"); try reopen(on: c) } else if current.hasSavepoint { try undoNested(current, c) }
            throw error
        }
        if current.modes.readOnly == true { try leaveReadOnly(c) }
        if let oldest = block?.savepoints.first { try c.execNow("RELEASE SAVEPOINT \(oldest)") }
        for local in current.locals.reversed() {
            try c.execNow("SELECT pg_catalog.set_config(\(Self.literal(local.name)), \(Self.literal(local.before)), true)")
        }
        if current.hasSavepoint { try c.execNow("RELEASE SAVEPOINT \(Self.begin)") }
    }

    /// Uma transação só de leitura não volta a gravar, a não ser desfazendo o que a deixou assim.
    private mutating func leaveReadOnly(_ c: PGConnection) throws {
        if block?.savepoints.contains(Self.readOnly) == true {
            try c.execNow("ROLLBACK TO SAVEPOINT \(Self.readOnly)")
            block?.savepoints.removeLast(from: Self.readOnly, inclusive: false)
        } else if block?.hasSavepoint == true {
            try c.execNow("ROLLBACK TO SAVEPOINT \(Self.begin)")
            block?.savepoints = []
        }
    }

    private mutating func prepare(_ text: String, _ c: PGConnection) throws -> (result: PGResult, notices: [String]) {
        guard let current = block else { return (PGResult(command: "ROLLBACK"), ["WARNING:  there is no transaction in progress"]) }
        guard !current.hasFailed else { return try end(chain: false, undo: true, "ROLLBACK", c) }
        // Com o recurso ligado ela sobreviveria ao ROLLBACK do app, e o banco não poderia mais ser apagado.
        guard try c.execNow("SHOW max_prepared_transactions").result.rows == [["0"]] else {
            throw PGError(code: "0A000", message: AppLanguage.current.t(
                "PREPARE TRANSACTION leaves the transaction stored in the server, and here the script is rolled back at the end",
                "O PREPARE TRANSACTION deixa a transação guardada no servidor, e aqui o script é desfeito ao final"))
        }
        block = nil
        defer { _ = try? reopen(on: c) }
        return try c.execNow(text)
    }

    /// Se a transação aberta gravou algo. Numa que falhou não há o que guardar.
    private func hasWritten(_ c: PGConnection) throws -> Bool {
        guard !c.isInFailedTransaction else { return false }
        return try c.execNow("SELECT pg_catalog.pg_current_xact_id_if_assigned() IS NOT NULL").result.rows == [["t"]]
    }

    private static func literal(_ text: String) -> String { "'" + text.replacingOccurrences(of: "'", with: "''") + "'" }
}

private extension [String] {
    /// Tira o que veio depois de `name`, e ele também se `inclusive`. O mais novo com esse nome é o que vale.
    mutating func removeLast(from name: String, inclusive: Bool) {
        guard let i = lastIndex(of: name) else { return }
        removeSubrange((inclusive ? i : i + 1)...)
    }
}

extension SQLText {
    private static let snapshotless: Set<String> = ["set", "reset", "show", "lock", "fetch", "move", "listen", "unlisten", "notify", "checkpoint"]

    /// Se o comando é uma "consulta" para o SET TRANSACTION, que só vale antes da primeira.
    static func takesSnapshot(_ text: String) -> Bool {
        if case .setTransaction = TransactionCommand(text) { return false }
        guard let word = SQLWords(text, limit: 1).words.first else { return false }
        return TransactionCommand(text) == nil ? !snapshotless.contains(word) : isSavepoint(text)
    }

    private static func isSavepoint(_ text: String) -> Bool {
        if case .savepoint = TransactionCommand(text) { true } else { false }
    }

    /// O parâmetro que um SET ou RESET muda, e se só até o fim da transação.
    static func setting(_ text: String) -> (name: String, isLocal: Bool)? {
        guard let first = SQLWords(text, limit: 1).words.first, first == "set" || first == "reset" else { return nil }
        var words = SQLWords(text, limit: 8).words.dropFirst()
        let isLocal = words.first == "local"
        if isLocal || words.first == "session", words.dropFirst().first != "authorization" { words.removeFirst() }
        if words.starts(with: ["time", "zone"]) { return ("timezone", isLocal) }
        if words.starts(with: ["session", "authorization"]) { return ("session_authorization", isLocal) }
        guard var name = words.popFirst(), !["constraints", "session", "transaction", "all", "names", "xml"].contains(name) else { return nil }
        while words.first == ".", let next = words.dropFirst().first {
            name += "." + next
            words.removeFirst(2)
        }
        return (name.replacingOccurrences(of: "\"", with: ""), isLocal)
    }
}
