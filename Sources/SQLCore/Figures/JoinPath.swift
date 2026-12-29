/// Uma junção de `contas` com `eventos`, linha a linha, por um dos quatro caminhos.
package struct JoinPath: Sendable {
    package enum Way: String, CaseIterable, Sendable { case loop, index, hash, merge }

    /// Um evento: a posição dele no arquivo e a conta de que ele é.
    package struct Event: Hashable, Sendable, Identifiable { package let id: Int, account: Int }

    package struct Step: Sendable {
        package enum Kind: Sendable { case start, build, sort, row }
        package let kind: Kind
        /// A posição da conta deste passo na lista das contas.
        package var account: Int?
        /// O evento que sonda a tabela hash.
        package var probe: Event?
        package var bucket: Int?
        /// Os eventos lidos neste passo.
        package var read: [Event] = []
        /// Os pares que saíram neste passo.
        package var pairs: [Pair] = []
        /// O dedo da direita voltou ao começo do grupo.
        package var rewound = false
    }

    /// - account: a posição na lista das contas, e não o número dela, que pode se repetir.
    package struct Pair: Hashable, Sendable { package let account: Int, event: Event }

    package static let events = [3, 1, 5, 3, 2, 1, 3, 5].enumerated().map { Event(id: $0.offset + 1, account: $0.element) }
    package static let sorted = events.sorted { ($0.account, $0.id) < ($1.account, $1.id) }
    package static let buckets = 4

    package let way: Way
    package let accounts: [Int]
    package let steps: [Step]

    /// - repeated: a conta 3 aparece duas vezes.
    package init(_ way: Way, repeated: Bool = false) {
        self.way = way
        let accounts = repeated ? [1, 2, 3, 3, 4, 5] : [1, 2, 3, 4, 5]
        self.accounts = accounts
        var steps = [Step(kind: .start)]
        if way == .hash {
            steps.append(Step(kind: .build))
            for event in Self.events {
                let pairs = accounts.indices.filter { accounts[$0] == event.account }.map { Pair(account: $0, event: event) }
                steps.append(Step(kind: .row, probe: event, bucket: Self.bucket(event.account), read: [event], pairs: pairs))
            }
        } else {
            if way == .merge { steps.append(Step(kind: .sort)) }
            for (i, account) in accounts.enumerated() {
                let found = Self.sorted.filter { $0.account == account }
                steps.append(Step(kind: .row, account: i, read: way == .loop ? Self.events : found, pairs: found.map { Pair(account: i, event: $0) },
                                  rewound: way == .merge && i > 0 && accounts[i - 1] == account))
            }
        }
        self.steps = steps
    }

    /// Os dois bits mais baixos do hash da conta, como o servidor escolhe um entre quatro baldes.
    package static func bucket(_ account: Int) -> Int { Int(UInt32(bitPattern: PostgresHash.int4(account)) & UInt32(buckets - 1)) }

    package func reads(of event: Event, through step: Int) -> Int { steps.prefix(step + 1).reduce(0) { $0 + $1.read.count { $0 == event } } }
    package func reads(through step: Int) -> Int { steps.prefix(step + 1).reduce(0) { $0 + $1.read.count } }
    package func pairs(through step: Int) -> Int { steps.prefix(step + 1).reduce(0) { $0 + $1.pairs.count } }
}

/// A junção de `cli` com `ped`, do capítulo 24, medida no servidor: quantas páginas cada caminho toca quando
/// vêm `clients` clientes de fora.
package struct JoinPages: Sendable {
    package let clients: Int
    package let index: Int
    package let hash: Int
    package let merge: Int
    package let chosen: JoinPath.Way

    package static let measured = [
        JoinPages(clients: 1, index: 17, hash: 1277, merge: 18, chosen: .index),
        JoinPages(clients: 11, index: 144, hash: 1277, merge: 125, chosen: .index),
        JoinPages(clients: 100, index: 1293, hash: 1277, merge: 1097, chosen: .index),
        JoinPages(clients: 500, index: 6394, hash: 1278, merge: 5402, chosen: .hash),
        JoinPages(clients: 2000, index: 26195, hash: 1282, merge: 22222, chosen: .hash),
        JoinPages(clients: 10000, index: 130917, hash: 1304, merge: 111042, chosen: .hash),
    ]

    package func pages(_ way: JoinPath.Way) -> Int { way == .hash ? hash : way == .merge ? merge : index }
}
