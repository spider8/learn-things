import Foundation
import Testing
@testable import SQLCore

/// Os números das figuras do capítulo 15, contra o servidor do curso. A amostra do `ANALYZE` muda de uma instalação
/// para outra, e por isso as estimativas têm folga.
extension DatabaseTests {
    private static func planner() async throws -> (_ sql: String) async throws -> [[String]] {
        let c = try grader(fresh: false)
        _ = try await c.exec("SET search_path = c15, public")
        return { sql in try await c.exec(sql).rows.map { $0.map { $0 ?? "" } } }
    }

    private static func near(_ found: Double, _ expected: Double, _ slack: Double = 0.15) -> Bool { abs(found - expected) <= abs(expected) * slack }

    /// Uma cópia de `clientes_g` com um rótulo por tamanho: o filtro deixa passar o número exato de clientes, e cada join
    /// é pedido à força.
    @Test func theJoinCurvesAreTheServers() async throws {
        let rows = try await Self.planner()
        let sizes = JoinCosts.points.map(\.rows)
        let bands = sizes.indices.map { i in
            let from = sizes[..<i].reduce(0, +)
            return "WHEN n <= \(from + sizes[i]) THEN 'n\(sizes[i])'"
        }.joined(separator: " ")
        _ = try await rows("CREATE SCHEMA figura")
        _ = try await rows("""
            CREATE TABLE figura.clientes AS
            SELECT id, nome, CASE \(bands) ELSE 'resto' END AS cidade, uf, segmento
            FROM (SELECT *, row_number() OVER (ORDER BY hashint4(id)) AS n FROM clientes_g) t ORDER BY id
            """)
        _ = try await rows("ALTER TABLE figura.clientes ADD PRIMARY KEY (id)")
        _ = try await rows("ALTER TABLE figura.clientes ALTER COLUMN cidade SET STATISTICS 10000")
        _ = try await rows("ANALYZE figura.clientes")
        for point in JoinCosts.points {
            for method in JoinCosts.Method.allCases {
                _ = try await rows("SELECT set_config('enable_hashjoin', '\(method == .hashJoin)', false), set_config('enable_nestloop', '\(method == .nestedLoop)', false), set_config('enable_mergejoin', 'false', false)")
                let sql = "SELECT c.id, p.valor FROM figura.clientes c JOIN pedidos_g p ON p.cliente_id = c.id WHERE c.cidade = ''n\(point.rows)'' AND c.id > 0"
                let plan = try await rows("SELECT j ->> 'Node Type', j ->> 'Total Cost' FROM plano('\(sql)') j")[0]
                #expect(plan[0] == method.rawValue)
                #expect(Self.near(Double(plan[1])!, JoinCosts.cost(method, rows: Double(point.rows)), 0.12), "\(method.rawValue), \(point.rows): \(plan[1])")
            }
        }
        _ = try await rows("RESET ALL")
        _ = try await rows("DROP SCHEMA figura CASCADE")
    }

    @Test func theJoinReadsWhatTheFigureSays() async throws {
        let rows = try await Self.planner()
        let filter = "cidade = 'Cidade 07' AND uf = 'SC'"
        #expect(Self.near(Double(try await rows("SELECT plano($q$SELECT * FROM clientes_g WHERE \(filter)$q$) ->> 'Plan Rows'")[0][0])!, Double(JoinCosts.blindRows), 0.25))
        for method in JoinCosts.Method.allCases {
            _ = try await rows("SELECT set_config('enable_hashjoin', '\(method == .hashJoin)', false), set_config('enable_nestloop', '\(method == .nestedLoop)', false), set_config('enable_mergejoin', 'false', false)")
            // Com a tabela em cache, um bitmap leria as mesmas páginas com uma divisão diferente entre os nós.
            let plan = try await rows("""
                SELECT j ->> 'Actual Rows', (j ->> 'Shared Hit Blocks')::int + (j ->> 'Shared Read Blocks')::int, j -> 'Plans' -> 1 ->> 'Actual Loops'
                FROM plano_analyze($q$SELECT c.id, p.valor FROM clientes_g c JOIN pedidos_g p ON p.cliente_id = c.id WHERE \(filter)$q$) j
                """)[0]
            #expect(Double(plan[0]) == Double(JoinCosts.joined))
            #expect(Self.near(Double(plan[1])!, Double(JoinCosts.pages(method)), 0.02), "\(method.rawValue): \(plan[1])")
            #expect(plan[2] == "\(JoinCosts.innerRuns(method))")
        }
        let first = try await rows("SELECT c.id, (SELECT count(*) FROM pedidos_g p WHERE p.cliente_id = c.id) FROM (SELECT id FROM clientes_g WHERE \(filter) LIMIT 3) c")
        #expect(first == JoinCosts.first.map { ["\($0.client)", "\($0.orders)"] })
        // O `RESET ALL` também desfaz o `search_path`: por isso vem no fim.
        _ = try await rows("RESET ALL")
    }

    @Test(arguments: CityStateGrid.Knowledge.allCases) func theCityGridIsTheServers(_ knowledge: CityStateGrid.Knowledge) async throws {
        let rows = try await Self.planner()
        let kind = knowledge == .dependencies || knowledge == .mcv ? knowledge.rawValue : nil
        if let kind {
            _ = try await rows("CREATE STATISTICS figura_st (\(kind)) ON cidade, uf FROM clientes_g")
            _ = try await rows("ANALYZE clientes_g")
        }
        for (city, state) in [(7, 7), (7, 1), (0, 0), (9, 3)] {
            let filter = "cidade = '\(CityStateGrid.name(city))' AND uf = '\(CityStateGrid.states[state])'"
            let expected = Double(CityStateGrid.count(knowledge, city: city, state: state))
            if knowledge == .table {
                #expect(try await rows("SELECT count(*) FROM clientes_g WHERE \(filter)") == [["\(Int(expected))"]])
            } else {
                let found = Double(try await rows("SELECT plano($q$SELECT * FROM clientes_g WHERE \(filter)$q$) ->> 'Plan Rows'")[0][0])!
                #expect(Self.near(found, expected, 0.25), "\(filter): \(found)")
            }
        }
        if kind != nil { _ = try await rows("DROP STATISTICS figura_st") }
    }

    @Test func theSixthExecutionFollowsTheRule() async throws {
        let rows = try await Self.planner()
        let query = "SELECT sum(valor) FROM pedidos_g WHERE status = "
        for status in PlanCacheRule.Status.allCases {
            let plan = try await rows("SELECT j ->> 'Total Cost', j -> 'Plans' -> 0 ->> 'Node Type', j -> 'Plans' -> 0 ->> 'Plan Rows' FROM plano($q$\(query)'\(status.rawValue)'$q$) j")[0]
            // Dos 200 estornados, a amostra de 30 mil linhas pega uns 30, com desvio de 5: três desvios são metade do valor.
            let rare = status == .estornado
            #expect(Self.near(Double(plan[0])!, status.cost, rare ? 0.5 : 0.15), "\(status.rawValue): \(plan[0])")
            #expect(plan[1] == status.node)
            #expect(Self.near(Double(plan[2])!, Double(status.expected), rare ? 0.5 : 0.3), "\(status.rawValue): \(plan[2])")
            #expect(try await rows("SELECT count(*) FROM pedidos_g WHERE status = '\(status.rawValue)'") == [["\(status.real)"]])
        }
        for runs: [PlanCacheRule.Status] in [
            [.entregue, .estornado, .entregue, .entregue, .entregue], [.entregue, .estornado, .entregue, .estornado, .entregue],
            [.entregue, .pago, .pendente, .estornado, .estornado], [.entregue, .entregue, .pago, .pago, .pendente],
        ] {
            _ = try await rows("DEALLOCATE ALL")
            _ = try await rows("PREPARE figura(text) AS \(query)$1")
            for status in runs + [.estornado] { _ = try await rows("EXECUTE figura('\(status.rawValue)')") }
            #expect(try await rows("SELECT generic_plans FROM pg_prepared_statements WHERE name = 'figura'") == [[PlanCacheRule(runs).goesGeneric ? "1" : "0"]], "\(runs)")
        }
        let generic = try await rows("EXPLAIN (GENERIC_PLAN) \(query)$1").map { $0[0] }
        #expect(generic[0].contains("cost=2969") && generic[1].contains("Bitmap Heap Scan") && generic[1].contains("rows=\(PlanCacheRule.genericRows) "))
        _ = try await rows("DEALLOCATE ALL")
    }

    /// A conta da figura, com o histograma e a lista que este servidor tem, dá as linhas que o `EXPLAIN` mostra.
    @Test func theEstimateComesFromTheStatistics() async throws {
        let rows = try await Self.planner()
        let bounds = try await rows("SELECT unnest(histogram_bounds::text::numeric[]) FROM pg_stats WHERE schemaname = 'c15' AND tablename = 'pedidos_g' AND attname = 'valor'").map { Double($0[0])! }
        #expect(bounds.count == OrderStatistics.bounds.count)
        for value in [50, 100, 437, 990] {
            let plan = Double(try await rows("SELECT plano('SELECT * FROM pedidos_g WHERE valor < \(value)') ->> 'Plan Rows'")[0][0])!
            #expect(Self.near(plan, Double(OrderStatistics.below(Double(value), bounds: bounds).estimate), 0.001))
            #expect(try await rows("SELECT count(*) FROM pedidos_g WHERE valor < \(value)") == [["\(OrderStatistics.realBelow(Double(value)))"]])
        }
        for client in [1, 2, 300, 500, 77_777] {
            #expect(try await rows("SELECT count(*) FROM pedidos_g WHERE cliente_id = \(client)") == [["\(OrderStatistics.orders[client])"]])
        }
        #expect(Self.near(Double(try await rows("SELECT plano('SELECT * FROM pedidos_g WHERE cliente_id = 1') ->> 'Plan Rows'")[0][0])!, Double(OrderStatistics.expected(client: 1, full: false))))
        #expect(Self.near(Double(try await rows("SELECT plano('SELECT * FROM pedidos_g WHERE cliente_id = 77777') ->> 'Plan Rows'")[0][0])!, Double(OrderStatistics.expected(client: 77_777, full: false)), 0.3))
        _ = try await rows("ALTER TABLE pedidos_g ALTER COLUMN cliente_id SET STATISTICS 1000")
        _ = try await rows("ANALYZE pedidos_g (cliente_id)")
        for client in [1, 300, 500, 77_777] {
            #expect(try await rows("SELECT plano('SELECT * FROM pedidos_g WHERE cliente_id = \(client)') ->> 'Plan Rows'") == [["\(OrderStatistics.expected(client: client, full: true))"]])
        }
        _ = try await rows("ALTER TABLE pedidos_g ALTER COLUMN cliente_id SET STATISTICS DEFAULT")
        _ = try await rows("ANALYZE pedidos_g (cliente_id)")
    }
}
