/// The ring of `c17-x34`: each server takes a few points on the circle of hashes, and a key belongs
/// to the first point ahead.
public struct HashRing: Sendable {
    public struct Point: Hashable, Sendable { public let hash: Int32, server: Int }

    public let points: [Point]

    /// - spots: how many points each server takes.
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

    /// The position on the circle, from 0 to 1.
    public static func position(_ hash: Int32) -> Double { (Double(hash) + 2_147_483_648) / 4_294_967_296 }
}

/// What happens to 5,000 keys when the fifth server joins.
public struct Rebalance: Equatable, Sendable {
    public enum Routing: Hashable, Sendable { case modulo, ring(Int) }

    public static let keys = 5_000
    /// The fraction of keys that change owner, and that of each server before and after.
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

    /// The owner of each key from 1 to `upTo`.
    public static func owners(_ routing: Routing, servers: Int, upTo: Int = keys) -> [Int] {
        switch routing {
        case .modulo: return (1...upTo).map { PostgresHash.shard($0, of: servers) }
        case .ring(let spots):
            let ring = HashRing(servers: servers, spots: spots)
            return (1...upTo).map { ring.owner(of: PostgresHash.text("\($0)")) }
        }
    }
}

/// How many rows each of the four servers of section 7 receives, with each routing and each load.
public struct ShardLoad: Sendable {
    public enum Routing: String, CaseIterable, Sendable { case hash, range }

    public enum Workload: String, CaseIterable, Sendable {
        /// 100 thousand keys with one row each.
        case equal
        /// 10 thousand customers: one in every hundred is large, and number 7 is giant.
        case giant
        /// Only the new rows: ids grow with time, 274 per day, and this is December.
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
    /// The giant customer's server, when there is one.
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

/// The retention of `c17-x21`: deleting January's rows versus dropping January's partition.
public enum MonthRetention {
    /// The WAL of the `DELETE` of `c17-x21`, in bytes per row: one record per row, always the same size.
    public static let walPerRow = 56.17
    /// The largest WAL measured for `DETACH` with `DROP`: it only touches the catalog, and the
    /// first write to each of its pages after a checkpoint writes the whole page.
    public static let dropWAL = 131_072
    /// The pages of `events_flat` and those of January, which come first.
    public static let pages = 768, januaryPages = 64

    public static func deleteWAL(rows: Int) -> Int { Int((Double(rows) * walPerRow).rounded()) }
}
