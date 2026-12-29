/// Os oito modos de trava de tabela, do mais fraco para o mais forte.
public enum TableLock: Int, CaseIterable, Sendable, Hashable {
    case accessShare, rowShare, rowExclusive, shareUpdateExclusive, share, shareRowExclusive, exclusive, accessExclusive

    /// O nome do `LOCK TABLE` e da documentação.
    public var name: String {
        switch self {
        case .accessShare: "ACCESS SHARE"
        case .rowShare: "ROW SHARE"
        case .rowExclusive: "ROW EXCLUSIVE"
        case .shareUpdateExclusive: "SHARE UPDATE EXCLUSIVE"
        case .share: "SHARE"
        case .shareRowExclusive: "SHARE ROW EXCLUSIVE"
        case .exclusive: "EXCLUSIVE"
        case .accessExclusive: "ACCESS EXCLUSIVE"
        }
    }

    /// O nome em `pg_locks.mode`: `ACCESS SHARE` é `AccessShareLock`.
    public var catalogName: String { name.split(separator: " ").map(\.capitalized).joined() + "Lock" }

    /// A matriz da documentação, linha por linha. É simétrica.
    public func conflicts(with other: TableLock) -> Bool {
        let refused: Set<TableLock> = switch self {
        case .accessShare: [.accessExclusive]
        case .rowShare: [.exclusive, .accessExclusive]
        case .rowExclusive: [.share, .shareRowExclusive, .exclusive, .accessExclusive]
        case .shareUpdateExclusive: [.shareUpdateExclusive, .share, .shareRowExclusive, .exclusive, .accessExclusive]
        case .share: [.rowExclusive, .shareUpdateExclusive, .shareRowExclusive, .exclusive, .accessExclusive]
        case .shareRowExclusive: [.rowExclusive, .shareUpdateExclusive, .share, .shareRowExclusive, .exclusive, .accessExclusive]
        case .exclusive: Set(Self.allCases).subtracting([.accessShare])
        case .accessExclusive: Set(Self.allCases)
        }
        return refused.contains(other)
    }
}

/// Os quatro modos de trava de linha, do mais fraco para o mais forte.
public enum RowLock: Int, CaseIterable, Sendable, Hashable {
    case forKeyShare, forShare, forNoKeyUpdate, forUpdate

    public var name: String {
        switch self {
        case .forKeyShare: "FOR KEY SHARE"
        case .forShare: "FOR SHARE"
        case .forNoKeyUpdate: "FOR NO KEY UPDATE"
        case .forUpdate: "FOR UPDATE"
        }
    }

    public func conflicts(with other: RowLock) -> Bool {
        let refused: Set<RowLock> = switch self {
        case .forKeyShare: [.forUpdate]
        case .forShare: [.forNoKeyUpdate, .forUpdate]
        case .forNoKeyUpdate: [.forShare, .forNoKeyUpdate, .forUpdate]
        case .forUpdate: Set(Self.allCases)
        }
        return refused.contains(other)
    }
}

public enum LockMode: Sendable, Hashable {
    case table(TableLock)
    case row(RowLock)

    public var name: String {
        switch self {
        case .table(let mode): mode.name
        case .row(let mode): mode.name
        }
    }

    public func conflicts(with other: LockMode) -> Bool {
        switch (self, other) {
        case (.table(let a), .table(let b)): a.conflicts(with: b)
        case (.row(let a), .row(let b)): a.conflicts(with: b)
        default: false
        }
    }
}

/// Quem tem e quem espera cada trava, com a regra do servidor: um pedido entra se não conflita com
/// nenhum dono de outra sessão nem com ninguém que já espera. Senão, vai para o fim da fila.
///
/// Uma linha, uma transação e uma chave de advisory lock também são objetos. Os dois últimos usam os
/// modos de tabela, como no servidor: o dono de uma transação tem `EXCLUSIVE` nela, e quem a espera
/// pede `SHARE`.
public struct LockTable: Sendable, Equatable {
    public struct Claim: Sendable, Hashable, Identifiable {
        public let session: String
        public let mode: LockMode
        public var id: Self { self }
    }

    public struct Object: Sendable, Equatable, Identifiable {
        public let name: String
        public internal(set) var owners: [Claim] = []
        /// Na ordem de chegada.
        public internal(set) var queue: [Claim] = []
        public var id: String { name }
    }

    /// Na ordem em que foram pedidos; os sem dono nem fila saem.
    public private(set) var objects: [Object] = []

    public init() {}

    public func object(_ name: String) -> Object { objects.first { $0.name == name } ?? Object(name: name) }

    /// - Returns: se a trava saiu na hora.
    @discardableResult
    public mutating func request(_ session: String, _ name: String, _ mode: LockMode) -> Bool {
        var object = object(name)
        let claim = Claim(session: session, mode: mode)
        guard !object.owners.contains(claim) else { return true }
        // Quem já tem uma trava que barra alguém da fila entra na frente dele: esperá-lo seria um impasse.
        let mine = object.owners.filter { $0.session == session }
        let place = object.queue.firstIndex { waiting in mine.contains { $0.mode.conflicts(with: waiting.mode) } } ?? object.queue.count
        let ahead = object.queue[..<place]
        let granted = Self.enters(claim, owners: object.owners, ahead: Array(ahead))
        if granted { object.owners.append(claim) } else { object.queue.insert(claim, at: place) }
        store(object)
        return granted
    }

    /// O fim da transação: a sessão solta tudo o que tem e sai das filas.
    /// - Returns: quem conseguiu a trava por isso.
    @discardableResult
    public mutating func release(_ session: String) -> [String] { leave(session, owned: true) }

    /// Um comando que desiste de esperar, por `lock_timeout` ou por um cancelamento.
    @discardableResult
    public mutating func giveUp(_ session: String) -> [String] { leave(session, owned: false) }

    /// O mesmo que o `pg_blocking_pids`: os donos em conflito e quem está na frente na fila. Numa linha
    /// com vários donos, o servidor espera um de cada vez, e só o primeiro da fila espera por eles: os
    /// seguintes esperam por quem está na frente.
    public func blockers(of session: String) -> [String] {
        for object in objects {
            guard let place = object.queue.firstIndex(where: { $0.session == session }) else { continue }
            let mode = object.queue[place].mode
            let owners = object.owners.filter { $0.session != session && $0.mode.conflicts(with: mode) }.map(\.session)
            let ahead = object.queue[..<place].filter { $0.mode.conflicts(with: mode) }.map(\.session)
            if case .row = mode { return ahead.isEmpty ? Array(owners.prefix(1)) : ahead }
            return owners + ahead.filter { !owners.contains($0) }
        }
        return []
    }

    /// O ciclo de esperas que passa pela sessão, o que o detector de deadlocks procura.
    public func deadlock(of session: String) -> [String]? {
        func follow(_ path: [String]) -> [String]? {
            for next in blockers(of: path[path.count - 1]) {
                if next == session { return path }
                if !path.contains(next), let cycle = follow(path + [next]) { return cycle }
            }
            return nil
        }
        return follow([session])
    }

    public var waiting: [String] { objects.flatMap(\.queue).map(\.session) }

    private static func enters(_ claim: Claim, owners: [Claim], ahead: [Claim]) -> Bool {
        !owners.contains { $0.session != claim.session && $0.mode.conflicts(with: claim.mode) }
            && !ahead.contains { $0.mode.conflicts(with: claim.mode) }
    }

    private mutating func leave(_ session: String, owned: Bool) -> [String] {
        var woken: [String] = []
        for var object in objects {
            if owned { object.owners.removeAll { $0.session == session } }
            object.queue.removeAll { $0.session == session }
            var still: [Claim] = []
            for claim in object.queue {
                if Self.enters(claim, owners: object.owners, ahead: still) {
                    object.owners.append(claim)
                    woken.append(claim.session)
                } else {
                    still.append(claim)
                }
            }
            object.queue = still
            store(object)
        }
        return woken
    }

    private mutating func store(_ object: Object) {
        let empty = object.owners.isEmpty && object.queue.isEmpty
        if let index = objects.firstIndex(where: { $0.name == object.name }) {
            if empty { objects.remove(at: index) } else { objects[index] = object }
        } else if !empty {
            objects.append(object)
        }
    }
}

/// Uma troca entre sessões, comando a comando. Quem espera por quem não se escreve: sai da `LockTable`.
public struct LockScript: Sendable {
    public enum Action: Sendable {
        /// Um comando que não disputa trava nenhuma, ou algo que acontece à sessão enquanto ela espera.
        case run
        /// Pede as travas uma a uma e para na primeira que não sai. - alone: um comando fora de `BEGIN`: o
        /// quadro ainda o mostra com a trava no passo em que ela sai, e no seguinte ele já terminou.
        case request([(object: String, mode: LockMode)], alone: Bool = false)
        /// `COMMIT` ou `ROLLBACK`.
        case end
        /// Desiste de esperar, com o SQLSTATE do erro. - aborts: a transação cai junto e solta o que tinha.
        case fail(String, aborts: Bool)
    }

    public struct Step: Sendable {
        public let session: String
        public let sql: String
        public let action: Action

        public init(_ session: String, _ sql: String, _ action: Action) {
            self.session = session
            self.sql = sql
            self.action = action
        }
    }

    /// O que se vê depois de um passo.
    public struct Moment: Sendable {
        public let table: LockTable
        /// Quem espera e desde que passo.
        public let waiting: [String: Int]
        /// Quem tem uma transação aberta.
        public let open: Set<String>
        /// Quem saiu da espera neste passo.
        public let woken: [String]
    }

    public let sessions: [String]
    public let steps: [Step]
    public let moments: [Moment]

    /// Para uma história cujos momentos já vêm prontos.
    init(sessions: [String], _ steps: [Step], moments: [Moment]) {
        self.sessions = sessions
        self.steps = steps
        self.moments = moments
    }

    /// Uma sessão que espera não manda comandos: o passo dela só pode ser uma desistência.
    public init(sessions: [String], _ steps: [Step]) {
        self.sessions = sessions
        self.steps = steps
        var table = LockTable(), waiting: [String: Int] = [:], open: Set<String> = [], moments: [Moment] = []
        /// O que falta pedir a quem parou no meio de um comando.
        var rest: [String: [(object: String, mode: LockMode)]] = [:]
        var alone: Set<String> = []
        func ask(_ session: String, _ wanted: [(object: String, mode: LockMode)], at index: Int) {
            for (place, item) in wanted.enumerated() where !table.request(session, item.object, item.mode) {
                waiting[session] = waiting[session] ?? index
                rest[session] = Array(wanted[(place + 1)...])
                return
            }
            waiting[session] = nil
            rest[session] = nil
        }
        for (index, step) in steps.enumerated() {
            var woken: [String] = []
            for session in sessions where alone.contains(session) && waiting[session] == nil {
                woken += table.release(session)
                alone.remove(session)
                open.remove(session)
            }
            switch step.action {
            case .run:
                break
            case .request(let wanted, let single):
                if single { alone.insert(step.session) }
                ask(step.session, wanted, at: index)
            case .end:
                woken += table.release(step.session)
            case .fail(_, let aborts):
                woken += aborts ? table.release(step.session) : table.giveUp(step.session)
                if aborts { alone.remove(step.session) }
                waiting[step.session] = nil
                rest[step.session] = nil
            }
            for session in woken { ask(session, rest[session] ?? [], at: index) }
            switch step.action {
            case .end, .fail(_, aborts: true): open.remove(step.session)
            case .fail(_, aborts: false): break
            default: open.insert(step.session)
            }
            moments.append(Moment(table: table, waiting: waiting, open: open, woken: woken.filter { waiting[$0] == nil }))
        }
        self.moments = moments
    }
}
