/// Um snapshot como o servidor o escreve: `xmin:xmax:xip`.
public struct Snapshot: Equatable, Sendable, CustomStringConvertible {
    public let xmin: Int
    public let xmax: Int
    public let running: [Int]

    public init(xmin: Int, xmax: Int, running: [Int]) {
        self.xmin = xmin
        self.xmax = xmax
        self.running = running
    }

    public var description: String { "\(xmin):\(xmax):" + running.map(String.init).joined(separator: ",") }

    /// O xid já tinha terminado quando a foto foi tirada?
    public func finished(_ xid: Int) -> Bool { xid < xmax && !running.contains(xid) }
}

/// A linha 2 de `hist` e as três transações que escreveram nela: a 10 cria, a 11 e a 12 atualizam. O aluno escolhe o
/// momento do snapshot e o que cada transação fez, e a história continua possível: a 12 espera a 11 terminar.
public struct RowHistory: Equatable, Sendable {
    public enum Fate: String, CaseIterable, Sendable { case committed, running, aborted }

    public struct Version: Equatable, Sendable {
        public let value: String
        public let xmin: Int
        public var xmax = 0
    }

    /// O veredito de uma versão, com a regra da lista do capítulo que o decidiu.
    public struct Verdict: Equatable, Sendable {
        public enum Reason: Sendable { case creatorNotFinished, creatorAborted, creatorLater, neverEnded, enderAborted, enderNotFinished, enderLater, ended }
        public let reason: Reason
        public var rule: Int {
            switch reason {
            case .creatorNotFinished, .creatorAborted, .creatorLater: 2
            case .neverEnded, .enderAborted: 3
            case .enderNotFinished, .enderLater, .ended: 5
            }
        }
        public var visible: Bool { rule == 3 || reason == .enderNotFinished || reason == .enderLater }
    }

    public static let xids = [10, 11, 12]
    /// O primeiro xid que ainda não tinha começado na hora do snapshot, de 11 a 13.
    public var next = 12
    public var eleven = Fate.committed
    /// O que a 12 fez, se a 11 já tinha terminado. Senão ela está esperando.
    public var twelve = Fate.committed

    public init(next: Int = 12, eleven: Fate = .committed, twelve: Fate = .committed) {
        self.next = next
        self.eleven = eleven
        self.twelve = twelve
    }

    public func fate(_ xid: Int) -> Fate {
        switch xid {
        case 10: .committed
        case 11: eleven
        default: eleven == .running ? .running : twelve
        }
    }

    public var versions: [Version] {
        let first = Version(value: "b", xmin: 10, xmax: eleven == .aborted ? 12 : 11)
        // A 12 atualiza a versão que vale: `b2`, ou `b` de novo se a 11 abortou. Enquanto a 11 roda, ela espera.
        return switch eleven {
        case .committed: [first, Version(value: "b2", xmin: 11, xmax: 12), Version(value: "b3", xmin: 12)]
        case .running: [first, Version(value: "b2", xmin: 11)]
        case .aborted: [first, Version(value: "b2", xmin: 11), Version(value: "b3", xmin: 12)]
        }
    }

    /// O `xmax` é o maior xid já terminado mais um; quem roda acima dele não entra na lista.
    public var snapshot: Snapshot {
        let started = Self.xids.filter { $0 < next }
        let xmax = (started.filter { fate($0) != .running }.max() ?? 9) + 1
        let running = started.filter { fate($0) == .running && $0 < xmax }
        return Snapshot(xmin: running.min() ?? xmax, xmax: xmax, running: running)
    }

    public func verdict(_ version: Version) -> Verdict {
        if version.xmin >= next { return Verdict(reason: .creatorLater) }
        guard snapshot.finished(version.xmin) else { return Verdict(reason: .creatorNotFinished) }
        if fate(version.xmin) == .aborted { return Verdict(reason: .creatorAborted) }
        if version.xmax == 0 { return Verdict(reason: .neverEnded) }
        if version.xmax >= next { return Verdict(reason: .enderLater) }
        guard snapshot.finished(version.xmax) else { return Verdict(reason: .enderNotFinished) }
        return Verdict(reason: fate(version.xmax) == .aborted ? .enderAborted : .ended)
    }
}

/// O contador do laboratório do horizonte: uma linha atualizada 20 vezes com uma sessão esquecida aberta.
public struct HorizonStory: Sendable {
    public enum Session: String, CaseIterable, Sendable { case readCommitted, repeatableRead, repeatableReadLate, wroteElsewhere }
    public enum Act: Sendable { case opens, tenUpdates, tenMore, vacuum, commits, vacuumAgain }

    public struct Moment: Equatable, Sendable {
        /// As versões que existem, pela ordem em que nasceram: a 0 é a do `INSERT`, no xid 100.
        public var versions: [Int]
        /// O primeiro xid que alguém ainda pode precisar; as versões mortas antes dele podem sair.
        public var horizon: Int
        /// Onde a sessão A parou, se ela segura alguma coisa.
        public var held: Int?
        public var removed = 0
        public var next: Int
    }

    public static let acts: [Act] = [.opens, .tenUpdates, .tenMore, .vacuum, .commits, .vacuumAgain]
    public static let first = 100
    public let session: Session
    public let moments: [Moment]

    /// O xid que terminou a versão, ou nada para a viva. A sessão que escreveu em outra tabela gastou o 101.
    public func ended(_ version: Int, latest: Int) -> Int? { version == latest ? nil : Self.first + version + 1 + (session == .wroteElsewhere ? 1 : 0) }

    public init(_ session: Session) {
        self.session = session
        let shift = session == .wroteElsewhere ? 1 : 0
        var moments: [Moment] = [], held: Int?, versions = [0], latest = 0
        for act in Self.acts {
            var removed = 0
            switch act {
            case .opens: held = session == .repeatableRead || session == .wroteElsewhere ? Self.first + 1 : nil
            case .tenUpdates, .tenMore:
                versions += (latest + 1)...(latest + 10)
                latest += 10
                if act == .tenUpdates, session == .repeatableReadLate { held = Self.first + latest + 1 }
            case .vacuum, .vacuumAgain:
                let horizon = held ?? Self.first + latest + 1 + shift, before = versions.count
                versions.removeAll { $0 != latest && Self.first + $0 + 1 + shift < horizon }
                removed = before - versions.count
            case .commits: held = nil
            }
            let next = Self.first + latest + 1 + shift
            moments.append(Moment(versions: versions, horizon: held ?? next, held: held, removed: removed, next: next))
        }
        self.moments = moments
    }
}
