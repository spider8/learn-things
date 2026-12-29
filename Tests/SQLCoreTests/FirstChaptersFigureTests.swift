import Foundation
import LearnCore
import Testing
@testable import SQLCore

/// O que as figuras dos capítulos 1 a 11 afirmam, conferido no PostgreSQL.
extension DatabaseTests {
    /// As linhas de uma consulta, com `NULL` por extenso, no `search_path` do capítulo.
    func answer(_ sql: String, chapter: String = "c01") async throws -> [[String]] {
        let c = try Self.shared.connect("teste")
        return try await c.perform { c in
            try c.execNow("SET search_path TO \(Self.searchPath(forChapter: chapter))")
            return try c.execNow(sql).result.rows.map { $0.map { $0 ?? "NULL" } }
        }
    }

    /// O código do erro de um script, ou nada se ele passa. Tudo é desfeito.
    func sqlstate(_ sql: String, chapter: String) async throws -> String? {
        let c = try Self.shared.connect("teste")
        return try await c.perform { c in
            try c.execNow("SET search_path TO \(Self.searchPath(forChapter: chapter)); BEGIN")
            defer { _ = try? c.execNow("ROLLBACK") }
            do { try c.execNow(sql); return nil } catch let error as PGError { return error.code }
        }
    }

    /// As linhas do último comando de um script que cria o que precisa; tudo é desfeito.
    func undone(_ sql: String, chapter: String = "c01") async throws -> [[String]] {
        let c = try Self.shared.connect("teste")
        return try await c.perform { c in
            try c.execNow("SET search_path TO \(Self.searchPath(forChapter: chapter)); BEGIN")
            defer { _ = try? c.execNow("ROLLBACK") }
            return try c.execNow(sql).result.rows.map { $0.map { $0 ?? "NULL" } }
        }
    }

    @Test func frameSketchMatchesTheServer() async throws {
        let starts: [FrameSketch.Bound] = [.unboundedPreceding, .preceding(2), .preceding(1), .currentRow]
        let ends: [FrameSketch.Bound] = [.currentRow, .following(1), .unboundedFollowing]
        let values = FrameSketch.ties.enumerated().map { "(\($0), \($1))" }.joined(separator: ", ")
        for unit in FrameSketch.Unit.allCases {
            for start in starts {
                for end in ends {
                    for exclude in FrameSketch.Exclude.allCases {
                        let sketch = FrameSketch(keys: FrameSketch.ties, unit: unit, start: start, end: end, exclude: exclude)
                        let w = "OVER (ORDER BY x \(sketch.clause()))"
                        let rows = try await answer("SELECT sum(x) \(w), first_value(x) \(w), last_value(x) \(w) FROM (VALUES \(values)) v(n, x) ORDER BY n")
                        let mine = sketch.keys.indices.map { row in
                            [FrameSketch.Function.sum, .firstValue, .lastValue].map { sketch.result($0, of: row).map { "\(Int($0))" } ?? "NULL" }
                        }
                        #expect(rows == mine, "\(sketch.clause())")
                    }
                }
            }
        }
    }

    @Test func dailySalesFramesMatchTheServer() async throws {
        let rows = try await answer("""
            SELECT extract(day FROM dia)::int, (receita * 100)::int,
                   round(avg(receita) OVER (ORDER BY dia ROWS 6 PRECEDING), 2), round(avg(receita) OVER (ORDER BY dia RANGE interval '6 days' PRECEDING), 2)
            FROM vendas_diarias WHERE dia < '2025-01-20' ORDER BY dia
            """, chapter: "c08")
        let sales = FrameSketch.sales
        let averages = [FrameSketch.Unit.rows, .range].map { FrameSketch(keys: sales.map(\.day), values: sales.map(\.cents), unit: $0, start: .preceding(6)) }
        #expect(rows == sales.indices.map { i in
            ["\(sales[i].day)", "\(sales[i].cents)"] + averages.map { String(format: "%.2f", $0.result(.avg, of: i)!.rounded() / 100) }
        })
    }

    /// Cada rodada da figura contra o `nivel` que o servidor dá às linhas; as que ele não termina levam um limite.
    @Test(arguments: RecursionSketch.Mode.allCases) func recursionSketchMatchesTheServer(_ mode: RecursionSketch.Mode) async throws {
        let sketch = RecursionSketch(mode)
        let mine = sketch.result(through: sketch.rounds.count).map { "\($0.level) \($0.node) \($0.inCycle ? "t" : "f")" }.sorted()
        let sql = switch mode {
        case .tree: "WITH RECURSIVE s AS (SELECT id, nome, 1 AS n FROM categorias WHERE id = 1 UNION ALL SELECT c.id, c.nome, s.n + 1 FROM s JOIN categorias c ON c.pai_id = s.id) SELECT n, nome, false FROM s"
        // Sem a coluna de nível, para o UNION valer; o nível vem do modo com nível, onde o nó aparece primeiro.
        case .union: "WITH RECURSIVE d(dep) AS (SELECT depende_de FROM dependencias WHERE pacote = 'app' UNION SELECT x.depende_de FROM d JOIN dependencias x ON x.pacote = d.dep) SELECT 0, dep, false FROM d"
        case .unionAll, .unionLevel: "WITH RECURSIVE d(dep, n) AS (SELECT depende_de, 1 FROM dependencias WHERE pacote = 'app' UNION \(mode == .unionAll ? "ALL" : "") SELECT x.depende_de, n + 1 FROM d JOIN dependencias x ON x.pacote = d.dep WHERE n < \(sketch.rounds.count)) SELECT n, dep, false FROM d"
        case .cycle: "WITH RECURSIVE d(dep, n) AS (SELECT depende_de, 1 FROM dependencias WHERE pacote = 'app' UNION ALL SELECT x.depende_de, n + 1 FROM d JOIN dependencias x ON x.pacote = d.dep) CYCLE dep SET em_ciclo USING caminho SELECT n, dep, em_ciclo FROM d"
        }
        let server = try await answer(sql, chapter: "c07").map { $0.joined(separator: " ") }.sorted()
        #expect(server == (mode == .union ? mine.map { "0" + $0.dropFirst() }.sorted() : mine))
        #expect(sketch.endless == (mode == .unionAll || mode == .unionLevel))
        if mode == .union {
            // As rodadas do termo recursivo, como no plano do c07-x53.
            let plan = try await answer("EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF) " + sql, chapter: "c07").joined().joined(separator: "\n")
            #expect(plan.contains("WorkTable Scan on d d_1 (actual rows=2.33 loops=\(sketch.rounds.count - 1))"), "\(plan)")
        }
    }

    @Test func recursionDataComesFromTheChapter() async throws {
        #expect(try await answer("SELECT pacote || ' ' || depende_de FROM dependencias ORDER BY 1", chapter: "c07").joined().sorted() == RecursionSketch.packages.map { "\($0.from) \($0.to)" }.sorted())
        let tree = try await answer("SELECT p.nome || ' ' || c.nome FROM categorias c JOIN categorias p ON p.id = c.pai_id WHERE c.id <= 6")
        #expect(tree.joined().sorted() == RecursionSketch.categories.map { "\($0.from) \($0.to)" }.sorted())
    }

    @Test func fanOutMatchesTheServer() async throws {
        let ana = FanOutSketch(parents: FanOutSketch.ana), withTwin = FanOutSketch(parents: FanOutSketch.ana + [FanOutSketch.twin])
        let orders = try await answer("SELECT p.id, count(*), (pg.valor * 100)::int FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id JOIN pagamentos pg ON pg.pedido_id = p.id WHERE p.id IN (18, 57, 96) AND p.cliente_id = 1 GROUP BY p.id, pg.id ORDER BY p.id")
        #expect(orders == ana.parents.map { ["\($0.id)", "\($0.many.count)", "\($0.value)"] })
        for sketch in [ana, withTwin] {
            let rows = sketch.parents.map { "(\($0.many.count), \($0.value))" }.joined(separator: ", ")
            let server = try await answer("""
                WITH p(n, v) AS (VALUES \(rows)), junto AS (SELECT v FROM p, generate_series(1, n))
                SELECT sum(v), round(avg(v), 3) FROM junto UNION ALL SELECT sum(v), round(avg(v), 3) FROM p UNION ALL SELECT sum(DISTINCT v), round(avg(DISTINCT v), 3) FROM junto
                """)
            #expect(server == FanOutSketch.Way.allCases.map { ["\(sketch.sum($0))", String(format: "%.3f", sketch.average($0))] })
        }
    }

    // MARK: Capítulo 1

    @Test func truthTablesMatchTheServer() async throws {
        let literal: (Truth) -> String = { "\($0.rawValue)::boolean" }
        for operation in TruthSketch.Operation.allCases {
            for a in Truth.allCases {
                for b in operation == .not ? [.yes] : Truth.allCases {
                    let result = operation == .not ? "NOT \(literal(a))" : "\(literal(a)) \(operation.rawValue) \(literal(b))"
                    let server = try await answer("SELECT upper((\(result))::text), (SELECT count(*) FROM (VALUES (1)) v WHERE \(result))")
                    let sketch = TruthSketch(operation, a, b).result
                    #expect(server == [[sketch.rawValue, sketch.isAdmittedByWhere ? "1" : "0"]], "\(result)")
                }
            }
        }
        // O CHECK barra só o FALSE.
        for value in Truth.allCases {
            let table = "CREATE TEMP TABLE porta (x int CHECK (\(literal(value)))); INSERT INTO porta VALUES (1)"
            let stored = (try? await answer("BEGIN; \(table); ROLLBACK")) != nil
            _ = try? await answer("ROLLBACK")
            #expect(stored == value.isAdmittedByCheck)
        }
    }

    @Test func absenceMatchesTheServer() async throws {
        let five = "WITH c AS (SELECT * FROM clientes WHERE id <= 5)"
        #expect(try await answer("\(five) SELECT id, split_part(nome, ' ', 1), indicado_por FROM c ORDER BY id") == AbsenceSketch.customers.map { ["\($0.id)", $0.name, $0.referredBy.map { "\($0)" } ?? "NULL"] })
        for clean in [false, true] {
            let list = AbsenceSketch.customers.map(\.referredBy).filter { !clean || $0 != nil }
            for way in AbsenceSketch.Way.allCases {
                let only = clean ? "indicado_por IS NOT NULL" : "true"
                let sql = way == .notIn ? "id NOT IN (SELECT indicado_por FROM c WHERE \(only))" : "NOT EXISTS (SELECT 1 FROM c x WHERE x.indicado_por = c.id AND \(only))"
                let server = try await answer("\(five) SELECT id FROM c WHERE \(sql) ORDER BY id").joined().map { $0 }
                let sketch = AbsenceSketch(way, list: list)
                #expect(server == AbsenceSketch.customers.filter { sketch.result($0.id).isAdmittedByWhere }.map { "\($0.id)" })
                // O valor de cada comparação, e o do predicado inteiro.
                for id in 1...5 where way == .notIn {
                    let whole = try await answer("\(five) SELECT coalesce(upper((\(id) NOT IN (SELECT indicado_por FROM c WHERE \(only)))::text), 'NULL')")
                    #expect(whole == [[sketch.result(id).rawValue]])
                }
            }
        }
    }

    @Test func divisionMatchesTheServer() async throws {
        let ids = DivisionSketch.buyers.map { "\($0.id)" }.joined(separator: ", ")
        let bought = "FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id"
        #expect(try await answer("SELECT id, nome FROM produtos WHERE categoria_id = 13 ORDER BY id") == DivisionSketch.books.map { ["\($0.id)", $0.name] })
        for person in DivisionSketch.buyers {
            let server = try await answer("SELECT DISTINCT i.produto_id \(bought) WHERE p.cliente_id = \(person.id) AND i.produto_id IN (27, 28, 29)").joined()
            #expect(Set(server) == Set(person.bought.map { "\($0)" }))
        }
        for required in [[], [27], [28, 29], [27, 28, 29]] {
            let sketch = DivisionSketch(required: required), list = "ARRAY[\(required.map(String.init).joined(separator: ","))]::int[]"
            let none = try await answer("""
                SELECT c.id FROM clientes c WHERE c.id IN (\(ids)) AND NOT EXISTS (SELECT 1 FROM unnest(\(list)) pr(id)
                WHERE NOT EXISTS (SELECT 1 \(bought) WHERE p.cliente_id = c.id AND i.produto_id = pr.id)) ORDER BY 1
                """).joined()
            let counted = try await answer("""
                SELECT p.cliente_id \(bought) JOIN unnest(\(list)) pr(id) ON pr.id = i.produto_id WHERE p.cliente_id IN (\(ids))
                GROUP BY 1 HAVING count(DISTINCT i.produto_id) = cardinality(\(list)) ORDER BY 1
                """).joined()
            #expect(Array(none) == DivisionSketch.buyers.filter { sketch.lacksNone($0.bought) }.map { "\($0.id)" })
            #expect(Array(counted) == DivisionSketch.buyers.filter { sketch.countMatches($0.bought) }.map { "\($0.id)" })
        }
    }

    /// Os números escritos na figura do primeiro plano.
    @Test func firstPlanMatchesTheServer() async throws {
        let plan = try await answer("EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT c.id FROM clientes c WHERE NOT EXISTS (SELECT 1 FROM pedidos p WHERE p.cliente_id = c.id)").joined()
        for line in ["Hash Anti Join (actual rows=3.00", "Seq Scan on clientes c (actual rows=30.00", "Hash (actual rows=240.00", "Seq Scan on pedidos p (actual rows=240.00"] {
            #expect(plan.contains { $0.contains(line) }, "\(line)")
        }
    }

    /// As cinco linhas saem do planilhão, cada corte tem as linhas que a figura desenha, e o join das partes devolve as cinco.
    @Test func decompositionMatchesTheServer() async throws {
        typealias Sketch = DecompositionSketch
        let five = "p AS (SELECT * FROM planilhao WHERE (pedido_id, sku) IN (\(Sketch.rows.map { "(\($0.order), '\($0.sku)')" }.joined(separator: ", "))))"
        let rows = try await answer("WITH \(five) SELECT pedido_id, data_pedido, cliente_email, cliente_nome, cliente_cidade, sku, produto_nome, (preco_tabela * 100)::int, quantidade, (preco_unitario * 100)::int FROM p ORDER BY 1, 6", chapter: "c11")
        #expect(rows == Sketch.rows.map { ["\($0.order)", $0.date, $0.email, $0.name, $0.city, $0.sku, $0.product, "\($0.price)", "\($0.quantity)", "\($0.paid)"] })

        func columns(_ table: [Sketch.Fact]) -> String {
            table.map {
                switch $0 {
                case .customer: "cliente_email, cliente_nome, cliente_cidade"
                case .order: "pedido_id, data_pedido" + (table.contains(.customer) ? "" : ", cliente_email")
                case .item: "quantidade, preco_unitario" + (table.contains(.order) ? "" : ", pedido_id") + (table.contains(.product) ? "" : ", sku")
                case .product: "sku, produto_nome, preco_tabela"
                }
            }.joined(separator: ", ")
        }
        for stage in Sketch.Stage.allCases {
            let sketch = Sketch(stage)
            let parts = stage.tables.enumerated().map { "t\($0) AS (SELECT DISTINCT \(columns($1)) FROM p)" }.joined(separator: ", ")
            for (i, table) in stage.tables.enumerated() {
                #expect(try await answer("WITH \(five), \(parts) SELECT count(*) FROM t\(i)", chapter: "c11") == [["\(sketch.count(table))"]], "\(stage) \(table)")
            }
            let all = columns(Sketch.Fact.allCases), back = stage.tables.indices.map { "t\($0)" }.joined(separator: " NATURAL JOIN ")
            let left = try await answer("WITH \(five), \(parts), volta AS (SELECT \(all) FROM \(back)), ida AS (SELECT \(all) FROM p) SELECT (SELECT count(*) FROM (TABLE ida EXCEPT ALL TABLE volta) x), (SELECT count(*) FROM (TABLE volta EXCEPT ALL TABLE ida) x)", chapter: "c11")
            #expect(left == [["0", "0"]], "\(stage)")
        }
    }

    @Test func mishapsMatchTheServer() async throws {
        typealias Sketch = DecompositionSketch
        // Nas cinco linhas da figura, some quem só o pedido 37 citava.
        let left = "FROM planilhao WHERE pedido_id <> 37 AND (pedido_id, sku) IN (\(Sketch.rows.map { "(\($0.order), '\($0.sku)')" }.joined(separator: ", ")))"
        for (row, fact) in Sketch.rows.indices.flatMap({ i in [(i, Sketch.Fact.customer), (i, .product)] }) where Sketch.rows[row].order == 37 {
            let r = Sketch.rows[row]
            let still = try await answer("SELECT 1 \(left) AND \(fact == .customer ? "cliente_email = '\(r.email)'" : "sku = '\(r.sku)'")", chapter: "c11")
            #expect(still.isEmpty == (Sketch(.wide).effect(.delete, row: row, fact) == .lost), "\(r.sku) \(fact)")
        }
        // A Karina some também do planilhão inteiro; o livro está em outros pedidos.
        #expect(try await answer("SELECT count(*) FILTER (WHERE cliente_nome = 'Karina Ribeiro'), count(*) FILTER (WHERE sku = 'SKU-025') > 0 FROM planilhao WHERE pedido_id <> 37", chapter: "c11") == [["0", "t"]])
        #expect(try await answer("SELECT count(*) FROM planilhao WHERE sku = 'SKU-099'", chapter: "c11") == [["0"]])
        #expect(try await sqlstate("INSERT INTO planilhao (sku, produto_nome, categoria, preco_tabela) VALUES ('SKU-099', 'Fone Studio', 'Áudio', 1299)", chapter: "c11") == "23502")
        #expect(!Sketch(.wide).acceptsLoneProduct && Sketch(.products).acceptsLoneProduct)
    }

    @Test(arguments: SplitSketch.Cut.allCases) func splitMatchesTheServer(_ cut: SplitSketch.Cut) async throws {
        let sketch = SplitSketch(cut), key = cut.rawValue
        let ids = SplitSketch.rows.map { "\($0.order)" }.joined(separator: ", ")
        let parts = "o AS (SELECT DISTINCT pedido_id, \(key) FROM planilhao), c AS (SELECT DISTINCT \(key), cliente_email AS dono, split_part(cliente_nome, ' ', 1) AS nome FROM planilhao)"
        let real = "EXISTS (SELECT 1 FROM planilhao p WHERE p.pedido_id = o.pedido_id AND p.cliente_email = c.dono)"
        let few = "c.dono IN (SELECT cliente_email FROM planilhao WHERE pedido_id IN (\(ids)))"
        let rows = try await answer("WITH \(parts) SELECT o.pedido_id, c.nome, \(real) FROM o JOIN c USING (\(key)) WHERE o.pedido_id IN (\(ids)) AND \(few) ORDER BY 1, 2", chapter: "c11")
        #expect(rows == sketch.joined.map { ["\($0.order)", $0.customer, $0.real ? "t" : "f"] })
        let whole = SplitSketch.whole[cut]!
        let all = try await answer("WITH \(parts), v AS (SELECT o.pedido_id, \(real) AS real FROM o JOIN c USING (\(key))) SELECT (SELECT count(*) FROM o), count(*), count(*) FILTER (WHERE NOT real), (SELECT count(*) FROM o) - count(*) FILTER (WHERE real) FROM v", chapter: "c11")
        #expect(all == [["\(whole.original)", "\(whole.rebuilt)", "\(whole.spurious)", "\(whole.lost)"]])
    }

    @Test func closureMatchesTheServer() async throws {
        let server = try await answer("SELECT array_to_string(lhs, ','), array_to_string(rhs, ',') FROM dfs_planilhao", chapter: "c11")
        #expect(Set(server.map { "\($0[0].split(separator: ",").sorted()) \($0[1].split(separator: ",").sorted())" }) == Set(ClosureSketch.dependencies.map { "\($0.left.sorted()) \($0.right.sorted())" }))
        let columns = try await answer("SELECT attname FROM pg_attribute WHERE attrelid = 'planilhao'::regclass AND attnum > 0", chapter: "c11").joined()
        #expect(Set(columns) == Set(ClosureSketch.attributes))
        #expect(ClosureSketch(start: ["pedido_id"]).closure.count == 6 && ClosureSketch(start: ["sku"]).closure.count == 4)
        #expect(ClosureSketch(start: ["cliente_email"]).closure.count == 4 && ClosureSketch(start: ["pedido_id", "sku"]).isSuperkey)
        // A dependência declarada vale nos dados: nenhum determinante com dois valores do lado direito.
        for d in ClosureSketch.dependencies {
            let bad = try await answer("SELECT count(*) FROM (SELECT 1 FROM planilhao GROUP BY \(d.left.joined(separator: ", ")) HAVING count(DISTINCT ROW(\(d.right.joined(separator: ", ")))) > 1) x", chapter: "c11")
            #expect(bad == [["0"]], "\(d.left)")
        }
    }

    @Test func supportSchemasMatchTheServer() async throws {
        let boyceCodd = """
            CREATE TABLE a_bcnf (analista text PRIMARY KEY, area text NOT NULL); CREATE TABLE t_bcnf (cliente text, analista text REFERENCES a_bcnf, PRIMARY KEY (cliente, analista));
            INSERT INTO a_bcnf SELECT DISTINCT analista, area FROM suporte; INSERT INTO t_bcnf SELECT cliente, analista FROM suporte;
            """
        let composite = """
            CREATE TABLE a_fk (analista text PRIMARY KEY, area text NOT NULL, UNIQUE (analista, area));
            CREATE TABLE t_fk (cliente text, area text, analista text NOT NULL, PRIMARY KEY (cliente, area), FOREIGN KEY (analista, area) REFERENCES a_fk (analista, area));
            INSERT INTO a_fk SELECT DISTINCT analista, area FROM suporte; INSERT INTO t_fk SELECT cliente, area, analista FROM suporte;
            """
        for write in SupportSketch.Write.allCases {
            let values = "('\(write.row.joined(separator: "', '"))')"
            for schema in SupportSketch.Schema.allCases {
                let code = switch schema {
                case .third: try await sqlstate("INSERT INTO suporte (cliente, area, analista) VALUES \(values)", chapter: "c11")
                // A área não cabe no atendimento: só resta escrever cliente e analista, ou uma segunda área para a mesma pessoa.
                case .boyceCodd where write == .luana: try await sqlstate("\(boyceCodd) INSERT INTO a_bcnf VALUES ('Luana', 'hardware')", chapter: "c11")
                case .boyceCodd: try await sqlstate("\(boyceCodd) INSERT INTO t_bcnf VALUES ('Ana', 'Bianca')", chapter: "c11")
                case .composite: try await sqlstate("\(composite) INSERT INTO t_fk (cliente, area, analista) VALUES \(values)", chapter: "c11")
                }
                switch SupportSketch.outcome(write, in: schema) {
                case .accepted: #expect(code == nil, "\(write) \(schema)")
                case .rejected(let expected): #expect(code == expected, "\(write) \(schema)")
                case .nowhere: #expect(code == "23505", "\(write) \(schema)")
                }
            }
        }
    }

    // MARK: Capítulo 10

    /// O que o servidor tira do índice e o que o recheck descarta, contra a figura.
    @Test func eventIndexMatchesTheServer() async throws {
        let real = try await answer("SELECT id, (doc - 'usuario') #- '{device,app}' FROM eventos WHERE id <= 6 ORDER BY id", chapter: "c10")
        let events = EventSketch.events
        for (row, event) in zip(real, events) {
            #expect(try await answer("SELECT \(row[0]) = \(event.id) AND '\(row[1])'::jsonb = '\(event.json)'::jsonb") == [["t"]], "\(event.id)")
        }
        let table = "CREATE TEMP TABLE e7 ON COMMIT DROP AS SELECT * FROM (VALUES \(events.map { "(\($0.id), '\($0.json)'::jsonb)" }.joined(separator: ", "))) v(id, doc); SET LOCAL enable_seqscan = off;"
        for of in EventSketch.Class.allCases {
            for ask in EventSketch.Ask.allCases {
                let sketch = EventSketch.index(of, ask)
                let setup = "\(table) CREATE INDEX e7_gin ON e7 USING gin (doc \(of.rawValue));"
                let ids = try await undone("\(setup) SELECT id FROM e7 WHERE \(ask.rawValue) ORDER BY id").joined()
                #expect(Set(ids) == Set(sketch.question.matches.map(String.init)), "\(of) \(ask)")
                let plan = try await undone("\(setup) EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT id FROM e7 WHERE \(ask.rawValue)").joined().joined(separator: "\n")
                #expect(plan.contains("Bitmap Index Scan") == (sketch.question.items != nil), "\(of) \(ask)")
                if sketch.question.items != nil {
                    #expect(plan.contains("Bitmap Index Scan on e7_gin (actual rows=\(sketch.candidates.count).00"), "\(plan)")
                    #expect(plan.contains("Rows Removed by Index Recheck: \(sketch.dropped.count)") == !sketch.dropped.isEmpty, "\(plan)")
                }
            }
        }
        // As listas de cada chave: o índice as acha em qualquer nível, mesmo que o `?` só olhe o primeiro.
        for key in ["device", "os", "valor", "origem"] {
            let plan = try await undone("\(table) CREATE INDEX e7_gin ON e7 USING gin (doc); EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF) SELECT id FROM e7 WHERE doc ? '\(key)'").joined().joined(separator: "\n")
            #expect(plan.contains("Bitmap Index Scan on e7_gin (actual rows=\(EventSketch.index(.keysAndValues, .contains).postings(.init(.key, key)).count).00"), "\(key)")
        }
    }

    @Test(arguments: SearchSketch.Configuration.allCases) func searchMatchesTheServer(_ configuration: SearchSketch.Configuration) async throws {
        let sketch = SearchSketch(configuration), name = configuration.rawValue
        let vector = try await answer("SELECT lexeme, positions[1] FROM unnest(to_tsvector('\(name)', '\(SearchSketch.words.joined(separator: " "))')) ORDER BY 2", chapter: "c10")
        #expect(vector == sketch.vector.sorted { $0.position < $1.position }.map { [$0.lexeme, "\($0.position)"] })
        for query in SearchSketch.Query.allCases {
            let asked = "websearch_to_tsquery('\(name)', '\(query.rawValue)')"
            #expect(try await answer("SELECT \(asked)", chapter: "c10") == [[sketch.tsquery(query)]], "\(query)")
            let found = try await answer("SELECT id, pergunta FROM faq WHERE to_tsvector('\(name)', pergunta || ' ' || resposta) @@ \(asked) ORDER BY id", chapter: "c10")
            #expect(found == sketch.found(query).map { ["\($0)", SearchSketch.faq[$0]!] }, "\(query)")
            let like = try await answer("SELECT id FROM faq WHERE pergunta || ' ' || resposta ILIKE '%\(query.words.joined(separator: " "))%' ORDER BY id", chapter: "c10").joined()
            #expect(Array(like) == SearchSketch.like(query).map(String.init), "\(query)")
        }
    }

    @Test(arguments: [("Cavalcanti", "Cavalcante"), ("Cavalcanti", "Cavaucanti"), ("Notebook", "Notbook"), ("João", "Joao"), ("Ana Lua", "lua"), ("aaaa", "aa"), ("Cavalcanti", "")])
    func trigramsMatchTheServer(_ left: String, _ right: String) async throws {
        let sketch = TrigramSketch(left, right)
        let row = try await answer("SELECT cardinality(show_trgm('\(left)')), cardinality(show_trgm('\(right)')), round(similarity('\(left)', '\(right)')::numeric, 4)", chapter: "c10")[0]
        #expect(row[0] == "\(sketch.left.count)" && row[1] == "\(sketch.right.count)")
        #expect(abs(Double(row[2])! - sketch.similarity) < 0.0001)
    }

    @Test(arguments: [false, true]) func bookingsMatchTheServer(_ closed: Bool) async throws {
        typealias Sketch = BookingSketch
        let bounds = closed ? "[]" : "[)"
        let at = { (half: String) in "timestamptz '2025-03-10 00:00-03' + \(half) * interval '30 minutes'" }
        let rows = try await answer("SELECT id, sala_id, responsavel, (extract(epoch FROM lower(periodo) - \(at("0"))) / 1800)::int, (extract(epoch FROM upper(periodo) - \(at("0"))) / 1800)::int FROM reservas WHERE sala_id IN (1, 2) AND periodo && tstzrange('2025-03-10 00:00-03', '2025-03-11 00:00-03') ORDER BY id", chapter: "c10")
        #expect(rows == Sketch.bookings.map { ["\($0.id)", "\($0.room)", $0.name, "\($0.period.start)", "\($0.period.end)"] })

        let table = "b(id, periodo) AS (VALUES \(Sketch.bookings.map { "(\($0.id), tstzrange(\(at("\($0.period.start)")), \(at("\($0.period.end)")), '\(bounds)'))" }.joined(separator: ", ")))"
        let server = try await answer("""
            WITH \(table), n AS (SELECT s, e, tstzrange(\(at("s")), \(at("e")), '\(bounds)') AS periodo FROM generate_series(16, 36) s, generate_series(16, 36) e WHERE s < e)
            SELECT s, e, id, b.periodo && n.periodo, b.periodo -|- n.periodo FROM n, b ORDER BY s, e, id
            """)
        var mine: [[String]] = []
        for s in 16..<36 {
            for e in (s + 1)...36 {
                let sketch = Sketch(period: .init(s, e), room: 1, closed: closed)
                for b in Sketch.bookings { mine.append(["\(s)", "\(e)", "\(b.id)", sketch.overlaps(b.period, sketch.period) ? "t" : "f", sketch.touches(b.period, sketch.period) ? "t" : "f"]) }
            }
        }
        #expect(server == mine)
        for room in 1...2 {
            let ids = Sketch.bookings.filter { $0.room == room }.map { "\($0.id)" }.joined(separator: ", ")
            let free = try await answer("""
                WITH \(table), f AS (SELECT unnest(tstzmultirange(tstzrange(\(at("16")), \(at("36")), '\(bounds)')) - range_agg(periodo)) AS r FROM b WHERE id IN (\(ids)))
                SELECT (extract(epoch FROM lower(r) - \(at("0"))) / 1800)::int, (extract(epoch FROM upper(r) - \(at("0"))) / 1800)::int, lower_inc(r), upper_inc(r) FROM f ORDER BY 1
                """)
            #expect(free == Sketch(period: .init(16, 17), room: room, closed: closed).free.map { ["\($0.period.start)", "\($0.period.end)", $0.startsClosed ? "t" : "f", $0.endsClosed ? "t" : "f"] })
        }
        #expect(try await sqlstate("INSERT INTO reservas VALUES (8, 1, 'Nova', '[2025-03-10 11:00-03, 2025-03-10 12:00-03)')", chapter: "c10") == "23P01")
    }

    @Test func logicalOrderMatchesTheServer() async throws {
        let ids = OrderSketch.orders.map { "\($0.id)" }.joined(separator: ", ")
        let table = "(SELECT * FROM pedidos WHERE id IN (\(ids)))"
        let rows = try await answer("SELECT p.id, split_part(c.nome, ' ', 1), c.uf, p.status = 'cancelado' FROM \(table) p JOIN clientes c ON c.id = p.cliente_id ORDER BY p.id", chapter: "c04")
        #expect(rows == OrderSketch.orders.map { ["\($0.id)", $0.name, $0.uf, $0.cancelled ? "t" : "f"] })
        for filter in OrderSketch.Filter.allCases {
            for having in [OrderSketch.Having.count(1), .count(2), .count(3), .alias] {
                let sketch = OrderSketch(filter: filter, having: having)
                let sql = sketch.query(from: table).map(\.text).joined(separator: "\n")
                if sketch.failure != nil {
                    #expect(try await sqlstate(sql, chapter: "c04") == "42703", "\(sql)")
                } else {
                    #expect(try await answer(sql, chapter: "c04") == sketch.limited.map { [$0.uf, "\($0.orders.count)", "\($0.customers)"] }, "\(sql)")
                }
            }
        }
    }

    @Test func filterInOnOrWhereMatchesTheServer() async throws {
        let table = "(SELECT * FROM pedidos WHERE id IN (15, 18, 57, 207))"
        let pairs = try await answer("SELECT split_part(c.nome, ' ', 1), p.id, p.status FROM clientes c JOIN \(table) p ON p.cliente_id = c.id ORDER BY c.id, p.id", chapter: "c04")
        #expect(pairs == OuterFilterSketch.pairs.map { [$0.customer, "\($0.order!)", $0.status!] })
        #expect(try await answer("SELECT count(*) FROM pedidos WHERE cliente_id = 23", chapter: "c04") == [["0"]])
        for place in OuterFilterSketch.Place.allCases {
            let condition = place == .on ? "AND" : "WHERE"
            let rows = try await answer("""
                SELECT split_part(c.nome, ' ', 1), count(p.id)
                FROM (SELECT * FROM clientes WHERE id IN (1, 7, 23)) c LEFT JOIN \(table) p ON p.cliente_id = c.id \(condition) p.status = 'cancelado'
                GROUP BY c.id, c.nome ORDER BY c.id
                """, chapter: "c04")
            #expect(rows == OuterFilterSketch(place).counts.map { [$0.name, "\($0.count)"] })
        }
    }

    @Test func pushedFiltersMatchTheServer() async throws {
        let from = "FROM pedidos p JOIN clientes c ON c.id = p.cliente_id", status = "p.status = 'cancelado'", uf = "c.uf = 'SP'"
        let counts = try await answer("SELECT (SELECT count(*) FROM pedidos), (SELECT count(*) FROM clientes), (SELECT count(*) FROM pedidos p WHERE \(status)), (SELECT count(*) FROM clientes c WHERE \(uf)), (SELECT count(*) FROM pedidos, clientes)", chapter: "c04")
        #expect(counts == [[PushdownSketch.orders, PushdownSketch.customers, PushdownSketch.cancelled, PushdownSketch.fromSP, PushdownSketch.orders * PushdownSketch.customers].map(String.init)])
        for (statusFirst, ufFirst) in [(true, true), (true, false), (false, true), (false, false)] {
            let filters = (statusFirst ? [status] : []) + (ufFirst ? [uf] : [])
            let joined = try await answer("SELECT count(*) \(from)" + (filters.isEmpty ? "" : " WHERE " + filters.joined(separator: " AND ")), chapter: "c04")
            #expect(joined == [["\(PushdownSketch(statusFirst: statusFirst, ufFirst: ufFirst).joined)"]])
        }
        let result = try await answer("SELECT p.id, c.nome \(from) WHERE \(status) AND \(uf) ORDER BY p.id", chapter: "c04")
        #expect(result == PushdownSketch.result.map { ["\($0.id)", $0.name] })
        let plan = try await answer("EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, BUFFERS OFF, SUMMARY OFF) SELECT c.nome, p.id \(from) WHERE \(status) AND \(uf)", chapter: "c04").map { $0[0] }
        #expect(plan[0].contains("Hash Join") && plan[0].contains("rows=3.00"))
        #expect(plan.contains { $0.contains("Seq Scan on pedidos p (actual rows=10.00") } && plan.contains { $0.contains("Seq Scan on clientes c (actual rows=9.00") })
    }

    @Test func joinGridMatchesTheServer() async throws {
        let tables = """
            WITH clientes(id, nome) AS (VALUES \(JoinGridSketch.customers.map { "(\($0.id), '\($0.name)')" }.joined(separator: ", "))),
                 pedidos(id, cliente_id) AS (VALUES \(JoinGridSketch.orders.map { "(\($0.id), \($0.customer))" }.joined(separator: ", ")))
            """
        for kind in JoinGridSketch.Kind.allCases {
            for onlyAna in [false, true] {
                let sketch = JoinGridSketch(kind, onlyAna: onlyAna)
                let mine = sketch.result.map { kind.isJoin ? [$0.customer ?? "NULL", $0.order.map(String.init) ?? "NULL"] : [$0.customer!] }
                let rows = try await answer("\(tables) \(sketch.sql)")
                #expect(rows.sorted { $0.joined() < $1.joined() } == mine.sorted { $0.joined() < $1.joined() }, "\(sketch.sql)")
            }
        }
    }

    @Test func joinAlgorithmsMatchTheServer() async throws {
        let tables = """
            CREATE TEMP TABLE contas AS SELECT g AS id FROM generate_series(1, 5) g;
            CREATE TEMP TABLE eventos AS SELECT * FROM (VALUES \(JoinAlgorithmSketch.file.enumerated().map { "(\($0.offset), \($0.element))" }.joined(separator: ", "))) v(id, conta_id);
            """
        for less in [false, true] {
            for accounts in 1...5 {
                let join = "FROM contas c JOIN eventos e ON e.conta_id \(less ? "<" : "=") c.id WHERE c.id <= \(accounts)"
                let pairs = try await undone("\(tables) SELECT count(*) \(join)")
                for method in JoinAlgorithmSketch.Method.allCases {
                    for tight in [false, true] {
                        let sketch = JoinAlgorithmSketch(method, accounts: accounts, less: less, tight: tight)
                        guard sketch.available else { continue }
                        #expect(pairs == [["\(sketch.pairs(through: sketch.moves.count))"]], "\(method) \(accounts) \(less) \(tight)")
                    }
                }
            }
        }
        // Com `<`, desligar o Nested Loop não faz o planner achar um Hash Join nem um Merge Join.
        let forced = try await undone("\(tables) SET LOCAL enable_nestloop = off; EXPLAIN (COSTS OFF) SELECT * FROM contas c JOIN eventos e ON e.conta_id < c.id")
        #expect(forced[0] == ["Nested Loop"])
        #expect(JoinAlgorithmSketch(.hash, tight: true).batches == 4)
        #expect(JoinAlgorithmSketch(.hash, tight: true).totalReads == 2 * JoinAlgorithmSketch.file.count)
    }

    @Test func lateralMatchesTheServer() async throws {
        for customer in LateralSketch.customers {
            let rows = try await answer("SELECT id, criado_em::date FROM pedidos WHERE cliente_id = \(customer.id) ORDER BY criado_em DESC, id DESC LIMIT 3", chapter: "c05")
            #expect(rows == customer.orders.map { ["\($0.id)", $0.day] })
        }
        for keepsEmpty in [false, true] {
            let sketch = LateralSketch(keepsEmpty: keepsEmpty)
            let rows = try await answer(sketch.sql().joined(separator: "\n") + " ORDER BY c.id, u.dia DESC", chapter: "c05")
            #expect(rows.map { [String($0[0].prefix { $0 != " " }), $0[1], $0[2]] } == sketch.result.map { [$0.customer, $0.order.map { "\($0.id)" } ?? "NULL", $0.order?.day ?? "NULL"] })
        }
    }


    @Test func aggregateStatesMatchTheServer() async throws {
        let rows = AggregateSketch.values.map { "(\($0.map(String.init) ?? "NULL"))" }.joined(separator: ", ")
        for input in AggregateSketch.Input.allCases {
            let sketch = AggregateSketch(input)
            let columns = AggregateSketch.Function.allCases.map { function in
                let sql = sketch.sql(function)
                return function == .avg ? "round(\(sql), 2)" : sql
            }
            let real = try await answer("SELECT \(columns.joined(separator: ", ")) FROM (VALUES \(rows)) v(x)\(input == .none ? " WHERE false" : "")")
            let drawn: [String] = AggregateSketch.Function.allCases.map { sketch.result($0).replacing(", ", with: ",") }
            #expect(real == [drawn], "\(input)")
        }
        // O estado inicial e a transição STRICT de cada um, do catálogo.
        let names: [AggregateSketch.Function: String] = [.countAll: "count()", .count: "count(\"any\")", .sum: "sum(int)", .avg: "avg(int)", .max: "max(int)", .arrayAgg: "array_agg(anynonarray)"]
        for (function, name) in names {
            let real = try await answer("SELECT COALESCE(agginitval, 'NULL'), p.proisstrict FROM pg_aggregate a JOIN pg_proc p ON p.oid = a.aggtransfn WHERE aggfnoid = '\(name)'::regprocedure")
            #expect(real[0][0] == AggregateSketch(.none).state(function, after: 0).replacing(", ", with: ","), "\(name)")
            let strict = real[0][1] == "t"
            if function != .countAll { #expect(strict == (AggregateSketch(.all).effect(function, nil) == .skipped), "\(name)") }
        }
    }

    @Test func rollupMarginsMatchTheServer() async throws {
        for form in RollupSketch.Form.allCases {
            let sketch = RollupSketch(form)
            let real = try await answer("""
                SELECT mes, metodo, sum(valor), GROUPING(mes, metodo)
                FROM (SELECT date_trunc('month', pago_em)::date AS mes, metodo, valor FROM pagamentos WHERE pago_em >= '2025-10-01' AND pago_em < '2026-01-01') t
                GROUP BY \(form.rawValue)
                """, chapter: "c06")
            var drawn: Set<[String]> = []
            for month in [0, 1, 2, nil] {
                for method in [0, 1, 2, nil] {
                    let level = RollupSketch.level(month: month, method: method)
                    guard sketch.levels.contains(level) else { continue }
                    let amount = RollupSketch.amount(month: month, method: method)
                    drawn.insert([month.map { RollupSketch.months[$0] } ?? "NULL", method.map { RollupSketch.methods[$0] } ?? "NULL", "\(amount / 100).\(String(amount % 100 + 100).suffix(2))", "\(level.rawValue)"])
                }
            }
            #expect(Set(real) == drawn, "\(form)")
            #expect(real.count == sketch.rows, "\(form)")
        }
    }

    @Test func percentilesMatchTheServer() async throws {
        let salaries = try await answer("SELECT salario::int FROM funcionarios WHERE departamento = 'Operações' ORDER BY 1", chapter: "c06")
        #expect(salaries == PercentileSketch.salaries.map { ["\($0)"] })
        let real = try await answer("""
            SELECT h, round((SELECT percentile_cont(h / 100.0) WITHIN GROUP (ORDER BY salario) FROM funcionarios WHERE departamento = 'Operações')::numeric, 2)::float8,
                   (SELECT percentile_disc(h / 100.0) WITHIN GROUP (ORDER BY salario) FROM funcionarios WHERE departamento = 'Operações')::int,
                   (SELECT avg(salario) FROM funcionarios WHERE departamento = 'Operações')::float8
            FROM generate_series(0, 100, 5) h ORDER BY h
            """, chapter: "c06")
        #expect(real.count == 21)
        for row in real {
            let sketch = PercentileSketch(hundredths: Int(row[0])!)
            #expect(abs(Double(row[1])! - sketch.continuous) < 0.01, "\(row)")
            #expect(Int(row[2]) == sketch.discrete, "\(row)")
            #expect(Double(row[3]) == PercentileSketch.mean)
        }
    }

    @Test func groupingBoxesMatchTheServer() async throws {
        let rows = GroupingSketch.file.map { "('\($0.key)', \($0.value))" }.joined(separator: ", ")
        let real = try await answer("SELECT metodo, sum(valor) FROM (VALUES \(rows)) v(metodo, valor) GROUP BY metodo ORDER BY metodo")
        for sketch in [GroupingSketch(sorted: false), GroupingSketch(sorted: false, limit: 2), GroupingSketch(sorted: true)] {
            let drawn: [[String]] = sketch.moments.last!.output.sorted { $0.key < $1.key }.map { [$0.key, String($0.sum)] }
            #expect(drawn == real)
        }
        #expect(GroupingSketch(sorted: false).most == 3)
        #expect(GroupingSketch(sorted: false, limit: 2).most == 2)
        #expect(GroupingSketch(sorted: true).most == 1)
        // Os grupos demais para a memória vão para o disco e voltam: o plano conta as levas.
        let plan = try await undone("""
            SET LOCAL work_mem = '64kB'; SET LOCAL enable_sort = off; SET LOCAL max_parallel_workers_per_gather = 0;
            EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, BUFFERS OFF) SELECT g % 20000, count(*) FROM generate_series(1, 60000) g GROUP BY 1
            """)
        #expect(plan.contains { $0[0].contains("Batches") && $0[0].contains("Disk Usage") })
    }

    @Test func mergeClausesMatchTheServer() async throws {
        for missing in MergeSketch.Missing.allCases {
            let sketch = MergeSketch(missing: missing)
            let sql = sketch.sql.map(\.text).joined(separator: "\n")
            let drawn: [[String]] = MergeSketch.skus.compactMap { sku in sketch.action(sku).map { [$0, String(sku)] } }
            let returned = try await undone("WITH m AS (\(sql)) SELECT * FROM m AS m(acao, sku) ORDER BY sku", chapter: "c03")
            #expect(returned == drawn, "\(missing)")
            // O catálogo depois: preço e ativo de cada linha.
            let left = try await undone("\(sql); SELECT sku, (preco * 100)::int, ativo FROM catalogo ORDER BY sku", chapter: "c03")
            let after: [[String]] = MergeSketch.skus.compactMap { sku in
                let clause = sketch.clause(sku)
                if clause == nil || clause == .skip { return MergeSketch.catalog[sku].map { [String(sku), String($0), "t"] } }
                if clause == .missing { return missing == .delete ? nil : [String(sku), String(MergeSketch.catalog[sku]!), "f"] }
                return [String(sku), String(MergeSketch.feed[sku]!), "t"]
            }
            #expect(left == after, "\(missing)")
            let swapped = MergeSketch(missing: missing, skipFirst: true).sql.map(\.text).joined(separator: "\n")
            let code = try await sqlstate(swapped, chapter: "c03")
            #expect(code == MergeSketch.unreachable)
        }
        let feed = try await answer("SELECT sku, (preco * 100)::int FROM feed_fornecedor ORDER BY sku", chapter: "c03")
        let drawnFeed: [[String]] = MergeSketch.feed.sorted { $0.key < $1.key }.map { [String($0.key), String($0.value)] }
        #expect(feed == drawnFeed)
    }

    @Test func doubleMatchesMatchTheServer() async throws {
        for promoFirst in [true, false] {
            for command in DoubleMatchSketch.Command.allCases {
                let sketch = DoubleMatchSketch(command, promoFirst: promoFirst)
                let source = sketch.source.map { "(4, \($0.price), '\($0.origin)')" }.joined(separator: ", ")
                let sql = "CREATE TABLE reajuste (produto_id int, novo_preco numeric(10,2), origem text); INSERT INTO reajuste VALUES \(source); \(sketch.sql.joined(separator: "\n"))"
                if sketch.fails {
                    let code = try await sqlstate(sql, chapter: "c03")
                    #expect(code == "21000", "\(command)")
                } else {
                    let price = try await undone("\(sql); SELECT preco FROM catalogo WHERE sku = 4", chapter: "c03")
                    #expect(price == [[sketch.moments.last!.price]], "\(command) \(promoFirst)")
                }
            }
        }
    }

    /// Duas conexões de verdade, com os comandos da figura na ordem da figura.
    @Test func upsertRaceMatchesTheServer() async throws {
        let sessions = [try Self.shared.connect("teste"), try Self.shared.connect("teste")]
        @Sendable func run(_ session: Int, _ sql: String) async throws -> String {
            try await sessions[session].perform { c in
                do {
                    let result = try c.execNow("SET search_path TO corrida; \(sql)").result
                    return sql.hasPrefix("SELECT") ? (result.rows.first?.first ?? nil) ?? "" : "ok"
                } catch let error as PGError { return error.code ?? "?" }
            }
        }
        for mode in UpsertRaceSketch.Mode.allCases {
            let sketch = UpsertRaceSketch(mode)
            _ = try await run(0, "DROP SCHEMA IF EXISTS corrida CASCADE; CREATE SCHEMA corrida; CREATE TABLE corrida.visita (pagina text PRIMARY KEY, total int NOT NULL); INSERT INTO corrida.visita VALUES ('/', \(UpsertRaceSketch.before))")
            var waiting: Task<String, any Error>?
            for act in sketch.acts {
                if let expected = act.answer {
                    let real = try await run(act.session, act.sql)
                    #expect(real == expected, "\(mode) \(act.sql)")
                } else {
                    waiting = Task { try await run(act.session, act.sql) }
                    // Parada na trava da outra, e não só atrasada.
                    var blocked = "0"
                    for _ in 0..<100 where blocked == "0" {
                        try await Task.sleep(for: .milliseconds(20))
                        blocked = try await run(0, "SELECT count(*) FROM pg_stat_activity WHERE wait_event_type = 'Lock' AND query LIKE '%ON CONFLICT%' AND pid <> pg_backend_pid()")
                    }
                    #expect(blocked == "1")
                }
                if let release = act.releases {
                    let real = try await waiting?.value
                    #expect(real == release)
                }
            }
            let total = try await run(0, "SELECT total FROM visita WHERE pagina = '\(sketch.page)'")
            #expect(total == String(sketch.total), "\(mode)")
        }
        _ = try await run(0, "DROP SCHEMA corrida CASCADE")
    }

    @Test func statementSnapshotMatchesTheServer() async throws {
        let pages = try await answer("SELECT pagina, total FROM visita ORDER BY pagina", chapter: "c03")
        #expect(pages == SnapshotSketch.pages.map { [$0.page, String($0.total)] })
        let first = SnapshotSketch(.insert).moments
        let inside = try await undone("""
            WITH novo AS (INSERT INTO visita (pagina, total) VALUES ('/promo', 1) RETURNING pagina)
            SELECT (SELECT count(*) FROM visita), (SELECT count(*) FROM novo)
            """, chapter: "c03")
        #expect(inside == [first[2].read.map { String($0) }])
        let next = try await undone("INSERT INTO visita (pagina, total) VALUES ('/promo', 1); SELECT count(*) FROM visita", chapter: "c03")
        #expect(next == [first[3].read.map { String($0) }])
        let twice = """
            WITH a AS (UPDATE visita SET total = 1000 WHERE pagina = '/' RETURNING total),
                 b AS (UPDATE visita SET total = 2000 WHERE pagina = '/' RETURNING total)
            SELECT 'a: ' || total FROM a UNION ALL SELECT 'b: ' || total FROM b
            """
        let second = SnapshotSketch(.twoUpdates).moments
        let returned = try await undone(twice, chapter: "c03")
        #expect(returned == [second[2].returned])
        let kept = try await undone("\(twice); SELECT total FROM visita WHERE pagina = '/'", chapter: "c03")
        #expect(kept == [second[3].read.map { String($0) }])
    }

    @Test func emptyingATableMatchesTheServer() async throws {
        let now = try Self.shared.connect("teste"), old = try Self.shared.connect("teste")
        func run(_ c: PGConnection, _ sql: String) async throws -> String {
            try await c.perform { c in (try c.execNow(sql).result.rows.first?.first ?? nil) ?? "" }
        }
        let size = "SELECT pg_relation_size('esvazia.job')"
        for command in EmptyingSketch.Command.allCases {
            let moments = EmptyingSketch(command).moments
            _ = try await run(now, "DROP SCHEMA IF EXISTS esvazia CASCADE; CREATE SCHEMA esvazia; CREATE TABLE esvazia.job (id int, payload text) WITH (autovacuum_enabled = off); INSERT INTO esvazia.job SELECT g, 'x' FROM generate_series(1, \(EmptyingSketch.rows)) g")
            _ = try await run(now, "SET search_path TO esvazia, public")
            let before = try await run(now, size)
            #expect(before == String(moments[0].bytes))
            // A foto da transação antiga nasce na primeira consulta, que não toca em `job`.
            _ = try await run(old, "BEGIN ISOLATION LEVEL REPEATABLE READ; SELECT count(*) FROM public.categorias")
            _ = try await run(now, EmptyingSketch(command).sql)
            let after = try await run(now, size)
            #expect(after == String(moments[2].bytes))
            if command == .delete {
                let marked = try await run(now, "SELECT count(*) FROM heap_page_items(get_raw_page('esvazia.job', 0)) WHERE t_xmax <> 0")
                #expect(marked == String(EmptyingSketch.rows))
            }
            let seen = try await run(old, "SELECT count(*) FROM esvazia.job")
            #expect(seen == String(moments[3].seen!), "\(command)")
            _ = try await run(old, "COMMIT")
            _ = try await run(now, "VACUUM esvazia.job")
            let clean = try await run(now, size)
            #expect(clean == String(moments[4].bytes), "\(command)")
        }
        _ = try await run(now, "DROP SCHEMA esvazia CASCADE")
    }

    @Test func instantsMatchTheServer() async throws {
        for literal in InstantSketch.Literal.allCases {
            for writer in InstantSketch.Zone.allCases {
                for reader in InstantSketch.Zone.allCases {
                    for absolute in [true, false] {
                        let sketch = InstantSketch(literal, writer: writer, reader: reader, absolute: absolute)
                        let type = absolute ? "timestamptz" : "timestamp"
                        let real = try await undone("""
                            CREATE TEMP TABLE g (t \(type));
                            SET LOCAL TimeZone = '\(writer.rawValue)'; INSERT INTO g VALUES ('\(literal.rawValue)');
                            SET LOCAL TimeZone = '\(reader.rawValue)';
                            SELECT t::text, (extract(epoch FROM t - \(type) '2000-01-01 00:00\(absolute ? "Z" : "")') * 1000000)::bigint,
                                   \(absolute ? "(t AT TIME ZONE 'UTC')::text" : "t::text") FROM g
                            """)
                        #expect(real == [[sketch.shown, String(sketch.micros), sketch.utc]], "\(literal) \(writer) \(reader) \(type)")
                    }
                }
            }
        }
    }

    /// Cada combinação da figura, com COMMIT de verdade: o código do erro e o momento em que ele vem.
    @Test func referentialActionsMatchTheServer() async throws {
        let c = try Self.shared.connect("teste")
        func run(_ sql: String) async throws -> String? {
            try await c.perform { c in
                do { try c.execNow(sql); return nil } catch let error as PGError { return error.code ?? "?" }
            }
        }
        for post in ReferentialSketch.Action.allCases {
            for comment in [ReferentialSketch.Action.noAction, .cascade] {
                for deferred in [false, true] {
                    let sketch = ReferentialSketch(post: post, comment: comment, deferred: deferred)
                    #expect(try await run("DROP SCHEMA IF EXISTS cadeia CASCADE; CREATE SCHEMA cadeia; SET search_path TO cadeia; \(sketch.schema)") == nil)
                    #expect(try await run("BEGIN") == nil)
                    let inside = try await run("DELETE FROM autor WHERE id = 1"), outside = try await run("COMMIT")
                    #expect(inside == (sketch.failure?.mark == .commit ? nil : sketch.failure?.code), "\(sketch)")
                    #expect(outside == (sketch.failure?.mark == .commit ? sketch.failure?.code : nil), "\(sketch)")
                    let counts = try await c.perform { c in
                        try c.execNow("SELECT (SELECT count(*) FROM autor), (SELECT count(*) FROM post), (SELECT count(*) FROM comentario), (SELECT count(*) FROM post WHERE autor_id IS NULL)").result.rows.map { $0.map { $0 ?? "NULL" } }
                    }
                    let last = sketch.moments.last!
                    let drawn = [last.author ? 1 : 0, last.posts ? 2 : 0, last.comments ? 3 : 0, last.nulled ? 2 : 0]
                    #expect(counts == [drawn.map { String($0) }], "\(sketch)")
                    #expect(6 - drawn[0] - drawn[1] - drawn[2] == sketch.removed)
                }
            }
        }
        _ = try await run("DROP SCHEMA cadeia CASCADE")
    }

    /// Regravar troca o arquivo da tabela e o do índice; conferir lê a tabela sem trocar nada.
    @Test func alterTableCostsMatchTheServer() async throws {
        let measure = "SELECT pg_relation_filenode('eventos'), pg_relation_filenode('eventos_pkey'), pg_stat_get_xact_numscans('eventos'::regclass)"
        for command in AlterSketch.Command.allCases {
            let sketch = AlterSketch(command)
            var before = "\(AlterSketch.setup);"
            for act in sketch.acts {
                // Medidos na mesma transação: os números de arquivo de duas não se comparam.
                let new = try await undone("""
                    \(before) CREATE TEMP TABLE m(f, i, s) AS \(measure);
                    ALTER TABLE eventos \(act.sql);
                    SELECT a.f <> m.f, a.i <> m.i, a.s > m.s FROM (\(measure)) a(f, i, s), m
                    """, chapter: "c02")[0]
                let rewrote = act.cost == .rewrite ? "t" : "f"
                #expect(new[0] == rewrote && new[1] == rewrote, "\(act.sql)")
                #expect(new[2] == (act.cost == .catalog ? "f" : "t"), "\(act.sql)")
                before += " ALTER TABLE eventos \(act.sql);"
            }
            if let missing = sketch.missing {
                let kept = try await undone("\(before) SELECT atthasmissing, \(missing == "0" ? "attmissingval::text = '{0}'" : "attmissingval IS NOT NULL") FROM pg_attribute WHERE attrelid = 'eventos'::regclass AND attnum > 0 ORDER BY attnum DESC LIMIT 1", chapter: "c02")
                #expect(kept == [["t", "t"]], "\(command)")
            }
        }
        // O lock do VALIDATE deixa ler e gravar; o do ADD, não.
        let c = try Self.shared.connect("teste")
        let modes = try await c.perform { c in
            try c.execNow("DROP SCHEMA IF EXISTS trava CASCADE; CREATE SCHEMA trava; SET search_path TO trava; CREATE TABLE eventos (id bigint PRIMARY KEY, tipo text); ALTER TABLE eventos ADD CONSTRAINT tipo_ok CHECK (tipo <> '') NOT VALID")
            // Num envio só, o BEGIN levaria junto os comandos de antes, e o ROLLBACK desfaria tudo.
            try c.execNow("BEGIN; ALTER TABLE eventos VALIDATE CONSTRAINT tipo_ok")
            let modes = try c.execNow("SELECT mode FROM pg_locks WHERE relation = 'eventos'::regclass AND pid = pg_backend_pid() AND granted").result.rows
            try c.execNow("ROLLBACK; DROP SCHEMA trava CASCADE")
            return modes.map { $0[0] ?? "" }
        }
        #expect(modes == ["ShareUpdateExclusiveLock"])
    }

    /// As três formas dão as linhas da figura, e o plano conta as execuções e as linhas lidas pela de dentro.
    @Test func correlatedLoopsMatchTheServer() async throws {
        let values = CorrelatedSketch.rows.map { "(\($0.id), \($0.category), \($0.price))" }.joined(separator: ", ")
        let setup = "CREATE TEMP TABLE produtos (id int, categoria_id int, preco numeric); INSERT INTO produtos VALUES \(values); ANALYZE produtos;"
        let shop = try await answer("SELECT id, nome, categoria_id, preco::float8 FROM produtos WHERE categoria_id IN (3, 9) ORDER BY id", chapter: "c07")
        let drawn = CorrelatedSketch.rows.map { [String($0.id), $0.name, String($0.category), String(Int($0.price))] }
        #expect(shop == drawn)
        for mode in CorrelatedSketch.Mode.allCases {
            let sketch = CorrelatedSketch(mode), last = sketch.moments.last!
            let rows = try await undone("\(setup) \(sketch.sql) ORDER BY 1")
            let passing = CorrelatedSketch.rows.filter { sketch.passes($0) }.map { [String($0.id)] }
            #expect(rows == passing, "\(mode)")
            let plan = try await undone("\(setup) SET LOCAL enable_hashjoin = on; EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF) \(sketch.sql)").map { $0[0] }.joined(separator: "\n")
            switch mode {
            case .correlated:
                #expect(plan.contains("SubPlan 1"))
                #expect(plan.contains("loops=\(last.runs))") && last.runs == 5 && last.read == 25, "\(plan)")
            case .once:
                #expect(plan.contains("InitPlan 1") && !plan.contains("loops=5"), "\(plan)")
            case .grouped:
                #expect(plan.contains("Aggregate") && !plan.contains("SubPlan"), "\(plan)")
            }
        }
    }

    /// As doze combinações da figura: a cerca, as páginas, as linhas e o espaço da CTE.
    @Test func cteFencesMatchTheServer() async throws {
        for twice in [false, true] {
            for keyword in FenceSketch.Keyword.allCases {
                for volatile in [false, true] {
                    let sketch = FenceSketch(twice: twice, keyword: keyword, volatile: volatile)
                    let plan = try await answer("EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF) \(sketch.cte) \(sketch.main)", chapter: "c07").map { $0[0] }
                    let text = plan.joined(separator: "\n"), name = "\(twice) \(keyword) \(volatile)\n\(text)"
                    #expect(text.contains("CTE e") == sketch.fenced, "\(name)")
                    let pages = plan.first { $0.contains("Buffers: shared") }.map { line in
                        line.split(separator: " ").compactMap { part in part.contains("=") && !part.contains("dirtied") ? Int(part.split(separator: "=")[1]) : nil }.reduce(0, +)
                    }
                    #expect(pages == sketch.pages, "\(name)")
                    if let stored = sketch.stored { #expect(text.contains("Maximum Storage: \(stored)kB"), "\(name)") }
                    for kept in sketch.kept { #expect(text.contains("rows=\(kept).00"), "\(name)") }
                    #expect(text.contains("rows=\(FenceSketch.table).00") == sketch.fenced, "\(name)")
                }
            }
        }
    }

    @Test func islandsAndSessionsMatchTheServer() async throws {
        let days = try await answer("SELECT extract(day FROM dia)::int, row_number() OVER (ORDER BY dia), extract(day FROM dia - (row_number() OVER (ORDER BY dia))::int)::int FROM vendas_diarias WHERE dia < '2025-02-01' ORDER BY dia", chapter: "c08")
        let drawn = IslandSketch.days.map { [String($0.day), String($0.number), String($0.key)] }
        #expect(days == drawn)
        #expect(IslandSketch.islands.count == 7)
        for limit in 5...60 {
            let sketch = SessionSketch(limit: limit)
            let rows = try await answer("""
                WITH m AS (SELECT id, criado_em, criado_em::date - lag(criado_em::date) OVER w AS d,
                                  CASE WHEN criado_em::date - lag(criado_em::date) OVER w <= \(limit) THEN 0 ELSE 1 END AS nova
                           FROM pedidos WHERE cliente_id = 2 WINDOW w AS (ORDER BY criado_em, id))
                SELECT criado_em::date::text, coalesce(d, 0), nova, sum(nova) OVER (ORDER BY criado_em, id) FROM m ORDER BY criado_em, id
                """, chapter: "c08")
            let expected = SessionSketch.orders.indices.map { i in
                [SessionSketch.orders[i].date, String(SessionSketch.orders[i].gap ?? 0), String(sketch.flags[i]), String(sketch.sessions[i])]
            }
            #expect(rows == expected, "limite \(limit)")
        }
    }

    @Test func rankingTiesMatchTheServer() async throws {
        let rows = try await answer("SELECT jogador, pontos, row_number() OVER (ORDER BY pontos DESC, jogador), rank() OVER w, dense_rank() OVER w FROM placar WINDOW w AS (ORDER BY pontos DESC) ORDER BY pontos DESC, jogador", chapter: "c08")
        let drawn = RankSketch.board.indices.map { i in
            [RankSketch.board[i].name, String(RankSketch.board[i].points)] + RankSketch.Kind.allCases.map { String(RankSketch.value($0, i)) }
        }
        #expect(rows == drawn)
        let passing = RankSketch.Kind.allCases.map { RankSketch.passing($0, 5) }
        #expect(passing == [5, 7, 8])
    }

    @Test func windowsAndGroupsMatchTheServer() async throws {
        func money(_ cents: Int) -> String { "\(cents / 100).\(String(cents % 100 + 100).suffix(2))" }
        for mode in OverSketch.Mode.allCases {
            let sketch = OverSketch(mode)
            let rows = try await answer("SELECT * FROM (\(sketch.sql)) t ORDER BY \(mode == .group ? "categoria_id" : "preco DESC")", chapter: "c08")
            let shown: [[String]]
            if mode == .group {
                shown = [["3", money(sketch.average(0))], ["5", money(sketch.average(3))]]
            } else {
                shown = OverSketch.rows.indices.map { [OverSketch.rows[$0].name, money(OverSketch.rows[$0].cents), money(sketch.average($0))] }
            }
            #expect(rows == shown, "\(mode)")
        }
    }

    @Test func bagOperationsMatchTheServer() async throws {
        func list(_ counts: [Int]) -> String {
            let values = counts.indices.flatMap { v in Array(repeating: BagSketch.values[v].map(String.init) ?? "NULL", count: counts[v]) }
            return "SELECT unnest(ARRAY[\(values.joined(separator: ","))]::int[]) AS x"
        }
        for (a, b) in [(BagSketch.left, BagSketch.right), (BagSketch.right, BagSketch.left), ([4, 0, 2, 3], [1, 4, 2, 0])] {
            for operation in BagSketch.Operation.allCases {
                for all in [true, false] {
                    let sketch = BagSketch(operation, all: all)
                    let rows = try await answer("SELECT coalesce(x, 99), count(*) FROM (\(list(a)) \(sketch.name) \(list(b))) t GROUP BY 1 ORDER BY 1", chapter: "c09")
                    let drawn = BagSketch.values.indices.compactMap { v -> [String]? in
                        let copies = sketch.copies(a[v], b[v])
                        return copies == 0 ? nil : [String(BagSketch.values[v] ?? 99), String(copies)]
                    }
                    #expect(rows == drawn, "\(sketch.name) \(a) \(b)")
                }
            }
        }
    }

    @Test func fiveWaysToExcludeMatchTheServer() async throws {
        let queries: [ExcludeSketch: String] = [
            .except: "SELECT x FROM a EXCEPT SELECT x FROM b", .exceptAll: "SELECT x FROM a EXCEPT ALL SELECT x FROM b",
            .notExists: "SELECT x FROM a WHERE NOT EXISTS (SELECT 1 FROM b WHERE b.x = a.x)",
            .leftJoin: "SELECT a.x FROM a LEFT JOIN b ON b.x = a.x WHERE b.x IS NULL", .notIn: "SELECT x FROM a WHERE x NOT IN (SELECT x FROM b)",
        ]
        func list(_ values: [Int?]) -> String { "SELECT unnest(ARRAY[\(values.map { $0.map(String.init) ?? "NULL" }.joined(separator: ","))]::int[]) AS x" }
        for (inA, inB) in [(true, true), (true, false), (false, true), (false, false)] {
            let a = ExcludeSketch.left.filter { $0 != nil || inA }, b = ExcludeSketch.right.filter { $0 != nil || inB }
            for form in ExcludeSketch.allCases {
                let rows = try await answer("WITH a AS (\(list(a))), b AS (\(list(b))) SELECT coalesce(x, 99) FROM (\(queries[form]!)) t ORDER BY 1", chapter: "c09")
                let drawn = form.kept(a, b).map { [String(a[$0] ?? 99)] }
                #expect(rows == drawn, "\(form.rawValue) \(inA) \(inB)")
            }
        }
    }

    @Test func catalogDifferencesMatchTheServer() async throws {
        for (table, other, versions) in [("produtos", "produtos_v2", DiffSketch.old), ("produtos_v2", "produtos", DiffSketch.new)] {
            let rows = try await answer("SELECT id, nome FROM (SELECT * FROM \(table) EXCEPT SELECT * FROM \(other)) t ORDER BY id", chapter: "c09")
            #expect(rows == versions.map { [String($0.id), $0.name] })
            for version in versions {
                for shown in version.shown {
                    let parts = shown.split(separator: " ", maxSplits: 1).map(String.init)
                    let column = parts[0] == "bateria_h" ? "atributos->>'bateria_h'" : parts[0]
                    let value = try await answer("SELECT coalesce((\(column))::text, 'NULL') FROM \(table) WHERE id = \(version.id)", chapter: "c09")
                    #expect(value == [[parts[1]]], "\(table) \(version.id)")
                }
            }
        }
        for byName in [false, true] {
            let key = byName ? "nome" : "id"
            let rows = try await answer("SELECT coalesce(o.id, 0), coalesce(n.id, 0) FROM produtos o FULL JOIN produtos_v2 n ON n.\(key) = o.\(key) WHERE o IS DISTINCT FROM n ORDER BY coalesce(o.id, n.id), o.id NULLS LAST", chapter: "c09")
            let drawn = DiffSketch.pairs(byName: byName).map { [String($0.old?.id ?? 0), String($0.new?.id ?? 0)] }
            #expect(rows == drawn, "por \(key)")
        }
        let counts = DiffSketch.Method.allCases.map(DiffSketch.count)
        #expect(counts == [8, 8, 16, 10, 10])
    }
}
