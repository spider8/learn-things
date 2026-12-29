/// O catálogo e o feed do capítulo 3, e o que cada cláusula do `MERGE` faz com cada linha.
package struct MergeSketch: Sendable {
    package enum Missing: String, CaseIterable, Sendable { case disable, delete, nothing }
    package enum Group: Int, CaseIterable, Sendable { case matched, sourceOnly, targetOnly }
    /// A cláusula que pega a linha, na ordem em que aparece no comando.
    package enum Clause: Int, Sendable { case update = 2, skip, insert, missing }

    /// Os preços, em centavos, por sku.
    package static let catalog = [1: 899_900, 2: 549_900, 3: 1_099_900, 4: 12_990, 5: 45_900, 6: 239_900, 7: 34_900, 8: 19_900, 9: 399_900, 10: 149_900]
    package static let feed = [1: 899_900, 2: 529_900, 3: 1_099_900, 5: 47_900, 11: 5_990, 12: 69_900]
    package static let skus = Array(1...12)

    package let missing: Missing
    package let skipFirst: Bool

    package init(missing: Missing, skipFirst: Bool = false) {
        self.missing = missing
        self.skipFirst = skipFirst
    }

    package static func group(_ sku: Int) -> Group { catalog[sku] == nil ? .sourceOnly : feed[sku] == nil ? .targetOnly : .matched }

    package func clause(_ sku: Int) -> Clause? {
        switch Self.group(sku) {
        case .matched: Self.catalog[sku] == Self.feed[sku] ? .skip : .update
        case .sourceOnly: .insert
        case .targetOnly: missing == .nothing ? nil : .missing
        }
    }

    /// O que o `RETURNING merge_action()` diz da linha, ou nada se ela não aparece.
    package func action(_ sku: Int) -> String? {
        switch clause(sku) {
        case .update: "UPDATE"
        case .insert: "INSERT"
        case .missing: missing == .delete ? "DELETE" : "UPDATE"
        case .skip, nil: nil
        }
    }

    /// Cada linha com a parte do comando a que pertence: 1 é a junção, 2 a 5 as cláusulas, 6 o RETURNING.
    package var sql: [(part: Int?, text: String)] {
        let update: [(part: Int?, text: String)] = [(2, "WHEN MATCHED AND c.preco <> f.preco THEN"), (2, "  UPDATE SET preco = f.preco")]
        let skip: [(part: Int?, text: String)] = [(3, "WHEN MATCHED THEN DO NOTHING")]
        var lines: [(part: Int?, text: String)] = [(nil, "MERGE INTO catalogo c"), (1, "USING feed_fornecedor f ON f.sku = c.sku")]
        lines += skipFirst ? skip + update : update + skip
        lines += [(4, "WHEN NOT MATCHED THEN"), (4, "  INSERT (sku, nome, preco)"), (4, "  VALUES (f.sku, f.nome, f.preco)")]
        if missing != .nothing { lines += [(5, "WHEN NOT MATCHED BY SOURCE THEN"), (5, missing == .delete ? "  DELETE" : "  UPDATE SET ativo = false")] }
        return lines + [(6, "RETURNING merge_action(), c.sku")]
    }

    /// Uma cláusula sem condição na frente de outra do mesmo grupo: o servidor recusa o comando.
    package static let unreachable = "42601"
}

/// Duas visitas à mesma página ao mesmo tempo, com três jeitos de gravar.
package struct UpsertRaceSketch: Sendable {
    package enum Mode: CaseIterable, Sendable { case selectInsert, selectUpdate, onConflict }
    package struct Act: Sendable {
        /// 0 é a sessão A, 1 é a B.
        package let session: Int
        package let sql: String
        /// O que volta: um valor lido, um código de erro, ou nada se o comando fica esperando.
        package let answer: String?
        /// O que acontece com a outra sessão quando esta termina.
        package var releases: String?
    }

    package let mode: Mode

    package init(_ mode: Mode) { self.mode = mode }

    package var page: String { mode == .selectUpdate ? "/" : "/contato" }
    package static let before = 120

    package var acts: [Act] {
        let read = "SELECT total FROM visita WHERE pagina = '\(page)'"
        let insert = "INSERT INTO visita (pagina, total) VALUES ('\(page)', 1)"
        let update = "UPDATE visita SET total = \(Self.before + 1) WHERE pagina = '\(page)'"
        let upsert = insert + " ON CONFLICT (pagina) DO UPDATE SET total = visita.total + 1"
        return switch mode {
        case .selectInsert: [Act(session: 0, sql: read, answer: ""), Act(session: 1, sql: read, answer: ""), Act(session: 0, sql: insert, answer: "ok"), Act(session: 1, sql: insert, answer: "23505")]
        case .selectUpdate: [Act(session: 0, sql: read, answer: "\(Self.before)"), Act(session: 1, sql: read, answer: "\(Self.before)"), Act(session: 0, sql: update, answer: "ok"), Act(session: 1, sql: update, answer: "ok")]
        case .onConflict: [Act(session: 0, sql: "BEGIN; " + upsert, answer: "ok"), Act(session: 1, sql: upsert, answer: nil), Act(session: 0, sql: "COMMIT", answer: "ok", releases: "ok")]
        }
    }

    /// O contador da página depois das duas visitas.
    package var total: Int { mode == .selectInsert ? 1 : mode == .selectUpdate ? Self.before + 1 : 2 }
}

/// Uma linha do catálogo que casa com duas da origem, em quatro comandos.
package struct DoubleMatchSketch: Sendable {
    package enum Command: CaseIterable, Sendable { case updateFrom, subquery, merge, aggregated }
    package struct Source: Identifiable, Sendable {
        package let origin: String
        package let price: String
        package var id: String { origin }
    }
    package enum Act: Sendable { case start, wrote, ignored, kept, grouped, failed }
    package struct Moment: Sendable {
        package let act: Act
        /// A linha da origem que o executor está lendo.
        package let reading: Int?
        package let price: String
    }

    package static let original = "129.90"
    package let command: Command
    package let promoFirst: Bool

    package init(_ command: Command, promoFirst: Bool) {
        self.command = command
        self.promoFirst = promoFirst
    }

    package var source: [Source] {
        let rows = [Source(origin: "promo", price: "119.90"), Source(origin: "fornecedor", price: "139.90")]
        return promoFirst ? rows : rows.reversed()
    }
    package var fails: Bool { command == .subquery || command == .merge }
    package var cheapest: String { source.map(\.price).min()! }

    package var moments: [Moment] {
        let old = Self.original, start = Moment(act: .start, reading: nil, price: old)
        return switch command {
        case .updateFrom: [start, Moment(act: .wrote, reading: 0, price: source[0].price), Moment(act: .ignored, reading: 1, price: source[0].price)]
        case .subquery: [start, Moment(act: .kept, reading: 0, price: old), Moment(act: .failed, reading: 1, price: old)]
        case .merge: [start, Moment(act: .wrote, reading: 0, price: source[0].price), Moment(act: .failed, reading: 1, price: old)]
        case .aggregated: [start, Moment(act: .grouped, reading: 0, price: old), Moment(act: .grouped, reading: 1, price: old), Moment(act: .wrote, reading: nil, price: cheapest)]
        }
    }

    package var sql: [String] {
        switch command {
        case .updateFrom: ["UPDATE catalogo c SET preco = r.novo_preco", "FROM reajuste r WHERE r.produto_id = c.sku"]
        case .subquery: ["UPDATE catalogo c SET preco =", "  (SELECT r.novo_preco FROM reajuste r", "   WHERE r.produto_id = c.sku)", "WHERE c.sku = 4"]
        case .merge: ["MERGE INTO catalogo c", "USING reajuste r ON r.produto_id = c.sku", "WHEN MATCHED THEN", "  UPDATE SET preco = r.novo_preco"]
        case .aggregated: ["UPDATE catalogo c SET preco = r.menor", "FROM (SELECT produto_id,", "             min(novo_preco) AS menor", "      FROM reajuste GROUP BY produto_id) r", "WHERE r.produto_id = c.sku"]
        }
    }
}

/// A tabela e a foto que uma instrução com `WITH` lê do começo ao fim.
package struct SnapshotSketch: Sendable {
    package enum Example: CaseIterable, Sendable { case insert, twoUpdates }
    package struct Row: Hashable, Identifiable, Sendable {
        package let page: String
        package let total: Int
        package var id: String { page }
    }
    package struct Moment: Sendable {
        package let table: [Row]
        /// Nula entre uma instrução e a seguinte.
        package let snapshot: [Row]?
        /// O que o `RETURNING` já entregou.
        package let returned: [String]
        /// O que as contas já leram, na ordem em que aparecem no comando.
        package let read: [Int]
    }

    package static let pages = [Row(page: "/", total: 120), Row(page: "/produtos", total: 45)]
    package let example: Example

    package init(_ example: Example) { self.example = example }

    package var moments: [Moment] {
        let old = Self.pages
        switch example {
        case .insert:
            let grown = old + [Row(page: "/promo", total: 1)]
            return [
                Moment(table: old, snapshot: old, returned: [], read: []),
                Moment(table: grown, snapshot: old, returned: ["/promo"], read: []),
                Moment(table: grown, snapshot: old, returned: ["/promo"], read: [old.count, 1]),
                Moment(table: grown, snapshot: grown, returned: [], read: [grown.count]),
            ]
        case .twoUpdates:
            let changed = [Row(page: "/", total: 1000), old[1]]
            return [
                Moment(table: old, snapshot: old, returned: [], read: []),
                Moment(table: changed, snapshot: old, returned: ["a: 1000"], read: []),
                Moment(table: changed, snapshot: old, returned: ["a: 1000"], read: []),
                Moment(table: changed, snapshot: changed, returned: [], read: [1000]),
            ]
        }
    }
}

/// O arquivo de uma tabela de quatro linhas esvaziada de dois jeitos, com uma transação antiga aberta.
package struct EmptyingSketch: Sendable {
    package enum Command: String, CaseIterable, Sendable { case delete = "DELETE", truncate = "TRUNCATE" }
    package struct Moment: Sendable {
        /// Cada arquivo com as suas linhas: falso é uma linha viva, verdadeiro uma marcada com `xmax`.
        package let files: [File]
        /// Quantas linhas a transação antiga leu, se já leu.
        package let seen: Int?
        package let bytes: Int
    }
    package struct File: Identifiable, Sendable {
        package let id: Int
        package let tuples: [Bool]
        /// O arquivo que a tabela deixou de usar.
        package let old: Bool
    }

    package static let rows = 4
    package static let page = 8192
    package static let blank = File(id: 9, tuples: [], old: false)
    package let command: Command

    package init(_ command: Command) { self.command = command }

    package var sql: String { command == .delete ? "DELETE FROM job" : "TRUNCATE job" }

    /// Começo, o comando, o commit, a leitura da transação antiga e o VACUUM depois que ela termina.
    package var moments: [Moment] {
        let full = [Bool](repeating: false, count: Self.rows), dead = [Bool](repeating: true, count: Self.rows)
        let start = Moment(files: [File(id: 0, tuples: full, old: false)], seen: nil, bytes: Self.page)
        func now(_ files: [File], _ seen: Int?, _ bytes: Int) -> Moment { Moment(files: files, seen: seen, bytes: bytes) }
        switch command {
        case .delete:
            let marked = [File(id: 0, tuples: dead, old: false)]
            return [start, now(marked, nil, Self.page), now(marked, nil, Self.page), now(marked, Self.rows, Self.page), now([File(id: 0, tuples: [], old: false)], Self.rows, 0)]
        case .truncate:
            let empty = File(id: 1, tuples: [], old: false)
            return [start, now([File(id: 0, tuples: full, old: true), empty], nil, 0), now([empty], nil, 0), now([empty], 0, 0), now([empty], 0, 0)]
        }
    }
}
