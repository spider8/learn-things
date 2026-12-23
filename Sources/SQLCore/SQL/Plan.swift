import Foundation
import LearnCore

/// Um nó de um EXPLAIN (FORMAT JSON).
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
    /// Tempo acumulado (ms) do nó com os filhos, já multiplicado pelos loops.
    public let actualTime: Double?
    public let details: [(label: String, value: String)]
    public let sharedHit: Int?
    public let sharedRead: Int?
    /// Um Limit acima parou de pedir linhas: ter vindo menos que o estimado não é erro do planner.
    public let stoppedByLimit: Bool
    public let raw: [String: JSONValue]
    public let children: [PlanNode]

    public static func == (a: PlanNode, b: PlanNode) -> Bool { a.id == b.id && a.raw == b.raw }
    public func hash(into h: inout Hasher) { h.combine(id); h.combine(raw) }

    /// O nome como o EXPLAIN em texto mostra: "Hash Anti Join", "HashAggregate", "Index Scan Backward".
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

    /// "pedidos p · idx_pedidos_criado_em", "chave: c.nome"…
    public var subtitle: String {
        var parts: [String] = []
        if let relation {
            parts.append(alias.flatMap { $0 != relation ? "\(relation) \($0)" : nil } ?? relation)
        }
        if let indexName { parts.append(indexName) }
        if parts.isEmpty, let first = details.first { parts.append(Self.brief(first)) }
        return parts.joined(separator: " · ")
    }

    /// Um número sozinho ("Hash 9") não diz nada: vai com a unidade ou com o que conta.
    private static func brief(_ detail: (label: String, value: String)) -> String {
        guard Double(detail.value) != nil else { return detail.value }
        if detail.label.hasSuffix(" (kB)") { return "\(detail.value) kB" }
        return "\(detail.value) \(detail.label)"
    }

    /// Linhas estimadas somando todos os loops, na mesma base de `actualRows`.
    public var estimatedTotalRows: Double? {
        estimatedRows.map { $0 * max(1, loops ?? 1) }
    }

    /// Loops 0 é o "never executed" do EXPLAIN ANALYZE.
    public var neverExecuted: Bool { loops == 0 }

    /// Quanto a estimativa errou, como fator (≥ 1).
    public var estimateError: Double? {
        guard !neverExecuted, let est = estimatedTotalRows, let real = actualRows else { return nil }
        if stoppedByLimit, real < est { return nil }
        let a = max(est, 1), b = max(real, 1)
        return max(a, b) / min(a, b)
    }

    public var estimateIsOff: Bool { (estimateError ?? 1) >= 10 }

    /// Tempo gasto só neste nó, tirando os filhos diretos.
    public var exclusiveTime: Double? {
        guard let actualTime else { return nil }
        let kids = children.compactMap(\.actualTime).reduce(0, +)
        return max(0, actualTime - kids)
    }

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
        var counter = 0
        root = Plan.node(planObj, &counter)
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
        ("Batches", "batches", "lotes"),
        ("Hash Buckets", "buckets", "buckets"),
        ("Sort Space Used", "sort space (kB)", "espaço do sort (kB)"),
        ("Sort Space Type", "sort space type", "onde ordenou"),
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

    private static func node(_ o: [String: JSONValue], _ counter: inout Int, underLimit: Bool = false) -> PlanNode {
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
        let type = str("Node Type") ?? "?"
        // O Hash e os bitmaps leem tudo antes da primeira linha; o Sort e o HashAggregate também,
        // mas podem parar no meio da entrega.
        let readsAll = type == "Hash" || type.hasPrefix("Bitmap Index") || type == "BitmapAnd" || type == "BitmapOr"
        let stopped = underLimit && !readsAll
        let drains = type == "Sort" || (type == "Aggregate" && str("Strategy") != "Sorted")
        // Um Limit que entregou menos que o estimado não cortou nada: os filhos é que acabaram.
        let reached = type == "Limit" && (num("Actual Rows") ?? 0) >= (num("Plan Rows") ?? 0)
        let cutsChildren = reached || (stopped && !drains)
        let kids = (o["Plans"]?.array ?? []).compactMap { v -> PlanNode? in
            guard case .object(let child) = v else { return nil }
            let separate = ["InitPlan", "SubPlan"].contains(child["Parent Relationship"]?.string)
            return node(child, &counter, underLimit: cutsChildren && !separate)
        }
        let loops = num("Actual Loops")
        let total = num("Actual Total Time").map { $0 * (loops ?? 1) }
        return PlanNode(
            id: id, nodeType: type, relation: str("Relation Name"), alias: str("Alias"),
            indexName: str("Index Name"), joinType: str("Join Type"), strategy: str("Strategy"),
            scanDirection: str("Scan Direction"), parentRelationship: str("Parent Relationship"),
            estimatedRows: num("Plan Rows"), actualRows: num("Actual Rows").map { $0 * (loops ?? 1) }, loops: loops,
            totalCost: num("Total Cost"), startupCost: num("Startup Cost"), actualTime: total, details: details,
            sharedHit: o["Shared Hit Blocks"]?.int, sharedRead: o["Shared Read Blocks"]?.int, stoppedByLimit: stopped, raw: o, children: kids
        )
    }

    public var totalSharedHit: Int { root.flattened.compactMap { $0.node.parentRelationship == nil ? $0.node.sharedHit : nil }.first ?? root.sharedHit ?? 0 }
    public var totalSharedRead: Int { root.sharedRead ?? 0 }

    /// Os nós no formato que os testes de plano procuram: "Index Scan [idx] on tabela {Filter}".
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

    /// Só o nome de cada nó, na ordem do plano.
    public var nodeNames: [String] { root.flattened.map { $0.node.displayName } }
}
