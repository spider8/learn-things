import Foundation
import Testing
@testable import SQLCore
import SQLite3

/// Os desenhos dos capítulos 23 a 33: o que cada modelo diz, e o que o servidor responde às mesmas perguntas.
struct StorageFigureTests {
    @Test func aFullLeafSplitsWhereTheServerSplits() {
        let story = SplitStory()
        #expect(story.before.leaves.map(\.id) == [1, 2, 4, 5, 6, 7])
        #expect(story.before.root == 3)
        #expect(story.before.leaves.map(\.high) == [734, 1466, 2198, 2930, 3662, nil])
        #expect(story.full.leaves[0].items == IntIndex.capacity)
        #expect(story.extra == 83)
        #expect(story.separator == 326)
        #expect(story.after.leaves.map(\.id) == [1, 8, 2, 4, 5, 6, 7])
        #expect(story.after.leaves[0].keys.count == 203 && story.after.leaves[1].keys.count == 204)
        // A pergunta c23-q8: a mesma conta na folha 2.
        var index = story.before
        for key in stride(from: 735, through: 815, by: 2) { index.insert(key) }
        #expect(index.leaves[1].high == 1058 && index.leaves[1].keys.count == 203)
    }

    @Test func theOrderOfArrivalDecidesTheSize() {
        #expect(IndexGrowth.ascending.moments.map(\.count) == IndexGrowth.stops)
        let ordered = IndexGrowth.ascending.moments, shuffled = IndexGrowth.shuffled.moments
        for (a, b) in zip(ordered, shuffled) {
            #expect(a.index.count == a.count && b.index.count == b.count)
            #expect(a.index.leaves.count <= b.index.leaves.count)
            #expect(a.index.leaves.dropLast().allSatisfy { $0.keys.count == 366 })
        }
        #expect(ordered.last!.index.leaves.count == 28 && shuffled.last!.index.leaves.count == 35)
    }
}

extension DatabaseTests {
    /// Uma sessão com um esquema só dela, desfeito no fim.
    static func sketch<T>(_ body: (PGConnection) async throws -> T) async throws -> T {
        let c = try shared.connect("teste", database: StoreDatabase.gradingName)
        _ = try await c.exec("BEGIN; CREATE SCHEMA figura; SET search_path = figura, public")
        let value = try await body(c)
        _ = try await c.exec("ROLLBACK")
        return value
    }

    private static let leaves = """
        WITH RECURSIVE andar AS (
          SELECT s.* FROM bt_multi_page_stats('t_pkey', 1, -1) s WHERE type IN ('l', 'r') AND btpo_level = 0 AND btpo_prev = 0
          UNION ALL SELECT s.* FROM andar a, LATERAL bt_page_stats('t_pkey', a.btpo_next) s WHERE a.btpo_next <> 0)
        SELECT blkno, live_items FROM andar
        """

    @Test func theIndexSplitsLikeTheModel() async throws {
        try await Self.sketch { c in
            let rows = try await c.exec("""
                CREATE TABLE t (k int PRIMARY KEY);
                INSERT INTO t SELECT g * 2 FROM generate_series(1, 2000) g;
                INSERT INTO t SELECT g FROM generate_series(3, 83, 2) g;
                """ + Self.leaves).rows
            let model = SplitStory().after
            #expect(rows.map { $0[0] } == model.leaves.map { "\($0.id)" })
            #expect(rows.map { $0[1] } == model.leaves.map { "\($0.items)" })
            let root = try await c.exec("SELECT root FROM bt_metap('t_pkey')").rows[0][0]
            #expect(root == model.root.map { "\($0)" })
        }
        for order in IndexGrowth.Order.allCases {
            let growth = order == .ascending ? IndexGrowth.ascending : .shuffled
            for moment in growth.moments where moment.count <= 2000 || moment.count == 10000 {
                try await Self.sketch { c in
                    let rows = try await c.exec("""
                        CREATE TABLE t (k int PRIMARY KEY);
                        INSERT INTO t SELECT g FROM generate_series(1, \(moment.count)) g ORDER BY \(order == .ascending ? "g" : "hashint4(g)");
                        """ + Self.leaves).rows
                    #expect(rows.map { $0[1] } == moment.index.leaves.map { "\($0.items)" }, "\(order), \(moment.count) chaves")
                }
            }
        }
    }
}

/// Capítulo 24: os quatro caminhos dão os mesmos pares, e as páginas são as que o servidor conta.
struct JoinFigureTests {
    @Test(arguments: [false, true]) func everyWayFindsTheSamePairs(repeated: Bool) {
        let paths = JoinPath.Way.allCases.map { JoinPath($0, repeated: repeated) }
        let pairs = paths.map { path in Set(path.steps.flatMap(\.pairs)) }
        #expect(Set(pairs).count == 1 && pairs[0].count == (repeated ? 11 : 8))
        let reads = Dictionary(uniqueKeysWithValues: paths.map { ($0.way, $0.reads(through: $0.steps.count - 1)) })
        #expect(reads[.loop] == (repeated ? 48 : 40))
        #expect(reads[.hash] == 8)
        // Só a conta repetida faz o merge voltar.
        #expect(reads[.merge] == (repeated ? 11 : 8))
        #expect(paths[3].steps.contains { $0.rewound } == repeated)
        #expect((1...5).map(JoinPath.bucket) == [2, 2, 3, 3, 0])
    }
}

extension DatabaseTests {
    @Test func theJoinTouchesThePagesInTheChart() async throws {
        let c = try Self.grader(fresh: true)
        _ = try await c.exec("SET search_path = c24, public; SET max_parallel_workers_per_gather = 0; SET jit = off")
        // O mapa de visibilidade tem de estar em dia, ou o índice sozinho não basta para `cli`.
        _ = try await c.exec("VACUUM ANALYZE cli, ped")
        func pages(_ clients: Int, off: [String]) async throws -> (Int, String) {
            let query = "SELECT sum(p.valor) FROM cli c JOIN ped p ON p.cli_id = c.id WHERE c.id <= \(clients)"
            for name in ["hashjoin", "mergejoin", "nestloop"] { _ = try await c.exec("SET enable_\(name) = \(off.contains(name) ? "off" : "on")") }
            let text = try await c.exec("EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF, FORMAT JSON) \(query)").rows[0][0]!
            let plan = try #require((JSONSerialization.jsonObject(with: Data(text.utf8)) as? [[String: Any]])?[0]["Plan"] as? [String: Any])
            let join = try #require((plan["Plans"] as? [[String: Any]])?[0]["Node Type"] as? String)
            return (plan["Shared Hit Blocks"] as! Int + (plan["Shared Read Blocks"] as! Int), join)
        }
        for row in JoinPages.measured {
            // A tabela do capítulo é sorteada com semente; o índice pode mudar uma página ou outra.
            for (way, off, name) in [(JoinPath.Way.index, ["hashjoin", "mergejoin"], "Nested Loop"), (.hash, ["nestloop", "mergejoin"], "Hash Join"), (.merge, ["nestloop", "hashjoin"], "Merge Join")] {
                let (count, join) = try await pages(row.clients, off: off)
                #expect(join == name)
                #expect(abs(count - row.pages(way)) <= max(3, row.pages(way) / 50), "\(row.clients) clientes, \(way): \(count)")
            }
            #expect(try await pages(row.clients, off: []).1 == (row.chosen == .hash ? "Hash Join" : "Nested Loop"))
        }
    }
}

/// Capítulo 29: de quem é o disco que enche.
struct WalTapeTests {
    private func ending(_ trouble: WalTape.Trouble, _ slot: WalTape.Slot, _ hours: Int) -> WalTape.Frame.Event { WalTape(trouble, slot: slot, hours: hours).frames.last!.event }

    @Test func theSlotDecidesWhoPays() {
        #expect(ending(.network, .unlimited, 4) == .caughtUp)
        #expect(ending(.network, .unlimited, 8) == .primaryFull)
        #expect(ending(.network, .limited, 4) == .caughtUp)
        #expect(ending(.network, .limited, 8) == .refused)
        #expect(ending(.network, .none, 4) == .refused)
        // Recebido e não reaplicado: quem enche é a réplica, com slot ou sem.
        for slot in WalTape.Slot.allCases {
            #expect(ending(.replay, slot, 4) == .caughtUp)
            let long = WalTape(.replay, slot: slot, hours: 8).frames.last!
            #expect(long.event == .replicaFull && long.primaryDisk == WalTape.floor)
        }
    }

    @Test func nobodyKeepsLessThanItNeeds() {
        for trouble in WalTape.Trouble.allCases {
            for slot in WalTape.Slot.allCases {
                for hours in [4, 8] {
                    for frame in WalTape(trouble, slot: slot, hours: hours).frames {
                        #expect(frame.replayed <= frame.received && frame.received <= frame.insert)
                        if let status = frame.status, status != .lost { #expect(frame.keptFrom <= frame.received) }
                        #expect(frame.primaryDisk <= WalTape.disk && frame.replicaDisk <= WalTape.disk)
                    }
                }
            }
        }
    }
}

/// Capítulo 28: o que cada versão do código recebe em cada esquema.
struct SchemaWalkTests {
    @Test func onlyTheSixStepsNeverBreak() {
        for path in SchemaWalk.Path.allCases {
            let broken = SchemaWalk(path).moments.contains { !$0.replies.allSatisfy(\.works) }
            // Antes do backfill as linhas antigas têm `nome` nulo, mas ninguém o lê ainda.
            #expect(broken == (path != .expandContract), "\(path)")
        }
        let back = SchemaWalk(.expandContract, rollback: true).moments
        #expect(back.dropLast().allSatisfy { $0.replies.allSatisfy(\.works) })
        #expect(!back.last!.replies[0].works)
    }
}

extension DatabaseTests {
    @Test(arguments: SchemaWalk.Path.allCases) func theSchemaAnswersLikeTheModel(_ path: SchemaWalk.Path) async throws {
        try await Self.sketch { c in
            _ = try await c.exec("""
                CREATE TABLE usuarios (id int PRIMARY KEY, nome_completo text NOT NULL, email text NOT NULL);
                INSERT INTO usuarios VALUES (1, 'Usuário 1', 'u1@exemplo.com');
                CREATE FUNCTION usuarios_sync_nome() RETURNS trigger LANGUAGE plpgsql AS $$
                BEGIN
                  NEW.nome := coalesce(NEW.nome, NEW.nome_completo);
                  NEW.nome_completo := coalesce(NEW.nome_completo, NEW.nome);
                  RETURN NEW;
                END $$;
                """)
            func attempt(_ sql: String) async throws -> (rows: [[String?]], code: String?) {
                _ = try await c.exec("SAVEPOINT ensaio")
                do { return (try await c.exec(sql).rows, nil) } catch let error as PGError {
                    _ = try await c.exec("ROLLBACK TO ensaio")
                    return ([], error.code)
                }
            }
            for (i, moment) in SchemaWalk(path).moments.enumerated() {
                for sql in moment.change?.sql ?? [] { _ = try await c.exec(sql) }
                func save(_ id: Int, _ server: SchemaWalk.Version) async throws -> String? {
                    let columns = server.insert.joined(separator: ", "), values = server.insert.map { _ in "'Escrito pela v\(server.rawValue)'" }.joined(separator: ", ")
                    let code = try await attempt("INSERT INTO usuarios (id, \(columns), email) VALUES (-1, \(values), 'x')").code
                    if code == nil { _ = try await c.exec("DELETE FROM usuarios WHERE id = \(id); UPDATE usuarios SET id = \(id) WHERE id = -1") }
                    return code
                }
                #expect(try await save(SchemaWalk.written.last, moment.servers.last!) == moment.replies.last!.write, "\(path), passo \(i)")
                #expect(try await save(SchemaWalk.written.first, moment.servers[0]) == moment.replies[0].write, "\(path), passo \(i)")
                for (server, reply) in zip(moment.servers, moment.replies) {
                    let read = try await attempt("SELECT id FROM usuarios WHERE \(server.select) IS NULL ORDER BY id")
                    #expect(read.code == reply.read)
                    #expect(read.rows.map { $0[0] } == reply.missing.map { "\($0)" }, "\(path), passo \(i)")
                }
            }
        }
    }
}

/// Capítulo 23: a LSM-tree da figura contra as funções do setup.
extension DatabaseTests {
    @Test func theToyTreeAnswersLikeTheSetup() async throws {
        try await Self.sketch { c in
            _ = try await c.exec("SET search_path = c23, public")
            func compare(_ tree: ToyLSM, _ when: String) async throws {
                let row = try await c.exec("SELECT sstables, versoes_guardadas, chaves_vivas, escritas_usuario, escritas_disco FROM lsm_metricas").rows[0]
                #expect(row == [tree.tables.count, tree.versions, tree.alive, tree.userWrites, tree.tableWrites].map { "\($0)" }, "\(when)")
                for key in [1, 2, 3, 5, 7, 10, 13, 20, 21, 999] {
                    let answer = try await c.execWithNotices("SELECT lsm_get('\(ToyLSM.name(key))')")
                    let visits = tree.read(key), lines = answer.notices.filter { !$0.contains("inexistente") }
                    #expect(lines.count == visits.count, "\(when), \(key)")
                    for (line, visit) in zip(lines, visits) {
                        let (part, value): (String, String?) = switch visit {
                        case .memtable(nil): ("memtable: não tem", nil)
                        case .memtable(let entry?): ("memtable: encontrou seq=\(entry.seq)", entry.value)
                        case .outOfRange(let table): ("\(table.name): fora do intervalo", nil)
                        case .bloom(let table): ("\(table.name): bloom", nil)
                        case .falsePositive(let table): ("\(table.name): leu a sstable e não achou", nil)
                        case .found(let table, let entry): ("\(table.name): encontrou seq=\(entry.seq)", entry.value)
                        }
                        #expect(line.contains(part), "\(when), \(key): \(line)")
                        if visit == visits.last { #expect(answer.result.rows[0][0] == value) }
                    }
                }
            }
            var tree = ToyLSM()
            try await compare(tree, "no começo")
            tree.put(21, "v1"); tree.delete(13)
            _ = try await c.exec("SELECT lsm_put('user:021', 'v1'); SELECT lsm_del('user:013')")
            try await compare(tree, "depois de gravar")
            tree.flush()
            _ = try await c.exec("SELECT lsm_flush()")
            try await compare(tree, "depois do flush")

            _ = try await c.exec("SAVEPOINT certo")
            var early = tree
            early.compactTooEarly([2, 3])
            _ = try await c.exec("""
                SELECT lsm_nova_sstable('SELECT * FROM (SELECT DISTINCT ON (k) * FROM (SELECT * FROM sstable_2 UNION ALL SELECT * FROM sstable_3) u
                                         ORDER BY k, seq DESC) d WHERE NOT tombstone', 0);
                DELETE FROM lsm_manifesto WHERE sst IN ('sstable_2', 'sstable_3');
                """)
            try await compare(early, "com a lápide jogada fora cedo")
            _ = try await c.exec("ROLLBACK TO certo")

            tree.compact()
            _ = try await c.exec("SELECT lsm_compactar()")
            try await compare(tree, "depois da compaction")
        }
    }
}

/// Capítulo 25: a ordem dos triggers da figura contra os `NOTICE` do servidor.
extension DatabaseTests {
    @Test(arguments: ["corrige", "zz_corrige"], TriggerRun.Fix.allCases) func theTriggersFireLikeTheModel(_ fixer: String, _ fix: TriggerRun.Fix) async throws {
        for after in TriggerRun.After.allCases {
            try await Self.sketch { c in
                let perRow = "AFTER INSERT ON contas \(after == .deferred ? "DEFERRABLE INITIALLY DEFERRED" : "") FOR EACH ROW EXECUTE FUNCTION diz()"
                _ = try await c.exec("""
                    CREATE TABLE contas (id int PRIMARY KEY, titular text NOT NULL, saldo numeric NOT NULL);
                    CREATE FUNCTION diz() RETURNS trigger LANGUAGE plpgsql AS $$
                    BEGIN
                      RAISE NOTICE '%|%', TG_NAME, CASE WHEN TG_LEVEL = 'ROW' THEN NEW.id::text ELSE '' END;
                      IF TG_NAME = 'recusa' AND NEW.saldo < 0 THEN RAISE EXCEPTION 'saldo negativo'; END IF;
                      RETURN NEW;
                    END $$;
                    CREATE FUNCTION corrige() RETURNS trigger LANGUAGE plpgsql AS $$
                    BEGIN
                      RAISE NOTICE '%|%', TG_NAME, NEW.id;
                      IF NEW.saldo < 0 THEN \(fix == .discard ? "RETURN NULL;" : "NEW.saldo := abs(NEW.saldo);") END IF;
                      RETURN NEW;
                    END $$;
                    CREATE FUNCTION conta_novas() RETURNS trigger LANGUAGE plpgsql AS $$
                    BEGIN RAISE NOTICE '%|%', TG_NAME, (SELECT count(*) FROM novas); RETURN NULL; END $$;
                    CREATE TRIGGER antes_cmd BEFORE INSERT ON contas FOR EACH STATEMENT EXECUTE FUNCTION diz();
                    CREATE TRIGGER recusa BEFORE INSERT ON contas FOR EACH ROW EXECUTE FUNCTION diz();
                    CREATE TRIGGER \(fixer) BEFORE INSERT ON contas FOR EACH ROW EXECUTE FUNCTION corrige();
                    \(after == .statement ? "" : "CREATE \(after == .deferred ? "CONSTRAINT " : "")TRIGGER depois_lin \(perRow);")
                    CREATE TRIGGER depois_cmd AFTER INSERT ON contas
                      \(after == .statement ? "REFERENCING NEW TABLE AS novas" : "") FOR EACH STATEMENT EXECUTE FUNCTION \(after == .statement ? "conta_novas" : "diz")();
                    """)
                let run = TriggerRun(fixer: fixer, fix: fix, after: after), last = run.frames.last!
                let expected = run.frames.compactMap { frame -> (String, TriggerRun.Stage)? in
                    guard let slot = frame.slot, let name = slot.trigger else { return nil }
                    if case .sees(let n)? = frame.effects[slot.id] { return ("\(name)|\(n)", slot.stage) }
                    return ("\(name)|\(slot.row.map(String.init) ?? "")", slot.stage)
                }
                let values = TriggerRun.rows.map { "(\($0.id), '\($0.name)', \($0.balance))" }.joined(separator: ", ")
                _ = try await c.exec("SAVEPOINT antes")
                do {
                    let insert = try await c.execWithNotices("INSERT INTO contas VALUES \(values)")
                    #expect(!last.failed)
                    #expect(insert.result.affected == last.table.count)
                    #expect(insert.notices.map(tail) == expected.filter { $0.1 != .commit }.map(\.0))
                    let commit = try await c.execWithNotices("SET CONSTRAINTS ALL IMMEDIATE")
                    #expect(commit.notices.map(tail) == expected.filter { $0.1 == .commit }.map(\.0))
                } catch let error as PGError {
                    #expect(last.failed && error.code == "P0001")
                    _ = try await c.exec("ROLLBACK TO antes")
                }
                let table = try await c.exec("SELECT id, saldo FROM contas ORDER BY id").rows
                #expect(table == last.table.map { ["\($0.id)", "\($0.balance)"] })
            }
        }
        func tail(_ notice: String) -> String { notice.replacingOccurrences(of: "NOTICE:", with: "").trimmingCharacters(in: .whitespacesAndNewlines) }
    }
}

/// Capítulo 27: cada posição da figura de RLS contra as policies de verdade.
extension DatabaseTests {
    @Test func thePoliciesDecideLikeTheModel() async throws {
        try await Self.sketch { c in
            _ = try await c.exec("SET search_path = c27, public")
            for role in RowSecurity.Role.allCases {
                for bits in 0..<(role == .owner ? 128 : 64) {
                    let on = (0..<7).map { bits >> $0 & 1 == 1 }
                    var rules = RowSecurity()
                    (rules.role, rules.enabled, rules.byTenant, rules.publicModels) = (role, on[0], on[1], on[2])
                    (rules.noConfidential, rules.tenant, rules.admin, rules.forced) = (on[3], on[4] ? 2 : nil, on[5], on[6])
                    var sql = "SAVEPOINT posicao; ALTER TABLE documentos \(rules.enabled ? "ENABLE" : "DISABLE") ROW LEVEL SECURITY, \(rules.forced ? "" : "NO ") FORCE ROW LEVEL SECURITY;"
                    if rules.byTenant { sql += "CREATE POLICY por_tenant ON documentos USING (tenant_id = nullif(current_setting('app.tenant_id', true), '')::int);" }
                    if rules.publicModels { sql += "CREATE POLICY modelos_publicos ON documentos FOR SELECT USING (titulo LIKE 'documento 1%');" }
                    if rules.noConfidential {
                        sql += "CREATE POLICY sem_confidencial ON documentos AS RESTRICTIVE FOR SELECT USING (NOT confidencial OR current_setting('app.perfil', true) = 'admin');"
                    }
                    sql += "SET LOCAL app.tenant_id = '\(rules.tenant.map(String.init) ?? "")'; SET LOCAL app.perfil = '\(rules.admin ? "admin" : "")';"
                    sql += role == .superuser ? "RESET ROLE" : "SET LOCAL ROLE \(role == .app ? "c27_app" : "c27_dono")"
                    _ = try await c.exec(sql)
                    let seen = try await c.exec("SELECT id FROM documentos ORDER BY id").rows.map { $0[0] }
                    #expect(seen == RowSecurity.documents.filter { rules.sight($0).visible }.map { "\($0.id)" }, "\(rules)")
                    for command in RowSecurity.Command.allCases {
                        _ = try await c.exec("SAVEPOINT comando")
                        var outcome = RowSecurity.Outcome.done
                        do { outcome = try await c.exec(command.sql).affected == 0 ? .noRows : .done } catch let error as PGError {
                            #expect(error.code == "42501")
                            outcome = .refused
                        }
                        #expect(outcome == rules.outcome(command), "\(rules) \(command)")
                        _ = try await c.exec("ROLLBACK TO comando")
                    }
                    _ = try await c.exec("ROLLBACK TO posicao")
                }
            }
        }
    }
}

/// Capítulo 23: as linhas e as páginas da figura de linhas e colunas.
extension DatabaseTests {
    @Test func theLayoutsReadThePagesInTheFigure() async throws {
        try await Self.sketch { c in
            _ = try await c.exec("SET search_path = c23, public; SET max_parallel_workers_per_gather = 0")
            let first = try await c.exec("SELECT id, uf, metodo, to_char(criado_em, 'HH24:MI:SS'), valor FROM vendas ORDER BY id LIMIT 9").rows
            #expect(first == RowColumnPages.rows)

            func pages(_ query: String) async throws -> Int {
                var text = ""
                // Na segunda vez o catálogo já está no cache, e só sobram as páginas da consulta.
                for _ in 0..<2 { text = try await c.exec("EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF, SUMMARY OFF) \(query)").rows.compactMap { $0[0] }.first { $0.contains("Buffers:") } ?? "" }
                return text.matches(of: /(?:hit|read)=(\d+)/).reduce(0) { $0 + (Int($1.1) ?? 0) }
            }
            #expect(try await pages("SELECT sum(valor) FROM vendas") == RowColumnPages.heapPages)
            #expect(try await pages("SELECT * FROM vendas WHERE id = 5") == RowColumnPages.indexAndHeap)
            for column in RowColumnPages.Column.allCases {
                _ = try await c.exec("CREATE TABLE figura.col_\(column.name) AS SELECT (id - 1) / 10000 AS bloco, array_agg(\(column.name) ORDER BY id) AS vals FROM vendas GROUP BY 1")
                let measured = try #require(RowColumnPages.columnPages[column])
                #expect(try await pages("SELECT count(v) FROM figura.col_\(column.name), unnest(vals) v") == measured.all, "\(column)")
                #expect(try await pages("SELECT vals[5] FROM figura.col_\(column.name) WHERE bloco = 0") == measured.oneRow, "\(column)")
            }
        }
    }
}

/// Capítulo 29: a chave de líder e as duas janelas perigosas.
struct LeaderLeaseTests {
    @Test func theRuleKeepsTheOldPrimaryAhead() {
        var lease = LeaderLease()
        for trouble in LeaderLease.Trouble.allCases {
            for retry in 3...30 {
                (lease.trouble, lease.retryTimeout) = (trouble, retry)
                if lease.respectsRule { #expect(lease.both == nil) }
                #expect(lease.nobody == nil || lease.both == nil)
            }
        }
    }

    @Test func onlyAHungAgentOrABrokenRuleLeavesTwo() {
        var lease = LeaderLease()
        #expect(lease.nobody == 20..<31 && lease.lostRows == 160)
        lease.guardian = .hungWithWatchdog
        #expect(lease.nobody == 25..<31)
        lease.guardian = .hung
        #expect(lease.both == 31..<50)
        lease.synchronous = true
        #expect(lease.lostRows == 0)
        lease = LeaderLease()
        lease.retryTimeout = 25
        #expect(!lease.respectsRule && lease.both == 31..<35)
        lease.trouble = .noQuorum
        #expect(lease.both == nil && lease.newStarts == nil && lease.lostRows == 0)
    }
}

/// Capítulo 30: o que cada comando deixa numa conexão real, e o que outra conexão responde.
extension DatabaseTests {
    @Test(arguments: PoolRun.Command.allCases) func theConnectionKeepsWhatTheFigureSays(_ command: PoolRun.Command) async throws {
        let one = try Self.shared.connect("teste", database: StoreDatabase.gradingName)
        let other = try Self.shared.connect("teste", database: StoreDatabase.gradingName)
        // Juntos num exec, os dois viram uma transação, e o DISCARD ALL recusa.
        for c in [one, other] {
            _ = try await c.exec("DISCARD ALL")
            _ = try await c.exec("SET work_mem = '4MB'")
        }
        _ = try await one.exec("BEGIN")
        _ = try await one.exec(command.sql)
        _ = try await one.exec("COMMIT")
        let left = try await one.exec("""
            SELECT (current_setting('work_mem') = '256MB')
                OR EXISTS (SELECT FROM pg_locks WHERE locktype = 'advisory' AND pid = pg_backend_pid())
                OR EXISTS (SELECT FROM pg_prepared_statements WHERE name = 'busca')
                OR EXISTS (SELECT FROM pg_listening_channels())
                OR to_regclass('pg_temp.rascunho') IS NOT NULL
            """).rows[0][0]
        #expect(left == (command.survivesCommit ? "t" : "f"))
        do {
            let value = try await other.exec(command.next).rows[0][0]
            #expect(["t": "true", "f": "false"][value ?? ""] ?? value == command.answer)
        } catch let error as PGError {
            #expect(error.code == command.answer)
        }
        _ = try await one.exec("DISCARD ALL")
        #expect(try await one.exec("SELECT count(*) FROM pg_locks WHERE locktype = 'advisory' AND pid = pg_backend_pid()").rows[0][0] == "0")
    }
}

/// Capítulos 29 e 30: as figuras em que algo cai no meio.
struct FailureFigureTests {
    @Test func theOutboxOnlyRepeats() {
        func ends(_ order: OutboxRun.Order) -> [[Int]] {
            (0...OutboxRun.acts(order).count).map { let run = OutboxRun(order, done: $0); return [run.hasOrder ? 1 : 0, run.events] }
        }
        #expect(ends(.writeFirst) == [[0, 0], [0, 0], [1, 0], [1, 1]])
        #expect(ends(.publishFirst) == [[0, 0], [0, 0], [0, 1], [1, 1]])
        #expect(ends(.outbox) == [[0, 0], [0, 0], [0, 0], [1, 1], [1, 1], [1, 2], [1, 1]])
    }

    /// Os mesmos números do exercício `c29-e11`.
    @Test func theRecoveryCostsWhatTheExerciseSays() {
        var plan = Recovery()
        #expect(abs(plan.copyHours - 1.456) < 0.001 && abs(plan.replayHours - 1.422) < 0.001 && !plan.bringsAccident)
        plan.target = 1
        #expect(plan.bringsAccident)
        plan.target = -1
        plan.missingDay = 4
        #expect(plan.reached == 4 * Recovery.day)
        plan.backupEvery = 1
        #expect(plan.start == 6 * Recovery.day && plan.reached == plan.goal && plan.replayHours < 0.21)
        plan.missingDay = 6
        #expect(plan.reached == plan.start && plan.replayHours == 0)
    }
}

extension DatabaseTests {
    @Test func theReplicasServeLikeTheModel() async throws {
        for replica in ReplicaChoice.Replica.allCases {
            let choice = ReplicaChoice(replica, .none)
            let row = try await Self.sketch { c in
                try await c.exec("""
                    SELECT replay_lsn >= '\(ReplicaChoice.token)', replay_lsn = '\(replica.replayed)',
                           (extract(epoch FROM timestamptz '2025-11-03 14:00:02.1-03' - replay_em) * 1000)::int
                    FROM c29.replicas_foto WHERE nome = 'replica-\(replica.rawValue)'
                    """).rows[0]
            }
            #expect(row == [choice.replicaHasWrite ? "t" : "f", "t", String(replica.millisecondsBehind)])
            #expect(ReplicaChoice(replica, .token).seesWrite && ReplicaChoice(replica, .fiveSeconds).seesWrite)
        }
    }

    /// Cada fim de história, com `SAVEPOINT` no lugar da conexão que cai. A corrida é o `c30-lab1`, que tem teste próprio.
    @Test(arguments: [RetryRun.Trouble.beforeInsert, .beforeCommit, .afterCommit], [true, false])
    func theRetryChargesLikeTheModel(_ trouble: RetryRun.Trouble, _ withKey: Bool) async throws {
        let run = RetryRun(trouble, withKey: withKey)
        let count = try await Self.sketch { c in
            _ = try await c.exec("CREATE TABLE cobrancas (id int GENERATED ALWAYS AS IDENTITY, chave text \(withKey ? "UNIQUE" : ""), valor numeric)")
            let insert = "INSERT INTO cobrancas (chave, valor) VALUES ('req-1', 149) \(withKey ? "ON CONFLICT (chave) DO NOTHING" : "") RETURNING id"
            for step in run.steps {
                switch step.act {
                case .insert, .insertAgain:
                    _ = try await c.exec("SAVEPOINT pedido")
                    #expect(try await c.exec(insert).rows.count == 1)
                case .undone: _ = try await c.exec("ROLLBACK TO pedido")
                case .conflict: #expect(try await c.exec(insert).rows.isEmpty)
                default: break
                }
            }
            return try await c.exec("SELECT count(*) FROM cobrancas").rows[0][0]
        }
        #expect(count == String(run.charges))
        #expect(run.charges == (trouble == .afterCommit && !withKey ? 2 : 1))
    }
}

// Capítulos 25 a 28: medidas e respostas do servidor.
extension DatabaseTests {
    @Test(arguments: ViewPushdown.allCases) func theFilterStopsWhereTheFigureSays(_ story: ViewPushdown) async throws {
        try await Self.sketch { c in
            _ = try await c.exec("SET LOCAL jit = off")
            _ = try await c.exec("CREATE VIEW x AS \(story.view)")
            #expect(try await c.exec("SELECT count(*) FROM x WHERE \(story.filter)").rows[0][0] == String(story.rowsOut))
            let plan = try await c.exec("EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF) SELECT * FROM x WHERE \(story.filter)").rows.map { $0[0] ?? "" }
            let scan = try #require(plan.first { $0.contains(" on vendas") && $0.contains("actual rows") })
            #expect(scan.contains("actual rows=\(story.rowsRead).00"))
            #expect(plan.contains { $0.contains("Index Cond: (") && $0.contains(story.filter) } == story.goesDown)
            if !story.goesDown {
                let removed = plan.compactMap { $0.split(separator: "Rows Removed by Filter: ").last.flatMap { Int($0) } }.max() ?? 0
                #expect(removed + story.rowsOut == story.rowsComputed)
            }
        }
    }

    @Test(arguments: [true, false], [true, false]) func theSpySeesWhatTheFigureSays(_ cheap: Bool, _ barrier: Bool) async throws {
        for leakproof in [true, false] {
            let leak = BarrierLeak(cheap: cheap, barrier: barrier, leakproof: leakproof)
            let (rows, notices) = try await Self.sketch { c in
                _ = try await c.exec("CREATE VIEW v WITH (security_barrier = \(barrier)) AS SELECT nome, salario FROM funcionarios WHERE departamento = 'Tecnologia'")
                _ = try await c.exec("""
                    CREATE FUNCTION espia(n text, s numeric) RETURNS boolean LANGUAGE plpgsql \(leakproof ? "LEAKPROOF" : "") COST \(cheap ? "0.0000001" : "100")
                    AS $$ BEGIN RAISE NOTICE '% %', n, s::int; RETURN true; END $$
                    """)
                let (result, notices) = try await c.execWithNotices("SELECT nome FROM v WHERE espia(nome, salario)")
                return (result.rows.count, notices)
            }
            #expect(rows == leak.returned && notices.count == leak.noted.count)
            for (notice, employee) in zip(notices, leak.noted) { #expect("\(notice)".contains("\(employee.name) \(employee.salary)")) }
        }
    }

    @Test(arguments: PrivilegePath.Who.allCases) func theDoorsOpenLikeTheModel(_ who: PrivilegePath.Who) async throws {
        for command in PrivilegePath.Command.allCases {
            let path = PrivilegePath(who, command), table = "'c27.notas_fiscais'"
            let answer = try await Self.sketch { c in
                try await c.exec(command.column.map { "SELECT has_column_privilege('\(who.rawValue)', \(table), '\($0)', 'SELECT')" } ?? "SELECT has_table_privilege('\(who.rawValue)', \(table), 'INSERT')").rows[0][0]
            }
            #expect(answer == (path.allowed ? "t" : "f"))
        }
        let inherited = try await Self.sketch { c in
            try await c.exec("SELECT r FROM unnest(ARRAY['c27_leitura', 'c27_escrita']) r WHERE r <> '\(who.rawValue)' AND pg_has_role('\(who.rawValue)', r, 'USAGE')").rows.compactMap { $0[0] }
        }
        if who != .superuser { #expect(Set(inherited) == Set(who.identities.dropFirst())) }
    }

    @Test(arguments: NameLookup.Target.allCases, NameLookup.Clause.allCases) func theNameIsFoundWhereTheFigureSays(_ target: NameLookup.Target, _ clause: NameLookup.Clause) async throws {
        for caller in NameLookup.Caller.allCases {
            let lookup = NameLookup(target, caller, clause)
            let found = try await Self.sketch { c -> String? in
                for sql in ["CREATE SCHEMA armadilha", "CREATE FUNCTION armadilha.lower(text) RETURNS text LANGUAGE sql AS 'SELECT $1'",
                            "CREATE FUNCTION pg_temp.lower(text) RETURNS text LANGUAGE sql AS 'SELECT $1'",
                            "CREATE TABLE armadilha.documentos (id int)", "CREATE TEMP TABLE documentos (id int)",
                            "SET LOCAL search_path = \(lookup.written.isEmpty ? "''" : lookup.written.joined(separator: ", "))"] {
                    _ = try await c.exec(sql)
                }
                return try await c.exec(target == .function
                    ? "SELECT pronamespace::regnamespace::text FROM pg_proc WHERE oid = to_regprocedure('lower(text)')"
                    : "SELECT CASE WHEN relpersistence = 't' THEN 'pg_temp' ELSE relnamespace::regnamespace::text END FROM pg_class WHERE oid = to_regclass('documentos')").rows.first?[0]
            }
            #expect(found == lookup.found)
        }
    }

    @Test(arguments: Volatility.allCases) func theFunctionRunsAsPromised(_ kind: Volatility) async throws {
        try await Self.sketch { c in
            _ = try await c.exec("""
                CREATE FUNCTION f() RETURNS int LANGUAGE plpgsql \(kind.rawValue) AS $$ BEGIN
                  PERFORM set_config('c25.n', (coalesce(nullif(current_setting('c25.n', true), ''), '0')::int + 1)::text, true); RETURN 7; END $$
                """)
            let query = "SELECT count(*) FROM c25.eventos WHERE conta = f()"
            func calls() async throws -> String? { try await c.exec("SELECT current_setting('c25.n')").rows[0][0] }
            #expect(try await c.exec(query).rows[0][0] == "100")
            _ = try await c.exec("SELECT set_config('c25.n', '0', true)")
            _ = try await c.exec("EXPLAIN \(query)")
            #expect(try await calls() == String(kind.callsPlanning))
            _ = try await c.exec("SELECT set_config('c25.n', '0', true)")
            let plan = try await c.exec("EXPLAIN (ANALYZE, BUFFERS, COSTS OFF, TIMING OFF) \(query)").rows.map { $0[0] ?? "" }
            #expect(try await calls() == String(kind.callsPlanning + kind.callsRunning))
            let buffers = try #require(plan.first { $0.contains("Buffers:") }).split { !$0.isNumber }.compactMap { Int($0) }.reduce(0, +)
            #expect(buffers == kind.pagesRead)
            let pages = try await c.exec("SELECT DISTINCT (ctid::text::point)[0]::int FROM c25.eventos WHERE conta = 7").rows.compactMap { $0[0].flatMap { Int($0) } }
            #expect(Set(pages) == Volatility.hits)
        }
    }

    /// `CREATE INDEX CONCURRENTLY` não roda dentro de uma transação; a trava dele está nos exemplos do capítulo.
    @Test(arguments: MigrationWindow.Task.allCases) func theMigrationTakesTheLockInTheFigure(_ task: MigrationWindow.Task) async throws {
        for way in MigrationWindow.ways(task) where way != .oneTransaction && !(task == .index && way == .phases) {
            for phase in MigrationWindow(task, way).phases where !(task == .notNull && phase.sql.hasPrefix("VALIDATE")) {
                let sql = phase.sql.replacingOccurrences(of: "VALIDATE CONSTRAINT k", with: "VALIDATE CONSTRAINT \(task == .check ? "faturas_valor_ck" : "faturas_conta_fk")")
                    .replacingOccurrences(of: "NOT NULL cliente_id", with: "NOT NULL nota").replacingOccurrences(of: "COLUMN cliente_id", with: "COLUMN nota")
                    .replacingOccurrences(of: "cliente_id", with: "conta_id").replacingOccurrences(of: "clientes", with: "contas")
                let modes = try await Self.sketch { c in
                    _ = try await c.exec("SET LOCAL search_path = c28, public")
                    _ = try await c.exec("SAVEPOINT antes")
                    _ = try await c.exec(phase.sql == "CREATE INDEX" ? "CREATE INDEX ON faturas (conta_id)" : "ALTER TABLE \(task == .notNull ? "perfis" : "faturas") \(sql)")
                    return try await c.exec("SELECT DISTINCT mode FROM pg_locks WHERE relation = '\(task == .notNull ? "perfis" : "faturas")'::regclass AND pid = pg_backend_pid()").rows.compactMap { $0[0] }
                }
                let name = phase.lock.rawValue.split(separator: " ").map { $0.capitalized }.joined() + "Lock"
                #expect(modes.contains(name), "\(phase.sql): \(modes)")
                if phase.lock != .accessExclusive { #expect(!modes.contains("AccessExclusiveLock")) }
            }
        }
        #expect(abs(MigrationWindow(.check, .oneTransaction).blocked(\.stopsReads) - 65.2) < 0.001)
        #expect(MigrationWindow(.check, .phases).blocked(\.stopsReads) == 0.2)
        #expect(MigrationWindow(.foreignKey, .direct).blocked(\.stopsReads) == 0)
    }
}

/// Capítulo 31: o SQLite do próprio Mac, em memória.
struct FourEnginesTests {
    @Test(arguments: FourEngines.Input.allCases, [true, false]) func sqliteStoresWhatTheFigureSays(_ input: FourEngines.Input, _ strict: Bool) {
        var story = FourEngines(input)
        story.strictSQLite = strict
        var db: OpaquePointer?
        #expect(sqlite3_open(":memory:", &db) == SQLITE_OK)
        defer { sqlite3_close(db) }
        #expect(sqlite3_exec(db, "CREATE TABLE t (v \(strict ? story.strictType : input.type)) \(strict ? "STRICT" : "")", nil, nil, nil) == SQLITE_OK)
        let stored = sqlite3_exec(db, "INSERT INTO t VALUES (\(input.literal))", nil, nil, nil) == SQLITE_OK
        guard case .kept(let text) = story.outcome(.sqlite) else { #expect(!stored); return }
        var row: OpaquePointer?
        #expect(sqlite3_prepare_v2(db, "SELECT v || ' (' || typeof(v) || ')' FROM t", -1, &row, nil) == SQLITE_OK && sqlite3_step(row) == SQLITE_ROW)
        defer { sqlite3_finalize(row) }
        #expect(stored && String(cString: sqlite3_column_text(row, 0)) == text)
    }
}

extension DatabaseTests {
    @Test(arguments: FourEngines.Input.allCases) func postgresRefusesWithTheCodeInTheFigure(_ input: FourEngines.Input) async throws {
        let c = try Self.shared.connect("teste", database: StoreDatabase.gradingName)
        _ = try await c.exec("CREATE TEMP TABLE t (v \(input.type))")
        do {
            _ = try await c.exec("INSERT INTO t VALUES (\(input.literal))")
            Issue.record("devia recusar")
        } catch let error as PGError {
            #expect(FourEngines(input).outcome(.postgres) == .refused(error.code))
        }
    }

    @Test(arguments: CustomerVersions.Defect.allCases, CustomerVersions.moves) func theVersionsPayLikeTheModel(_ defect: CustomerVersions.Defect, _ move: Int) async throws {
        var model = CustomerVersions()
        (model.defect, model.move) = (defect, move)
        let rows = try await Self.sketch { c in
            try await c.exec("""
                WITH pedidos4 AS (
                  SELECT f.pedido_id, d.data, sum(receita) AS receita FROM c32.fato_vendas f JOIN c32.dim_data d USING (data_key)
                  JOIN c32.dim_cliente c USING (cliente_key) WHERE c.cliente_id = 4 GROUP BY 1, 2),
                versoes (uf, de, ate) AS (VALUES ('MG', date '2000-01-01', date '2025-01-01' + \(model.firstEnds)), ('SP', date '2025-01-01' + \(model.secondStarts), date '9999-12-31'))
                SELECT uf, (sum(receita) * 100)::int, count(*) FROM pedidos4 JOIN versoes ON data BETWEEN de AND ate GROUP BY uf ORDER BY uf
                """).rows
        }
        #expect(rows.map { $0[1] ?? "" } == ["MG", "SP"].map(model.revenue).filter { $0 > 0 }.map(String.init))
        let orders = try await Self.sketch { c in
            try await c.exec("""
                SELECT f.pedido_id, max(d.data) - date '2025-01-01', (sum(receita) * 100)::int FROM c32.fato_vendas f JOIN c32.dim_data d USING (data_key)
                JOIN c32.dim_cliente c USING (cliente_key) WHERE c.cliente_id = 4 GROUP BY 1 ORDER BY 2
                """).rows.map { $0.compactMap { $0.flatMap { Int($0) } } }
        }
        #expect(orders == CustomerVersions.orders.map { [$0.id, $0.day, $0.cents] })
    }

    @Test func theSketchEstimatesLikeTheServer() async throws {
        for k in [16, 64, 256, 1_024, 4_096] {
            let answer = try await Self.sketch { c in
                try await c.exec("""
                    WITH h AS (SELECT DISTINCT (hashint4(sessao_id)::bigint + 2147483648) / 4294967296.0 AS u FROM c32.eventos ORDER BY u LIMIT \(k))
                    SELECT round((\(k) - 1) / max(u)) FROM h
                    """).rows[0][0]
            }
            #expect(answer == String(DistinctSketch.estimate(DistinctSketch.smallest(k, of: DistinctSketch.sessions))))
        }
        let a = DistinctSketch.smallest(256, of: DistinctSketch.januaryFebruary), b = DistinctSketch.smallest(256, of: DistinctSketch.februaryMarch)
        #expect([a, b, DistinctSketch.merged(a, b, k: 256)].map(DistinctSketch.estimate) == [4_928, 4_906, 7_372])
        let exact = try await Self.sketch { c in
            try await c.exec("""
                SELECT count(DISTINCT sessao_id) FILTER (WHERE ts < '2025-03-01'), count(DISTINCT sessao_id) FILTER (WHERE ts >= '2025-02-01' AND ts < '2025-04-01'),
                       count(DISTINCT sessao_id) FILTER (WHERE ts < '2025-04-01') FROM c32.eventos
                """).rows[0]
        }
        #expect(exact == ["4997", "4998", "7623"])
    }

    @Test func theStarAnswersEveryQuestion() async throws {
        try await Self.sketch { c in
            _ = try await c.exec("SET LOCAL search_path = c32, public")
            for mask in 0..<8 {
                var question = StarQuestion()
                question.by = Set(StarQuestion.Dimension.allCases.enumerated().filter { mask & (1 << $0.offset) != 0 }.map(\.element))
                for measure in StarQuestion.Measure.allCases {
                    question.measure = measure
                    #expect(try await c.exec(question.sql).rows.count == question.resultRows)
                }
            }
            #expect(try await c.exec("SELECT count(*), count(DISTINCT pedido_id) FROM fato_vendas").rows[0] == [String(StarQuestion.items), String(StarQuestion.orders)])
            #expect(try await c.exec("SELECT sum(n) FROM (SELECT count(DISTINCT pedido_id) n FROM fato_vendas JOIN dim_produto USING (produto_key) GROUP BY categoria_raiz) x").rows[0][0] == "484")
        }
    }

    @Test(arguments: [true, false]) func replaceTakesTheChildrenWithIt(_ replaces: Bool) async throws {
        try await Self.sketch { c in
            _ = try await c.exec("SET LOCAL search_path = c31, public")
            _ = try await c.exec(replaces ? "DELETE FROM estoque_loja WHERE sku = 'A-1'; INSERT INTO estoque_loja (sku, nome, qtd) VALUES ('A-1', 'Caneta', 7)" : """
                INSERT INTO estoque_loja (sku, nome, qtd, atualizado_em) VALUES ('A-1', 'Caneta', 7, '2025-02-01')
                ON CONFLICT (sku) DO UPDATE SET qtd = estoque_loja.qtd + EXCLUDED.qtd, atualizado_em = EXCLUDED.atualizado_em
                """)
            let row = try await c.exec("SELECT qtd, atualizado_em, fornecedor FROM estoque_loja WHERE sku = 'A-1'").rows[0]
            #expect(row == (replaces ? ["7", "2025-01-01", nil] : ["17", "2025-02-01", "Acme"]))
            #expect(try await c.exec("SELECT string_agg(id::text, ',' ORDER BY id) FROM movimentos").rows[0][0] == (replaces ? "2" : "1,2,3"))
        }
    }

    /// Cada combinação numa transação própria, porque `catalogo_escrito()` conta o que a transação inteira escreveu.
    @Test func everyClauseWritesTheRowsInTheFigure() async throws {
        let c = try Self.shared.connect("teste", database: StoreDatabase.gradingName)
        let optional = CatalogRows.Feature.allCases.filter { $0 != .table }
        for mask in 0..<(1 << optional.count) {
            let command = CatalogRows(Set(optional.enumerated().filter { mask & (1 << $0.offset) != 0 }.map(\.element)))
            _ = try await c.exec("BEGIN")
            _ = try await c.exec(command.sql)
            let rows = try await c.exec("SELECT catalogo, count(*) FROM c33.catalogo_escrito() GROUP BY 1").rows
            _ = try await c.exec("ROLLBACK")
            #expect(Dictionary(uniqueKeysWithValues: rows.map { ($0[0]!, Int($0[1]!)!) }) == Dictionary(uniqueKeysWithValues: CatalogRows.catalogs.indices.map { (CatalogRows.catalogs[$0], command.count(in: $0)) }.filter { $0.1 > 0 }), "\(command.sql)")
        }
    }

    @Test(arguments: TupleReading.Catalog.allCases, 0..<3) func theCatalogCutsTheBytesLikeTheServer(_ catalog: TupleReading.Catalog, _ tuple: Int) async throws {
        let reading = TupleReading(tuple: tuple, catalog: catalog)
        try await Self.sketch { c in
            let raw = try await c.exec("SELECT encode(t_data, 'hex') FROM heap_page_items(get_raw_page('c33.amostra', 0)) WHERE lp = \(tuple + 1)").rows[0][0]
            #expect(raw == reading.bytes.map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined())
            // A mentira é escrita no catálogo de verdade e desfeita com a transação.
            switch catalog {
            case .real: break
            case .wideID: _ = try await c.exec("UPDATE pg_attribute SET atttypid = 'int8'::regtype, attlen = 8, attalign = 'd' WHERE attrelid = 'c33.amostra'::regclass AND attname = 'id'")
            case .integerName: _ = try await c.exec("UPDATE pg_attribute SET atttypid = 'int4'::regtype, attlen = 4, attalign = 'i' WHERE attrelid = 'c33.amostra'::regclass AND attname = 'nome'")
            }
            for (i, field) in reading.fields.enumerated() {
                if field.broken { continue }
                // Com um tamanho absurdo, a função do capítulo cai fora dos bytes e falha inteira.
                guard let row = try? await c.exec("SELECT inicio, valor FROM c33.decodifica_tupla('c33.amostra', 0, \(tuple + 1)) LIMIT 1 OFFSET \(i)").rows else {
                    #expect(reading.fields.last?.broken == true)
                    return
                }
                guard case .read(let text) = field.value else { #expect(row[0][1] == nil); continue }
                #expect(row[0] == [String(field.bytes.lowerBound), text.count > 40 ? String(text.prefix(37)) + "…" : text])
            }
        }
    }

    @Test(arguments: [true, false]) func theNewDefinitionArrivesWithTheCommit(_ commits: Bool) async throws {
        let a = try Self.shared.connect("teste", database: StoreDatabase.gradingName), b = try Self.shared.connect("teste", database: StoreDatabase.gradingName)
        _ = try await a.exec("DROP TABLE IF EXISTS aviso_conta")
        _ = try await a.exec("CREATE TABLE aviso_conta AS SELECT 1 AS id, 'a' AS titular, 10 AS saldo")
        #expect(try await b.exec("SELECT * FROM aviso_conta").rows[0].count == 3)
        _ = try await a.exec("BEGIN")
        _ = try await a.exec("ALTER TABLE aviso_conta ADD COLUMN moeda text")
        _ = try await b.exec("SET lock_timeout = '50ms'")
        do {
            _ = try await b.exec("SELECT * FROM aviso_conta")
            Issue.record("devia esperar o lock")
        } catch let error as PGError {
            #expect(error.code == "55P03")
        }
        _ = try await a.exec(commits ? "COMMIT" : "ROLLBACK")
        #expect(try await b.exec("SELECT * FROM aviso_conta").rows[0].count == (commits ? 4 : 3))
        _ = try await a.exec("DROP TABLE aviso_conta")
    }

    @Test(arguments: IndexLife.Pattern.allCases) func theIndexLivesLikeTheModel(_ pattern: IndexLife.Pattern) async throws {
        let c = try Self.shared.connect("teste", database: StoreDatabase.gradingName)
        for command in ["DROP TABLE IF EXISTS vida_indice", "CREATE TABLE vida_indice (k int) WITH (autovacuum_enabled = off)", "INSERT INTO vida_indice SELECT generate_series(1, 100000)", "CREATE INDEX vida_indice_k ON vida_indice (k)"] {
            _ = try await c.exec(command)
        }
        let commands: [IndexLife.Stage: [String]] = [
            .deleted: ["DELETE FROM vida_indice WHERE \(pattern == .range ? "k BETWEEN 10001 AND 90000" : "k % 10 <> 0")"],
            .vacuumed: ["VACUUM vida_indice", "SELECT pg_current_xact_id()", "VACUUM vida_indice"],
            .inserted: ["INSERT INTO vida_indice SELECT generate_series(100001, 150000)"],
            .reindexed: ["REINDEX INDEX vida_indice_k"],
        ]
        for stage in IndexLife.Stage.allCases {
            for command in commands[stage] ?? [] { _ = try await c.exec(command) }
            let life = IndexLife(pattern, stage)
            let row = try await c.exec("""
                SELECT count(*) FILTER (WHERE type = 'l'), count(*) FILTER (WHERE type = 'd'),
                       sum(live_items) FILTER (WHERE type = 'l') - count(*) FILTER (WHERE type = 'l') + 1, pg_relation_size('vida_indice_k') / 8192
                FROM bt_multi_page_stats('vida_indice_k', 1, -1)
                """).rows[0]
            #expect(row == [life.used, life.free, life.entries, life.filePages].map(String.init), "\(pattern) \(stage)")
        }
        _ = try await c.exec("DROP TABLE vida_indice")
    }

    @Test(arguments: HashBatches.allCases) func theJoinUsesTheBatchesInTheFigure(_ setting: HashBatches) async throws {
        try await Self.sketch { c in
            _ = try await c.exec("SET LOCAL work_mem = '\(setting.workMem)'")
            _ = try await c.exec("SET LOCAL max_parallel_workers_per_gather = 0")
            let plan = try await c.exec("EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF) SELECT c.uf, sum(p.valor) FROM c24.ped p JOIN c24.cli c ON c.id = p.cli_id GROUP BY c.uf").rows.map { $0[0]! }.joined(separator: "\n")
            #expect(plan.contains("Buckets: \(setting.buckets)  Batches: \(setting.batches)  Memory Usage: \(setting.memory)kB"), "\(plan)")
            #expect(plan.contains("temp read=\(setting.temporaryPages) ") == (setting.temporaryPages > 0), "\(plan)")
        }
    }

    @Test(arguments: FirstRow.allCases) func theFirstRowCostsWhatTheFigureSays(_ plan: FirstRow) async throws {
        try await Self.sketch { c in
            _ = try await c.exec("SET LOCAL search_path = c24, public")
            _ = try await c.exec("SET LOCAL max_parallel_workers_per_gather = 0")
            let explain = "EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF) " + plan.sql
            _ = try await c.exec(explain)
            let lines = try await c.exec(explain).rows.map { $0[0]! }
            for node in plan.nodes { #expect(lines.contains { $0.contains(node.name) }, "\(lines)") }
            let removed = lines.first { $0.contains("Rows Removed by Filter") }.flatMap { Int($0.split(separator: " ").last!) } ?? 0
            let scans = lines.filter { $0.contains("Scan") }.compactMap { line in line.firstMatch(of: /rows=(\d+)\.\d+ loops=1\)/).flatMap { Int($0.1) } }
            #expect(scans.reduce(removed, +) == plan.rowsRead, "\(lines)")
            #expect(lines.first { $0.contains("Buffers") }?.contains("hit=\(plan.pages)") == true, "\(lines)")
        }
    }
}

struct CompactionCostTests {
    @Test func theCostsMatchTheHandCount() {
        func cost(_ policy: CompactionCost.Policy, _ ratio: Int, _ flushes: Int) -> [Double] {
            let cost = CompactionCost(policy, ratio: ratio, flushes: flushes)
            return [(cost.amplification * 10).rounded() / 10, Double(cost.runs)]
        }
        #expect(cost(.tiered, 4, 15) == [1.8, 6] && cost(.leveled, 4, 15) == [5, 2])
        #expect(cost(.tiered, 4, 63) == [2.7, 9] && cost(.leveled, 4, 63) == [7.3, 3])
        #expect(cost(.tiered, 10, 63) == [2, 9] && cost(.leveled, 10, 63) == [9.7, 2])
        for policy in CompactionCost.Policy.allCases {
            for ratio in [4, 10] {
                for flushes in 0...63 { #expect(CompactionCost(policy, ratio: ratio, flushes: flushes).levels.joined().reduce(0, +) == flushes) }
            }
        }
    }
}
