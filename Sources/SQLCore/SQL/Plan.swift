import Foundation
import LearnCore

/// A node of an EXPLAIN (FORMAT JSON).
public struct PlanNode: Hashable, Sendable, Identifiable {
    public let id: Int
    public let nodeType: String
    public let relation: String?
    public let alias: String?
    public let indexName: String?
    public let joinType: String?
    public let strategy: String?
    public let scanDirection: String?
    public let parentRelationship: String?
    public let estimatedRows: Double?
    public let actualRows: Double?
    public let loops: Double?
    public let totalCost: Double?
    public let startupCost: Double?
    /// Cumulative time (ms) of the node with its children, already multiplied by loops.
    public let actualTime: Double?
    public let details: [(label: String, value: String)]
    public let sharedHit: Int?
    public let sharedRead: Int?
    /// Time spent in this node only, excluding the children and the CTE or InitPlan it caused to run.
    public let exclusiveTime: Double?
    /// The node above could stop before the end (a full Limit, a semi-join, the other end of a
    /// Merge Join): returning fewer than estimated isn't a planner error.
    public let mayStopEarly: Bool
    /// Inner side of a Merge Join: it goes back on each repeated key, and the reread rows count
    /// again in the actual figure.
    public let rereadByMerge: Bool
    /// EXPLAIN doesn't count this node's rows (BitmapAnd), counts something else (a BRIN's pages)
    /// or they don't depend on statistics (a false One-Time Filter).
    public let rowsAreCounted: Bool
    public let raw: [String: JSONValue]
    public let children: [PlanNode]

    public static func == (a: PlanNode, b: PlanNode) -> Bool { a.id == b.id && a.raw == b.raw }
    public func hash(into h: inout Hasher) { h.combine(id); h.combine(raw) }

    /// The name as text EXPLAIN shows it: "Hash Anti Join", "HashAggregate", "Index Scan Backward".
    public var displayName: String {
        if let jt = joinType, jt != "Inner", nodeType.hasSuffix("Join") || nodeType == "Nested Loop" {
            return nodeType.replacingOccurrences(of: " Join", with: "") + " \(jt) Join"
        }
        if nodeType == "ModifyTable", let operation = raw["Operation"]?.string { return operation }
        if nodeType == "Aggregate", let s = strategy {
            return ["Hashed": "HashAggregate", "Sorted": "GroupAggregate", "Mixed": "MixedAggregate"][s] ?? "Aggregate"
        }
        if scanDirection == "Backward" { return nodeType + " Backward" }
        return nodeType
    }

    /// "pedidos p · idx_orders_created_at", "chave: c.nome"…
    public var subtitle: String {
        var parts: [String] = []
        if let relation {
            parts.append(alias.flatMap { $0 != relation ? "\(relation) \($0)" : nil } ?? relation)
        }
        if let indexName { parts.append(indexName) }
        if parts.isEmpty, let first = details.first { parts.append(Self.brief(first)) }
        return parts.joined(separator: " · ")
    }

    /// A number on its own ("Hash 9") says nothing: it goes with the unit or with what it counts.
    private static func brief(_ detail: (label: String, value: String)) -> String {
        guard Double(detail.value) != nil else { return detail.value }
        if detail.label.hasSuffix(" (kB)") { return "\(detail.value) kB" }
        return "\(detail.value) \(detail.label)"
    }

    /// Estimated rows summed over all loops, on the same basis as `actualRows`.
    public var estimatedTotalRows: Double? {
        estimatedRows.map { $0 * max(1, loops ?? 1) }
    }

    /// Loops 0 is EXPLAIN ANALYZE's "never executed".
    public var neverExecuted: Bool { loops == 0 }

    /// PostgreSQL 18's `Disabled: true`: an enable_* turned off that left no other way out.
    public var disabled: Bool { raw["Disabled"]?.bool == true }

    /// How far off the estimate was, as a factor (≥ 1), in each execution of the node. The planner
    /// never estimates less than one row, so 1 estimated and 0.1 per loop isn't an error.
    public var estimateError: Double? {
        guard rowsAreCounted, !neverExecuted, let estimatedRows, let actualRows else { return nil }
        let est = max(estimatedRows, 1), real = max(actualRows / (loops ?? 1), 1)
        if real < est, mayStopEarly { return nil }
        if real > est, rereadByMerge { return nil }
        return max(est, real) / min(est, real)
    }

    public var estimateIsOff: Bool { (estimateError ?? 1) >= 10 }

    public var flattened: [(node: PlanNode, depth: Int)] {
        var out: [(PlanNode, Int)] = []
        func walk(_ n: PlanNode, _ d: Int) {
            out.append((n, d))
            n.children.forEach { walk($0, d + 1) }
        }
        walk(self, 0)
        return out
    }
}

public struct Plan: Hashable, Sendable {
    public let root: PlanNode
    public let planningTime: Double?
    public let executionTime: Double?
    public let json: String

    public init?(json: String) {
        guard let data = json.data(using: .utf8),
              let value = try? JSONDecoder().decode(JSONValue.self, from: data),
              let top = value.array?.first ?? (value["Plan"] != nil ? value : nil),
              case .object(let planObj)? = top["Plan"]
        else { return nil }
        // Whoever reads a CTE may be far from where it's defined: the first build finds out which
        // CTEs stopped midway and who paid each InitPlan's time, and the next one uses that.
        var builder = Builder()
        var tree = builder.build(planObj)
        for _ in 0..<4 {
            let next = Builder(after: tree)
            if next == builder { break }
            builder = next
            tree = builder.build(planObj)
        }
        root = tree
        planningTime = top["Planning Time"]?.number
        executionTime = top["Execution Time"]?.number
        self.json = json
    }

    private static let detailKeys: [(key: String, en: String, pt: String)] = [
        ("Sort Key", "sort key", "ordem"),
        ("Group Key", "group key", "chave"),
        ("Hash Cond", "hash cond", "hash"),
        ("Merge Cond", "merge cond", "merge"),
        ("Index Cond", "index cond", "índice"),
        ("Recheck Cond", "recheck", "recheck"),
        ("Join Filter", "join filter", "filtro do join"),
        ("Filter", "filter", "filtro"),
        ("Sort Method", "sort method", "método"),
        ("Rows Removed by Filter", "rows removed by filter", "descartadas pelo filtro"),
        ("Heap Fetches", "heap fetches", "leituras no heap"),
        ("Workers Launched", "workers", "workers"),
        ("Peak Memory Usage", "peak memory (kB)", "memória (kB)"),
        ("Hash Batches", "batches", "lotes"),
        ("HashAgg Batches", "batches", "lotes"),
        ("Disk Usage", "disk (kB)", "disco (kB)"),
        ("Hash Buckets", "buckets", "buckets"),
        ("Sort Space Used", "sort space (kB)", "espaço do sort (kB)"),
        ("Sort Space Type", "sort space type", "onde ordenou"),
        ("Storage", "storage", "onde guardou"),
        ("Maximum Storage", "maximum storage (kB)", "guardou no máximo (kB)"),
        ("CTE Name", "CTE", "CTE"),
        ("Subplan Name", "subplan", "subplano"),
    ]

    public static func details(for node: PlanNode, language: AppLanguage) -> [(label: String, value: String)] {
        var out: [(String, String)] = []
        for entry in detailKeys {
            guard let v = node.raw[entry.key] else { continue }
            let label = language == .en ? entry.en : entry.pt
            switch v {
            case .string(let s): out.append((label, s))
            case .number(let n): out.append((label, n.rounded() == n ? String(Int(n)) : String(n)))
            case .array(let a): out.append((label, a.compactMap(\.string).joined(separator: ", ")))
            default: break
            }
        }
        return out
    }

    /// Builds the node tree from the JSON.
    private struct Builder: Equatable {
        /// CTEs that no CTE Scan read to the end.
        var cutCTEs: Set<String> = []
        /// Per node, the time of the InitPlans that ran inside it and that EXPLAIN hangs on another.
        var charges: [Int: Double] = [:]
        private var counter = 0

        init() {}

        init(after root: PlanNode) {
            let nodes = root.flattened.map(\.node)
            let scans = nodes.filter { $0.nodeType == "CTE Scan" && !$0.neverExecuted }
            for (name, readers) in Dictionary(grouping: scans, by: { $0.raw["CTE Name"]?.string ?? "" })
            where readers.allSatisfy(\.mayStopEarly) {
                cutCTEs.insert(name)
            }
            var spare = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, Plan.timeLeft($0)) })
            for parent in nodes {
                for plan in parent.children where plan.parentRelationship == "InitPlan" {
                    guard var time = plan.actualTime, let name = plan.raw["Subplan Name"]?.string else { continue }
                    let users = name.hasPrefix("CTE ")
                        ? scans.filter { "CTE " + ($0.raw["CTE Name"]?.string ?? "") == name }
                        : nodes.filter { node in node.raw.values.contains { $0.string?.contains("(\(name))") == true } }
                    for user in users.isEmpty ? [parent] : users where time > 0 {
                        let paid = min(time, spare[user.id] ?? 0)
                        charges[user.id, default: 0] += paid
                        spare[user.id, default: 0] -= paid
                        time -= paid
                    }
                }
            }
        }

        mutating func build(_ o: [String: JSONValue]) -> PlanNode {
            counter = 0
            defer { counter = 0 }
            return node(o, mayStop: false, reread: false, lossy: false)
        }

        private mutating func node(_ o: [String: JSONValue], mayStop: Bool, reread: Bool, lossy: Bool) -> PlanNode {
            let id = counter
            counter += 1
            func str(_ k: String) -> String? { o[k]?.string }
            func num(_ k: String) -> Double? { o[k]?.number }
            var details: [(String, String)] = []
            for entry in detailKeys {
                guard let v = o[entry.key] else { continue }
                switch v {
                case .string(let s): details.append((entry.en, s))
                case .number(let n): details.append((entry.en, n.rounded() == n ? String(Int(n)) : String(n)))
                case .array(let a): details.append((entry.en, a.compactMap(\.string).joined(separator: ", ")))
                default: break
                }
            }
            let type = str("Node Type") ?? "?", join = str("Join Type") ?? "", rows = num("Actual Rows") ?? 0
            let isBitmap = type.hasPrefix("Bitmap Index") || type == "BitmapAnd" || type == "BitmapOr"
            // Hash and bitmaps read everything before the first row; Sort and HashAggregate do too,
            // but can stop partway through delivery.
            let stopped = mayStop && type != "Hash" && !isBitmap
            let drains = type == "Sort" || type == "ModifyTable" || (["Aggregate", "SetOp"].contains(type) && str("Strategy") != "Sorted")
            let inherited = stopped && !drains
            let bitmapIsLossy = type == "Bitmap Heap Scan"
                ? (num("Lossy Heap Blocks") ?? 0) > 0 && (num("Exact Heap Blocks") ?? 0) == 0
                : lossy
            let children = (o["Plans"]?.array ?? []).compactMap { v -> [String: JSONValue]? in
                if case .object(let child) = v { child } else { nil }
            }
            let emptyHash = children.contains { $0["Node Type"]?.string == "Hash" && $0["Actual Rows"]?.number == 0 && $0["Actual Loops"]?.number != 0 }

            func stops(_ child: [String: JSONValue], inner: Bool) -> Bool {
                switch child["Parent Relationship"]?.string {
                case "InitPlan", "SubPlan":
                    let name = child["Subplan Name"]?.string ?? ""
                    if name.hasPrefix("CTE ") { return cutCTEs.contains(String(name.dropFirst(4))) }
                    // An EXISTS stops at the first row, and an = ANY, at the first equal one. Only
                    // the "hashed" one reads everything.
                    return !o.values.contains { $0.string?.contains("hashed \(name))") == true }
                default: break
                }
                if inherited { return true }
                switch type {
                // A Limit that returned fewer than estimated cut nothing off: the children simply ran out.
                case "Limit": return rows >= (num("Plan Rows") ?? 0)
                case "WindowAgg": return o["Run Condition"] != nil
                case "Nested Loop": return inner && (join == "Semi" || join == "Anti" || o["Inner Unique"]?.bool == true)
                // It ends when one of the sides ends, except on the side that has to appear in full.
                case "Merge Join": return !(inner ? ["Right", "Full", "Right Anti"] : ["Left", "Full", "Anti"]).contains(join)
                case "Hash Join": return !inner && emptyHash && !["Left", "Full", "Anti"].contains(join)
                case "SetOp": return inner && !drains
                default: return false
                }
            }

            let kids = children.map { child in
                let inner = child["Parent Relationship"]?.string == "Inner"
                return node(child, mayStop: stops(child, inner: inner), reread: inner && type == "Merge Join", lossy: bitmapIsLossy)
            }
            let falseFilter = o["One-Time Filter"] != nil && rows == 0
            let counted = type != "BitmapAnd" && type != "BitmapOr" && type != "ModifyTable" && !(isBitmap && lossy) && !falseFilter
            let loops = num("Actual Loops")
            let total = num("Actual Total Time").map { $0 * (loops ?? 1) }
            let below = kids.filter { $0.parentRelationship != "InitPlan" }.compactMap(\.actualTime).reduce(0, +)
            return PlanNode(
                id: id, nodeType: type, relation: str("Relation Name"), alias: str("Alias"),
                indexName: str("Index Name"), joinType: str("Join Type"), strategy: str("Strategy"),
                scanDirection: str("Scan Direction"), parentRelationship: str("Parent Relationship"),
                estimatedRows: num("Plan Rows"), actualRows: num("Actual Rows").map { $0 * (loops ?? 1) }, loops: loops,
                totalCost: num("Total Cost"), startupCost: num("Startup Cost"), actualTime: total, details: details,
                sharedHit: o["Shared Hit Blocks"]?.int, sharedRead: o["Shared Read Blocks"]?.int,
                exclusiveTime: total.map { max(0, $0 - below - (charges[id] ?? 0)) },
                mayStopEarly: stopped, rereadByMerge: reread, rowsAreCounted: counted, raw: o, children: kids
            )
        }
    }

    /// The node's time minus that of the children that run inside it.
    private static func timeLeft(_ node: PlanNode) -> Double {
        let below = node.children.filter { $0.parentRelationship != "InitPlan" }.compactMap(\.actualTime).reduce(0, +)
        return max(0, (node.actualTime ?? 0) - below)
    }

    public var totalSharedHit: Int { root.flattened.compactMap { $0.node.parentRelationship == nil ? $0.node.sharedHit : nil }.first ?? root.sharedHit ?? 0 }
    public var totalSharedRead: Int { root.sharedRead ?? 0 }

    /// The nodes in the format the plan tests look for: "Index Scan [idx] on tabela {Filter}".
    public var testLines: [String] {
        root.flattened.map { item in
            let p = item.node
            let alt = p.displayName == p.nodeType ? "" : " / " + p.displayName
            var s = p.nodeType + alt
            if let i = p.indexName { s += " [\(i)]" }
            if let r = p.relation { s += " on \(r)" }
            if p.raw["Index Cond"] != nil { s += " {Index Cond}" }
            if p.raw["Filter"] != nil { s += " {Filter}" }
            if p.raw["Join Filter"] != nil { s += " {Join Filter}" }
            return s
        }
    }

    /// Just each node's name, in plan order.
    public var nodeNames: [String] { root.flattened.map { $0.node.displayName } }
}
