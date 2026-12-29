/// O anel de `c17-x34`: cada servidor ocupa alguns pontos do círculo de hashes, e uma chave é do primeiro ponto à frente.
public struct HashRing: Sendable {
    public struct Point: Hashable, Sendable { public let hash: Int32, server: Int }

    public let points: [Point]

    /// - spots: quantos pontos cada servidor ocupa.
    public init(servers: Int, spots: Int) {
        points = (0..<servers).flatMap { server in (1...spots).map { Point(hash: PostgresHash.text("\(server)#\($0)"), server: server) } }.sorted { $0.hash < $1.hash }
    }

    public func owner(of hash: Int32) -> Int {
        var low = 0, high = points.count
        while low < high {
            let middle = (low + high) / 2
            if points[middle].hash < hash { low = middle + 1 } else { high = middle }
        }
        return points[low == points.count ? 0 : low].server
    }

    /// A posição no círculo, de 0 a 1.
    public static func position(_ hash: Int32) -> Double { (Double(hash) + 2_147_483_648) / 4_294_967_296 }
}

/// O que acontece com 5.000 chaves quando entra o quinto servidor.
public struct Rebalance: Equatable, Sendable {
    public enum Routing: Hashable, Sendable { case modulo, ring(Int) }

    public static let keys = 5_000
    /// A fração das chaves que mudam de dono, e a de cada servidor antes e depois.
    public let moved: Double
    public let before: [Double]
    public let after: [Double]

    public init(_ routing: Routing) {
        let four = Self.owners(routing, servers: 4), five = Self.owners(routing, servers: 5)
        func shares(_ owners: [Int], _ count: Int) -> [Double] { (0..<count).map { server in Double(owners.count { $0 == server }) / Double(owners.count) } }
        moved = Double(zip(four, five).count { $0 != $1 }) / Double(four.count)
        before = shares(four, 4)
        after = shares(five, 5)
    }

    /// O dono de cada chave de 1 até `upTo`.
    public static func owners(_ routing: Routing, servers: Int, upTo: Int = keys) -> [Int] {
        switch routing {
        case .modulo: return (1...upTo).map { PostgresHash.shard($0, of: servers) }
        case .ring(let spots):
            let ring = HashRing(servers: servers, spots: spots)
            return (1...upTo).map { ring.owner(of: PostgresHash.text("\($0)")) }
        }
    }
}

/// Quantas linhas cada um dos quatro servidores da seção 7 recebe, com cada roteamento e cada carga.
public struct ShardLoad: Sendable {
    public enum Routing: String, CaseIterable, Sendable { case hash, range }

    public enum Workload: String, CaseIterable, Sendable {
        /// 100 mil chaves com uma linha cada.
        case equal
        /// 10 mil clientes: um em cada cem é grande, e o 7 é gigante.
        case giant
        /// Só as linhas novas: os ids crescem com o tempo, 274 por dia, e aqui está dezembro.
        case newest

        public var keys: Int { self == .giant ? 10_000 : 100_000 }

        func rows(_ key: Int) -> Int {
            switch self {
            case .equal: 1
            case .giant: key == 7 ? 200_000 : key % 100 == 0 ? 5_000 : 50
            case .newest: key / 274 >= 334 ? 1 : 0
            }
        }
    }

    public static let giant = 7
    public let loads: [Int]
    /// O servidor do cliente gigante, quando há um.
    public let giantServer: Int?

    public init(_ routing: Routing, _ workload: Workload) {
        func server(_ key: Int) -> Int { routing == .hash ? PostgresHash.shard(key, of: 4) : (key - 1) * 4 / workload.keys }
        var loads = [0, 0, 0, 0]
        for key in 1...workload.keys { loads[server(key)] += workload.rows(key) }
        self.loads = loads
        giantServer = workload == .giant ? server(Self.giant) : nil
    }

    public static let giantRows = Workload.giant.rows(giant)
}

/// A retenção de `c17-x21`: apagar as linhas de janeiro contra soltar a partição de janeiro.
public enum MonthRetention {
    /// O WAL do `DELETE` de `c17-x21`, em bytes por linha: um registro por linha, sempre do mesmo tamanho.
    public static let walPerRow = 56.17
    /// O maior WAL medido no `DETACH` com `DROP`: só mexe no catálogo, e a primeira escrita de cada página dele depois de
    /// um checkpoint grava a página inteira.
    public static let dropWAL = 131_072
    /// As páginas de `eventos_plana` e as de janeiro, que vêm primeiro.
    public static let pages = 768, januaryPages = 64

    public static func deleteWAL(rows: Int) -> Int { Int((Double(rows) * walPerRow).rounded()) }
}
