import Foundation
import LearnCore

/// The learner's transactions inside one the app rolls back at the end.
///
/// While the script hasn't written anything, each of its BEGINs closes the app's one (there is
/// nothing to undo) and opens a real one: the isolation level, READ ONLY and whatever only lasts
/// one transaction work as on the server. After the first write the app's one can't end anymore,
/// and the learner's become savepoints inside it: ROLLBACK undoes what came after the BEGIN, and
/// COMMIT checks the deferred constraints. Only the isolation level no longer changes; what had no
/// effect comes out in `unmet`. What an imitated COMMIT doesn't do, such as releasing a lock or
/// giving the next transaction another number, comes out in `gaps`, and only when the script looks
/// at it afterwards.
///
/// Outside a BEGIN, the block is the app's transaction: a SAVEPOINT or a SET LOCAL without BEGIN works.
struct NestedTransaction {
    /// The modes in which part of the script should have run and that didn't apply, in its order.
    private(set) var unmet: [String] = []
    private(set) var gaps: [CommitGap] = []

    private struct Block {
        /// A server transaction, not a piece of the app's.
        let isReal: Bool
        var modes: TransactionModes
        /// The BEGIN's savepoint exists.
        var hasSavepoint = false
        /// A query has already run: the level doesn't change anymore.
        var isTouched = false
        var hasFailed = false
        var checkedLevel = false
        /// The open savepoints, from oldest to newest.
        var savepoints: [String] = []
        /// What each SET LOCAL changed, with the value from before, and how it was written.
        var locals: [(name: String, before: String)] = []
        var localTexts: [String] = []
        /// What its COMMIT would end, and the imitated one leaves.
        var endsWithCommit: Set<CommitGap> = []
    }

    private static let begin = "app_begin", readOnly = "app_read_only", commit = "app_commit"
    /// The app's BEGIN. The first level the script asks for already applies to the exercise's
    /// scenario, which writes before it.
    let opening: String
    private let canRestart: Bool
    private let keepsLocals: Bool
    private let undoes: Bool
    private let controls: Bool
    /// What applies to the app's whole transaction, and is repeated in each one opened in its place.
    private var prologue: [String]
    private var block: Block?
    private var session: [[String?]]?
    private var restarted = false
    /// One of the learner's transactions has already ended.
    private var hasClosed = false
    /// Some learner transaction began or ended only in the imitation.
    private var isImitating = false
    /// What commands outside a BEGIN created and a COMMIT would end.
    private var loose: Set<CommitGap> = []
    /// What should already have ended at a COMMIT.
    private var overdue: Set<CommitGap> = []
    /// A replication slot isn't part of the transaction: the app's ROLLBACK doesn't remove it.
    private let makesSlots: Bool
    private var slots: [String] = []

    /// `hasSetup`: a scenario enters the transaction before the script. `keepsLocals`: what the
    /// grader runs after the answer still sees its SET LOCALs and what it was holding. `continues`:
    /// the script goes on after an error.
    init(_ statements: [Statement], prologue: [String] = [], hasSetup: Bool = false, keepsLocals: Bool = false, continues: Bool = false) {
        let commands = statements.map { TransactionCommand($0.text) }
        controls = statements.contains { SQLText.isTxControl($0.text) }
        undoes = continues || commands.contains { if case .rollback = $0 { true } else { false } }
        canRestart = !hasSetup
        makesSlots = statements.contains { $0.text.contains(/_replication_slot/.ignoresCase()) }
        self.keepsLocals = keepsLocals
        self.prologue = prologue
        var level: TransactionModes.Level?
        for (statement, command) in zip(statements, commands) {
            if case .begin(let modes) = command { level = modes.level } else if case .setTransaction(let modes) = command { level = modes.level }
            if level != nil || SQLText.takesSnapshot(statement.text) { break }
        }
        opening = "BEGIN" + (hasSetup ? level.map { " ISOLATION LEVEL \($0.rawValue)" } ?? "" : "")
    }

    /// Opens the app's transaction.
    mutating func open(on c: PGConnection) throws {
        // A real COMMIT keeps the script's session SETs, which the final ROLLBACK would undo.
        if controls, canRestart {
            session = try c.execNow("SELECT name, pg_catalog.current_setting(name) FROM pg_catalog.pg_settings WHERE source = 'session' AND name NOT LIKE 'transaction%'").result.rows
        }
        if makesSlots { slots = try Self.slotNames(c) }
        try reopen(on: c)
    }

    private static func slotNames(_ c: PGConnection) throws -> [String] {
        try c.execNow("SELECT slot_name FROM pg_catalog.pg_replication_slots").result.rows.compactMap { $0[0] }
    }

    private func reopen(on c: PGConnection) throws {
        try c.execNow(opening)
        for text in prologue { try c.execNow(text) }
    }

    /// Undoes everything and returns the session as it was.
    func close(on c: PGConnection) {
        _ = try? c.execNow("ROLLBACK")
        if makesSlots {
            for slot in (try? Self.slotNames(c)) ?? [] where !slots.contains(slot) { _ = try? c.execNow("SELECT pg_catalog.pg_drop_replication_slot(\(Self.literal(slot)))") }
        }
        guard restarted else { return }
        for text in ["RESET SESSION AUTHORIZATION", "RESET ROLE", "RESET ALL", "CLOSE ALL", "UNLISTEN *"] { _ = try? c.execNow(text) }
        for row in session ?? [] {
            guard let name = row[0], let value = row[1] else { continue }
            _ = try? c.execNow("SELECT pg_catalog.set_config(\(Self.literal(name)), \(Self.literal(value)), false)")
        }
    }

    /// One command of the script: those that don't control the transaction go straight to the server.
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

    /// Sends the command as it came. An error leaves the learner's transaction failed until a
    /// ROLLBACK, as on the server.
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
            // A dotted parameter may not exist, and SHOW would raise an error. The query would fix
            // the isolation level, so before the learner's first one the value is taken as empty,
            // which is what someone who never set it has.
            if !setting.name.contains(".") { before = try c.execNow("SHOW \(setting.name)").result.rows.first?.first ?? nil }
            else if block?.isTouched == true { before = try c.execNow("SELECT pg_catalog.current_setting(\(Self.literal(setting.name)), true)").result.rows.first?.first ?? "" }
            else { before = "" }
        }
        let touches = SQLText.takesSnapshot(text)
        let isBlock = block != nil
        // The grader's check comes after the answer, and what it looks at isn't the learner's.
        let looked = keepsLocals ? [] : CommitGap.seen(by: text, imitating: isImitating, overdue: overdue)
        let ending = CommitGap.ended(byCommitAfter: text)
        let out = try send(text, c) {
            $0.endsWithCommit.formUnion(ending)
            if touches { $0.isTouched = true }
            guard let setting else { return }
            if setting.isLocal { $0.localTexts.append(text) } else { $0.locals.removeAll { $0.name == setting.name } }
            if let before { $0.locals.append((setting.name, before)) }
        }
        if !isBlock { loose.formUnion(ending) }
        gaps += looked.filter { !gaps.contains($0) }
        if !isBlock, let setting {
            prologue.removeAll { !setting.isLocal && SQLText.setting($0)?.name == setting.name }
            if setting.isLocal { prologue.append(text) }
        }
        return out
    }

    // MARK: - Open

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
        isImitating = true
        if undoes || modes.readOnly == true {
            try c.execNow("SAVEPOINT \(Self.begin)")
            block?.hasSavepoint = true
        }
        if modes.readOnly == true { try c.execNow("SET TRANSACTION READ ONLY") }
    }

    private mutating func setTransaction(_ modes: TransactionModes, _ text: String, _ c: PGConnection) throws -> (result: PGResult, notices: [String]) {
        // A real transaction that has written doesn't end on its own anymore: only a savepoint
        // takes READ ONLY off it.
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
                    // The savepoint is the app's: without it the server's refusal would be this one.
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

    /// This transaction's level is that of the app's, and what the learner asked for may be
    /// another.
    /// With no level written, the difference only exists for someone who looks for it.
    private mutating func checkLevel(_ text: String, _ c: PGConnection) throws {
        let asked = block?.modes.level
        guard controls, block?.checkedLevel != true, asked != nil || text.contains(/transaction_isolation|SIReadLock/.ignoresCase()) else { return }
        let current = block ?? Block(isReal: false, modes: TransactionModes())
        // Before the first BEGIN the app's transaction rules, and the learner may have changed it.
        guard block != nil || hasClosed else { return }
        block?.checkedLevel = true
        var missing = TransactionModes()
        let wanted = try asked ?? level(of: "default_transaction_isolation", c)
        if let wanted, wanted != (try currentLevel(c)) { missing.level = wanted }
        // Outside a read-only serializable one, DEFERRABLE does nothing.
        if current.modes.deferrable == true, wanted == .serializable, current.modes.readOnly == true { missing.deferrable = true }
        if missing != TransactionModes(), !unmet.contains(missing.sql) { unmet.append(missing.sql) }
    }

    private func currentLevel(_ c: PGConnection) throws -> TransactionModes.Level? { try level(of: "transaction_isolation", c) }

    /// With SHOW, which doesn't count as the transaction's first query.
    private func level(of setting: String, _ c: PGConnection) throws -> TransactionModes.Level? {
        (try c.execNow("SHOW \(setting)").result.rows.first?.first ?? nil).flatMap { TransactionModes.Level(rawValue: $0.uppercased()) }
    }

    // MARK: - Close

    private mutating func end(chain: Bool, undo: Bool, _ text: String, _ c: PGConnection) throws -> (result: PGResult, notices: [String]) {
        defer { hasClosed = true }
        guard let current = block else {
            guard !chain else {
                throw PGError(code: "25P01", message: "\(undo ? "ROLLBACK" : "COMMIT") AND CHAIN can only be used in transaction blocks")
            }
            if !undo {
                overdue.formUnion(loose)
                if try hasWritten(c) { isImitating = true }
            }
            return (PGResult(command: undo ? "ROLLBACK" : "COMMIT"), ["WARNING:  there is no transaction in progress"])
        }
        let undone = undo || current.hasFailed
        // After the answer, the grader checks what its last transaction was holding, such as a
        // lock: a real COMMIT would release it. A read-only one really ends, or what comes next
        // couldn't write.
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

    /// The COMMIT of a transaction that wrote: it stays open until the app rolls it back, but what
    /// only lasted until COMMIT ends here.
    private mutating func keepNested(_ current: Block, _ c: PGConnection) throws {
        isImitating = true
        overdue.formUnion(current.endsWithCommit.union(loose))
        do {
            // Undone right away: SET CONSTRAINTS would also apply to what comes after the COMMIT.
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

    /// A read-only transaction can't write again, except by undoing what made it so.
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
        // With the feature on, it would survive the app's ROLLBACK, and the database couldn't be
        // dropped anymore.
        guard try c.execNow("SHOW max_prepared_transactions").result.rows == [["0"]] else {
            throw PGError(code: "0A000", message: AppLanguage.current.t(
                "PREPARE TRANSACTION leaves the transaction stored in the server, and here the script is rolled back at the end",
                "O PREPARE TRANSACTION deixa a transação guardada no servidor, e aqui o script é desfeito ao final"))
        }
        block = nil
        defer { _ = try? reopen(on: c) }
        return try c.execNow(text)
    }

    /// Whether the open transaction has written anything. A failed one has nothing to keep.
    private func hasWritten(_ c: PGConnection) throws -> Bool {
        guard !c.isInFailedTransaction else { return false }
        return try c.execNow("SELECT pg_catalog.pg_current_xact_id_if_assigned() IS NOT NULL").result.rows == [["t"]]
    }

    static func literal(_ text: String) -> String { "'" + text.replacingOccurrences(of: "'", with: "''") + "'" }
}

/// What a COMMIT does and the imitated one doesn't: the app's transaction stays open until the end
/// of the script.
public enum CommitGap: Hashable, Sendable {
    /// The following transactions have the same number and the same time as the first.
    case identity
    /// The ON COMMIT DROP table is still there, and so are the rows of the ON COMMIT DELETE ROWS one.
    case temporaryTable
    case cursor
    case locks
    /// `set_config(…, true)`: the app undoes SET LOCAL.
    case localSetting
    /// What reads pages, counts or a transaction's status still sees it in progress.
    case status

    /// What the command would show differently after a real COMMIT.
    fileprivate static func seen(by text: String, imitating: Bool, overdue: Set<CommitGap>) -> [CommitGap] {
        guard imitating || !overdue.isEmpty else { return [] }
        func has(_ words: Regex<some Any>) -> Bool { text.contains(words.ignoresCase().wordBoundaryKind(.simple)) }
        var out: [CommitGap] = []
        if has(/\b(now|transaction_timestamp|pg_current_xact_id(_if_assigned)?|txid_current(_if_assigned)?|pg_current_snapshot|txid_current_snapshot|age)\s*\(|\b(current_(date|time|timestamp)|localtime(stamp)?|xmin|xmax|xact_start|backend_xid)\b/) { out.append(.identity) }
        if has(/\bpg_locks\b/) { out.append(.locks) }
        if has(/\b(pg_xact_status|txid_status|heap_page_items|heap_page_item_attrs|pgstattuple|pg_visibility\w*|pg_stat_(all|user|xact)_\w+|pg_stat_get_\w+|pg_current_wal\w*|pg_get_wal\w*)\b/) { out.append(.status) }
        if overdue.contains(.cursor), has(/^\s*(fetch|move|close)\b|\bpg_cursors\b/) { out.append(.cursor) }
        return out + [.temporaryTable, .localSetting].filter(overdue.contains)
    }

    /// What the command created that only lasts until COMMIT.
    fileprivate static func ended(byCommitAfter text: String) -> Set<CommitGap> {
        func has(_ words: Regex<some Any>) -> Bool { text.contains(words.ignoresCase().wordBoundaryKind(.simple)) }
        var out: Set<CommitGap> = []
        if has(/\bon\s+commit\s+(drop|delete\s+rows)\b/) { out.insert(.temporaryTable) }
        if has(/^\s*declare\b/), !has(/\bwith\s+hold\b/) { out.insert(.cursor) }
        if has(/\bset_config\s*\([\s\S]*,\s*(true|'t(rue)?')\s*\)/) { out.insert(.localSetting) }
        return out
    }
}

private extension [String] {
    /// Removes what came after `name`, and it too if `inclusive`. The newest one with that name is
    /// the one that counts.
    mutating func removeLast(from name: String, inclusive: Bool) {
        guard let i = lastIndex(of: name) else { return }
        removeSubrange((inclusive ? i : i + 1)...)
    }
}

extension SQLText {
    private static let snapshotless: Set<String> = ["set", "reset", "show", "lock", "fetch", "move", "listen", "unlisten", "notify", "checkpoint"]

    /// Whether the command is a "query" for SET TRANSACTION, which only works before the first one.
    static func takesSnapshot(_ text: String) -> Bool {
        if case .setTransaction = TransactionCommand(text) { return false }
        guard let word = SQLWords(text, limit: 1).words.first else { return false }
        return TransactionCommand(text) == nil ? !snapshotless.contains(word) : isSavepoint(text)
    }

    private static func isSavepoint(_ text: String) -> Bool {
        if case .savepoint = TransactionCommand(text) { true } else { false }
    }

    /// The parameter a SET or RESET changes, and whether only until the end of the transaction.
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
