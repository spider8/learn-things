import Foundation
import LearnCore
import LearnUI
import SQLCore

/// A linha (ou linhas) que o painel "Versões da linha" acompanha, e que o roteiro devolve ao
/// valor original quando termina.
struct ConcurrencyWatch: Equatable, Sendable {
    enum Kind: Sendable { case integer, boolean }

    let table: String
    let ids: [Int]
    let column: String
    var kind: Kind = .integer

    func title(language lang: AppLanguage) -> String {
        let list = ids.map(String.init).joined(separator: ", ")
        return ids.count == 1 ? "\(table), id = \(list)" : lang.t("\(table), id in (\(list))", "\(table), id em (\(list))")
    }
}

/// Um roteiro do laboratório: passos em ordem, cada um numa das sessões.
struct ConcurrencyScenario: Identifiable, Hashable {
    struct Step: Hashable {
        let side: ConcurrencyLab.Side
        let sql: String
        var note: String?

        static func a(_ sql: String, _ note: String? = nil) -> Step { Step(side: .a, sql: sql, note: note) }
        static func b(_ sql: String, _ note: String? = nil) -> Step { Step(side: .b, sql: sql, note: note) }
    }

    let id: String
    let title: String
    let summary: String
    let watch: ConcurrencyWatch
    /// `{iso}` vira o nível escolhido; `:lido` vira o valor que a própria sessão leu por último.
    let steps: [Step]
    /// HTML curto, no estilo do guia.
    let explanation: String
    let outcomes: [ConcurrencyLab.Isolation: String]
    let chapter: (id: String, title: String)

    /// A identidade é o id: o mesmo roteiro no outro idioma é o mesmo roteiro.
    static func == (l: Self, r: Self) -> Bool { l.id == r.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    func entries(_ isolation: ConcurrencyLab.Isolation) -> [ConcurrencyLab.Entry] {
        steps.enumerated().map { i, step in
            ConcurrencyLab.Entry(id: i, side: step.side, sql: step.sql.replacingOccurrences(of: "{iso}", with: isolation.rawValue), note: step.note)
        }
    }

    static let begin = "BEGIN ISOLATION LEVEL {iso};"

    /// O SQL é o mesmo nos dois idiomas (roda no banco loja); só o texto muda.
    static func all(for lang: AppLanguage) -> [ConcurrencyScenario] {
        [sale(lang), lostUpdate(lang), nonRepeatable(lang), writeSkew(lang), deadlock(lang)]
    }

    private static func sale(_ l: AppLanguage) -> ConcurrencyScenario {
        ConcurrencyScenario(
            id: "venda",
            title: l.t("Selling the same product", "Venda do mesmo produto"),
            summary: l.t(
                "Two UPDATEs contend for the same row: the second waits for the first to finish.",
                "Dois UPDATE disputam a mesma linha: o segundo espera o primeiro terminar."
            ),
            watch: ConcurrencyWatch(table: "produtos", ids: [1], column: "estoque"),
            steps: [
                .a(begin),
                .b(begin),
                .a("UPDATE produtos SET estoque = estoque - 1\nWHERE id = 1;", l.t("A sells one unit of the Notebook Pro 14.", "A vende uma unidade do Notebook Pro 14.")),
                .b("UPDATE produtos SET estoque = estoque - 1\nWHERE id = 1;", l.t("B tries to sell another unit of the same product.", "B tenta vender outra unidade do mesmo produto.")),
                .a("COMMIT;"),
                .b("COMMIT;"),
                .a("SELECT id, nome, estoque FROM produtos\nWHERE id = 1;", l.t("How many are left after both sales?", "Quanto sobrou depois das duas vendas?")),
            ],
            explanation: l.t("""
                <p>Two sessions sell one unit of the same product at the same time: the Notebook Pro 14 (<code>id = 1</code>), with 12 units in stock (<code>estoque</code>). When two <code>UPDATE</code>s compete for the same row, the second waits.</p>
                <p>A's <code>UPDATE</code> does not overwrite anything in place. It writes a new version of the tuple and stamps the old one with its xid in <code>xmax</code>. Until A finishes, B still sees the old version but cannot modify it: it waits for the row lock.</p>
                """, """
                <p>Duas sessões vendem uma unidade do mesmo produto ao mesmo tempo: o Notebook Pro 14 (<code>id = 1</code>), com 12 unidades em estoque. Quando dois <code>UPDATE</code> disputam a mesma linha, o segundo espera.</p>
                <p>O <code>UPDATE</code> de A não sobrescreve nada. Ele grava uma versão nova da tupla e marca a antiga com o seu xid em <code>xmax</code>. Enquanto A não confirma, B continua enxergando a versão antiga, mas não pode alterá-la: fica esperando o lock da linha.</p>
                """),
            outcomes: [
                .readCommitted: l.t(
                    "B wakes up after A's COMMIT, re-reads the newly committed row and subtracts 1 from the new value: stock ends at 10 and no sale is lost.",
                    "B acorda depois do COMMIT de A, relê a linha já confirmada e aplica a conta sobre o valor novo: o estoque termina em 10 e nenhuma venda se perde."
                ),
                .repeatableRead: l.t(
                    "B also waits, but once released it fails with error 40001: the row changed after its snapshot was taken. The application must retry the transaction, and stock ends at 11.",
                    "B também espera, mas ao ser liberada falha com o erro 40001: a linha mudou depois do início da sua foto. A aplicação precisa repetir a transação, e o estoque termina em 11."
                ),
                .serializable: l.t(
                    "Same outcome as REPEATABLE READ: B waits and gets 40001 (could not serialize access due to concurrent update).",
                    "Mesmo desfecho de REPEATABLE READ: B espera e recebe 40001 (could not serialize access due to concurrent update)."
                ),
            ],
            chapter: ("c20", "Locks")
        )
    }

    private static func lostUpdate(_ l: AppLanguage) -> ConcurrencyScenario {
        ConcurrencyScenario(
            id: "atualizacao-perdida",
            title: l.t("Lost update", "Atualização perdida"),
            summary: l.t(
                "Read, compute in the application, write the computed number back: one of the sales vanishes.",
                "Ler, calcular fora do banco e gravar o número pronto: uma das vendas some."
            ),
            watch: ConcurrencyWatch(table: "produtos", ids: [1], column: "estoque"),
            steps: [
                .a(begin),
                .b(begin),
                .a("SELECT estoque FROM produtos WHERE id = 1;", l.t("A reads the stock to do the math in the application.", "A lê o estoque para fazer a conta na aplicação.")),
                .b("SELECT estoque FROM produtos WHERE id = 1;", l.t("B reads the same value.", "B lê o mesmo valor.")),
                .a("UPDATE produtos SET estoque = :lido - 1\nWHERE id = 1;", l.t(":lido is the value A read.", ":lido é o valor que A leu.")),
                .b("UPDATE produtos SET estoque = :lido - 1\nWHERE id = 1;", l.t(":lido is the value B read.", ":lido é o valor que B leu.")),
                .a("COMMIT;"),
                .b("COMMIT;"),
                .a("SELECT id, nome, estoque FROM produtos\nWHERE id = 1;", l.t("Two sales: stock should be 10.", "Duas vendas: o estoque deveria ser 10.")),
            ],
            explanation: l.t("""
                <p>Now the application reads the stock, does the math outside the database and writes the finished number back: the read-modify-write pattern. Both sessions read 12 and both want to write 11.</p>
                <p>The <code>:lido</code> (“read”) in the <code>UPDATE</code> is replaced with the value that same session read in the previous step, as an application would do with its variable.</p>
                <p>The fix does not depend on isolation: do the math in the database (<code>estoque = estoque - 1</code>) or read with <code>SELECT … FOR UPDATE</code>, which locks the row at read time.</p>
                """, """
                <p>Agora a aplicação lê o estoque, faz a conta do lado de fora e grava o número pronto: o padrão ler, calcular e gravar. As duas sessões leem 12 e as duas querem gravar 11.</p>
                <p>O <code>:lido</code> do <code>UPDATE</code> é trocado pelo valor que a própria sessão leu no passo anterior, como uma aplicação faria com a variável dela.</p>
                <p>A correção não depende do isolamento: faça a conta no banco (<code>estoque = estoque - 1</code>) ou leia com <code>SELECT … FOR UPDATE</code>, que trava a linha já na leitura.</p>
                """),
            outcomes: [
                .readCommitted: l.t(
                    "B waits for the lock, but once released it writes the 11 it computed: A's sale is lost. Stock ends at 11 after two sales.",
                    "B espera o lock, mas ao ser liberada grava o 11 que calculou: a venda de A se perde. O estoque termina em 11 depois de duas vendas."
                ),
                .repeatableRead: l.t(
                    "B waits and fails with 40001, because the row it wants to change changed after its snapshot. No sale is lost, but the application must retry the transaction.",
                    "B espera e falha com 40001, porque a linha que ela quer alterar mudou depois da sua foto. Nenhuma venda se perde, mas a aplicação precisa repetir a transação."
                ),
                .serializable: l.t(
                    "As in REPEATABLE READ: B gets 40001 and A's sale stays intact.",
                    "Como em REPEATABLE READ: B recebe 40001 e a venda de A fica intacta."
                ),
            ],
            chapter: ("c18", l.t("ACID and isolation levels", "ACID e níveis de isolamento"))
        )
    }

    private static func nonRepeatable(_ l: AppLanguage) -> ConcurrencyScenario {
        ConcurrencyScenario(
            id: "leitura-nao-repetivel",
            title: l.t("Non-repeatable read", "Leitura não repetível"),
            summary: l.t(
                "The same query, in the same transaction, returns a different value.",
                "A mesma consulta, na mesma transação, devolve outro valor."
            ),
            watch: ConcurrencyWatch(table: "produtos", ids: [1], column: "estoque"),
            steps: [
                .a(begin),
                .a("SELECT estoque FROM produtos WHERE id = 1;", l.t("A's first read.", "Primeira leitura de A.")),
                .b("UPDATE produtos SET estoque = estoque + 5\nWHERE id = 1;", l.t("A restock arrives. Without BEGIN, B's UPDATE commits on its own.", "Chega uma reposição. Sem BEGIN, o UPDATE de B confirma sozinho.")),
                .a("SELECT estoque FROM produtos WHERE id = 1;", l.t("Second read, in the same transaction.", "Segunda leitura, na mesma transação.")),
                .a("COMMIT;"),
                .a("SELECT estoque FROM produtos WHERE id = 1;", l.t("Outside the transaction, A sees what is committed.", "Fora da transação, A vê o que está confirmado.")),
            ],
            explanation: l.t("""
                <p>A reads the stock twice inside the same transaction. Between the two reads, B records a restock of 5 units and commits.</p>
                <p>What changes from one level to the next is when the snapshot is taken: at every statement in READ COMMITTED, or once, at the first statement of the transaction, in the other two levels.</p>
                """, """
                <p>A lê o estoque duas vezes dentro da mesma transação. Entre as duas leituras, B registra uma reposição de 5 unidades e confirma.</p>
                <p>O que muda de um nível para o outro é quando a foto (o snapshot) é tirada: a cada comando, em READ COMMITTED, ou uma vez só, no primeiro comando da transação, nos outros dois níveis.</p>
                """),
            outcomes: [
                .readCommitted: l.t(
                    "Each statement sees what was committed when it started: A's second read sees 17. The same query returns a different value inside the transaction.",
                    "Cada comando enxerga o que estava confirmado quando ele começou: a segunda leitura de A vê 17. A mesma consulta devolve outro valor dentro da transação."
                ),
                .repeatableRead: l.t(
                    "A's snapshot is taken at the first read and holds until the end: the second read still sees 12, even with B's restock already committed.",
                    "A foto de A é tirada na primeira leitura e vale até o fim: a segunda leitura ainda vê 12, mesmo com a reposição de B já confirmada."
                ),
                .serializable: l.t(
                    "As in REPEATABLE READ, A keeps seeing 12. Reads on one side alone do not form a serialization conflict.",
                    "Como em REPEATABLE READ, A continua vendo 12. Só leituras de um lado não formam conflito de serialização."
                ),
            ],
            chapter: ("c19", "MVCC")
        )
    }

    private static func writeSkew(_ l: AppLanguage) -> ConcurrencyScenario {
        ConcurrencyScenario(
            id: "write-skew",
            title: "Write skew",
            summary: l.t(
                "Each session checks the rule, changes a different row, and the rule breaks.",
                "Cada sessão confere a regra, altera uma linha diferente e a regra quebra."
            ),
            watch: ConcurrencyWatch(table: "produtos", ids: [19, 20], column: "ativo", kind: .boolean),
            steps: [
                .a(begin),
                .b(begin),
                .a("SELECT count(*) FROM produtos\nWHERE categoria_id = 10 AND ativo;", l.t("Rule: the Escritório (office) category needs an active product.", "Regra: a categoria Escritório precisa de um produto ativo.")),
                .b("SELECT count(*) FROM produtos\nWHERE categoria_id = 10 AND ativo;", l.t("B checks the same rule.", "B confere a mesma regra.")),
                .a("UPDATE produtos SET ativo = false\nWHERE id = 19;", l.t("2 are active: A discontinues the chair.", "Há 2 ativos: A tira a cadeira de linha.")),
                .b("UPDATE produtos SET ativo = false\nWHERE id = 20;", l.t("2 are active: B discontinues the desk.", "Há 2 ativos: B tira a mesa de linha.")),
                .a("COMMIT;"),
                .b("COMMIT;"),
                .a("SELECT count(*) FROM produtos\nWHERE categoria_id = 10 AND ativo;", l.t("How many active products are left?", "Quantos produtos ativos sobraram?")),
            ],
            explanation: l.t("""
                <p>The store has a rule no constraint enforces: every category needs at least one active product. Escritório (office) has two, the chair (<code>id = 19</code>) and the desk (<code>id = 20</code>).</p>
                <p>Each session counts the active ones, sees 2 and deactivates a different product. Since the changed rows are different, there is no lock to fight over: neither session waits.</p>
                """, """
                <p>A loja tem uma regra que nenhuma constraint garante: toda categoria precisa de pelo menos um produto ativo. Escritório tem dois, a cadeira (<code>id = 19</code>) e a mesa (<code>id = 20</code>).</p>
                <p>Cada sessão conta os ativos, vê 2 e desativa um produto diferente. Como as linhas alteradas são outras, não há lock para disputar: nenhuma sessão espera.</p>
                """),
            outcomes: [
                .readCommitted: l.t(
                    "Both count 2, each deactivates one product, and both commit: the category is left with no product for sale.",
                    "As duas contam 2, cada uma desativa um produto e as duas confirmam: a categoria fica sem nenhum produto à venda."
                ),
                .repeatableRead: l.t(
                    "Same result: each session sees its own snapshot, where the other has not deactivated anything yet. REPEATABLE READ does not prevent write skew.",
                    "Mesmo resultado: cada sessão enxerga a sua foto, onde a outra ainda não desativou nada. REPEATABLE READ não impede write skew."
                ),
                .serializable: l.t(
                    "PostgreSQL notices that each transaction read what the other wrote, a dependency cycle, and aborts the second with 40001 (at the UPDATE or at COMMIT). One active product remains.",
                    "O PostgreSQL percebe que cada transação leu o que a outra escreveu, um ciclo de dependências, e aborta a segunda com 40001 (no UPDATE ou no COMMIT). Sobra um produto ativo."
                ),
            ],
            chapter: ("c18", l.t("ACID and isolation levels", "ACID e níveis de isolamento"))
        )
    }

    private static func deadlock(_ l: AppLanguage) -> ConcurrencyScenario {
        ConcurrencyScenario(
            id: "deadlock",
            title: "Deadlock",
            summary: l.t(
                "Each session holds one row and asks for the other's.",
                "Cada sessão segura uma linha e pede a da outra."
            ),
            watch: ConcurrencyWatch(table: "produtos", ids: [1, 2], column: "estoque"),
            steps: [
                .a(begin),
                .b(begin),
                .a("UPDATE produtos SET estoque = estoque - 1\nWHERE id = 1;", l.t("A locks product 1.", "A trava o produto 1.")),
                .b("UPDATE produtos SET estoque = estoque - 1\nWHERE id = 2;", l.t("B locks product 2.", "B trava o produto 2.")),
                .a("UPDATE produtos SET estoque = estoque - 1\nWHERE id = 2;", l.t("A asks for product 2 and waits for B.", "A pede o produto 2 e espera B.")),
                .b("UPDATE produtos SET estoque = estoque - 1\nWHERE id = 1;", l.t("B asks for product 1 and waits for A: neither can move.", "B pede o produto 1 e espera A: ninguém avança.")),
                .a("ROLLBACK;"),
                .b("ROLLBACK;"),
            ],
            explanation: l.t("""
                <p>Each session locks one row and then asks for the row the other one holds. Neither can move forward: it is a wait cycle.</p>
                <p>The session that has been waiting for <code>deadlock_timeout</code> (1 s) runs the detector, finds the cycle and is aborted with error 40P01. The other one gets the lock and carries on.</p>
                <p>Prevention is ordering: if every transaction locks rows in the same sequence (by id, for example), the cycle cannot form.</p>
                """, """
                <p>Cada sessão trava uma linha e depois pede a linha que a outra segura. Nenhuma das duas pode avançar: é um ciclo de espera.</p>
                <p>Quem estiver esperando há <code>deadlock_timeout</code> (1 s) roda o detector, encontra o ciclo e é abortada com o erro 40P01. A outra recebe o lock e segue.</p>
                <p>A prevenção é a ordem: se todas as transações travam as linhas na mesma sequência (por id, por exemplo), o ciclo não se forma.</p>
                """),
            outcomes: [
                .readCommitted: l.t(
                    "One of the sessions gets 40P01 (deadlock detected) and its transaction is rolled back; the other completes its UPDATE.",
                    "Uma das sessões recebe 40P01 (deadlock detected) e a transação dela é desfeita; a outra conclui o UPDATE."
                ),
                .repeatableRead: l.t(
                    "Isolation changes nothing here: row locks are the same at every level. One of the two gets 40P01.",
                    "O isolamento não muda nada aqui: os locks de linha são os mesmos em todos os níveis. Uma das duas recebe 40P01."
                ),
                .serializable: l.t(
                    "Also ends in 40P01. SERIALIZABLE prevents read anomalies, not lock cycles.",
                    "Também termina em 40P01. SERIALIZABLE evita anomalias de leitura, não ciclos de lock."
                ),
            ],
            chapter: ("c20", "Locks")
        )
    }
}
