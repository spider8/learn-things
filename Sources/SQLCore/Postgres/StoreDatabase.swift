import Foundation
import LearnCore
import Synchronization

/// O banco "store" do guia. Na primeira vez, cria `store_template` com extensões, seed e os schemas
/// de todos os capítulos (c02, c03…), e marca como template. Os bancos de uso são cópias dele
/// (FILE_COPY, meio segundo): `store`, onde a pessoa roda exemplos e consultas, e `store_grading`,
/// onde os corretores rodam. Restaurar um banco é apagar a cópia e copiar de novo.
public final class StoreDatabase: Sendable {
    public static let name = "store"
    public static let gradingName = "store_grading"
    public static let template = "store_template"
    /// Os nomes que estes três bancos tinham até a versão 0.7.0, o do modelo por último.
    private static let formerNames = ["loja", "loja_correcao", "loja_modelo"]
    /// Sobe quando muda o jeito de montar o modelo, ou o texto dos comandos de `ServerState`, que
    /// fica guardado no comentário dele: os bancos antigos são refeitos.
    static let buildVersion = 9

    public let server: PostgresServer
    public let info: DatabaseInfo
    /// Só para as mensagens de progresso e de erro.
    public let language: AppLanguage
    /// Em cada banco, o segmento de WAL em que `refreshWALRanges` começou a gravar.
    private let walSegments = Mutex<[String: String]>([:])

    public init(server: PostgresServer, info: DatabaseInfo, language: AppLanguage = .en) {
        self.server = server
        self.info = info
        self.language = language
    }

    /// O que o app teve de desfazer para o curso abrir, depois de um script do aluno.
    public enum Rescue: Sendable, Equatable {
        /// Os parâmetros gravados com ALTER SYSTEM, ALTER ROLE ou ALTER DATABASE.
        case settings
        /// Um event trigger ON login do banco store, que foi desligado.
        case loginTrigger
        /// O banco store inteiro, que voltou ao original.
        case store
    }

    public struct Preparation: Sendable {
        /// Os capítulos cujo setup falhou (o resto do guia funciona sem eles).
        public var failures: [String: String] = [:]
        public var rescue: Rescue?
    }

    /// Sobe o servidor e garante o modelo e a cópia. `progress` recebe o passo e a fração feita.
    @discardableResult
    public func prepare(progress: @Sendable (String, Double) -> Void = { _, _ in }) throws -> Preparation {
        let lang = language
        progress(lang.t("Starting PostgreSQL", "Iniciando o PostgreSQL"), 0)
        try server.start()
        let admin = try administrator()
        let built = try readyTemplate(admin)
        var out = Preparation()
        out.failures = try built?.failures ?? buildTemplate(admin, progress: progress)
        if try built == nil || !exists(Self.name, admin) {
            progress(lang.t("Copying the \(Self.name) database", "Copiando o banco \(Self.name)"), 0.97)
            try copyTemplate(to: Self.name, admin)
        } else {
            // O aluno pode ter apagado ou mudado as tabelas daquele capítulo: o curso abre assim mesmo.
            try? refreshWALRanges(in: Self.name, lockTimeout: "3s")
            out.rescue = try openStore(admin, course: built?.course)
        }
        if out.rescue == nil, server.droppedSettings.withLock({ $0 }) { out.rescue = .settings }
        server.droppedSettings.withLock { $0 = false }
        try copyTemplate(to: Self.gradingName, admin)
        progress(lang.t("Ready", "Pronto"), 1)
        return out
    }

    /// O app entra no banco store como o aluno, com o que ele gravou valendo, e o que ele gravou pode impedir a entrada.
    /// Desfaz o mínimo para a porta abrir; o banco inteiro, só se nada mais serviu.
    private func openStore(_ admin: PGConnection, course: ServerState?) throws -> Rescue? {
        if (try? check()) != nil { return nil }
        try course?.restore(on: admin, only: .setting)
        if (try? check(tries: 20)) != nil { return .settings }
        if let inside = try? server.administrator(database: Self.name),
           let triggers = try? inside.execNow("SELECT quote_ident(evtname) FROM pg_event_trigger WHERE evtevent = 'login'").result.rows {
            for name in triggers.compactMap({ $0[0] }) { _ = try? inside.execNow("ALTER EVENT TRIGGER \(name) DISABLE") }
        }
        if (try? check()) != nil { return .loginTrigger }
        try copyTemplate(to: Self.name, admin)
        try check()
        return .store
    }

    /// Entra no banco store como o aluno e sai. Depois de um pg_reload_conf(), pede mais de uma tentativa: ele responde
    /// antes de o servidor reler a configuração.
    private func check(tries: Int = 1) throws {
        for _ in 1..<tries {
            if (try? connect("check")) != nil { return }
            usleep(50_000)
        }
        _ = try connect("check")
    }

    /// Volta o banco store e o servidor ao estado do curso: some o que os scripts gravados fizeram fora do banco, como
    /// um papel, um ALTER ROLE … SET ou um ALTER SYSTEM. Se nem assim o servidor fica bom, o cluster é refeito, que
    /// custa o mesmo ao aluno e leva mais tempo; só aí `progress` é chamado.
    @discardableResult
    public func reset(progress: @Sendable (String, Double) -> Void = { _, _ in }) throws -> Preparation {
        do {
            let failures = try restoreCourse()
            server.droppedSettings.withLock { $0 = false }
            return Preparation(failures: failures)
        } catch {
            progress(language.t("Creating the course's server again", "Criando de novo o servidor do curso"), 0)
            try server.destroy()
            return try prepare(progress: progress)
        }
    }

    private func restoreCourse() throws -> [String: String] {
        try server.start()
        let admin = try administrator()
        try renewTemplate1(admin)
        // Antes de ler os parâmetros gravados: o servidor não passa de um postgresql.conf com erro.
        let rewritten = try server.renewConfiguration()
        // Os que só valem ao subir continuariam no servidor até o app fechar.
        let restarts = try rewritten || !admin.execNow("""
            SELECT 1 FROM pg_file_settings f JOIN pg_settings s ON lower(s.name) = lower(f.name)
            WHERE f.sourcefile LIKE '%/postgresql.auto.conf' AND s.context = 'postmaster'
            """).result.rows.isEmpty
        try ensureTemplate(admin)
        let ready = try marker(admin)
        let course = ready?.course
        let remade: Set = [Self.name, Self.gradingName]
        // Antes, porque o modelo pode ter outro nome ou outro lugar; depois, porque um papel com tabelas no banco
        // store só sai quando elas saem.
        try course?.restore(on: admin, ignoring: remade)
        try copyTemplate(to: Self.name, admin)
        try course?.restore(on: admin, ignoring: remade)
        try copyTemplate(to: Self.gradingName, admin)
        if restarts { try server.restart() }
        try check(tries: 20)
        return ready?.failures ?? [:]
    }

    /// O CREATE DATABASE do aluno copia o template1, que também é um banco em que se escreve e que se apaga.
    private func renewTemplate1(_ admin: PGConnection) throws {
        guard try exists("template0", admin) else {
            throw PGError(message: language.t("template0 is missing, and every new database comes from it.", "Falta o template0, e todo banco novo sai dele."))
        }
        if try exists("template1", admin) { try admin.execNow("ALTER DATABASE template1 IS_TEMPLATE false") }
        try drop("template1", admin)
        try admin.execNow("CREATE DATABASE template1 TEMPLATE template0 IS_TEMPLATE true")
        // Como o initdb o deixa.
        try admin.execNow("REVOKE CREATE, TEMPORARY ON DATABASE template1 FROM PUBLIC")
        try admin.execNow("COMMENT ON DATABASE template1 IS 'default template for new databases'")
    }

    /// Troca o banco dos corretores por uma cópia nova do modelo. Mesmo revertidas, as escritas
    /// de uma correção deixam páginas a mais nas tabelas, e o planner estima linhas pelo tamanho
    /// do arquivo: sem isso, os planos se afastam dos do guia conforme a pessoa usa o app.
    /// Com `before`, desfaz também o que o script mudou no servidor, fora do banco.
    public func renewGradingCopy(restoring before: ServerState? = nil) throws {
        let admin = try administrator()
        try before?.restore(on: admin)
        try ensureTemplate(admin)
        try copyTemplate(to: Self.gradingName, admin)
        try before?.restore(on: admin, ignoring: [Self.gradingName])
        if try !exists(Self.name, admin) { try copyTemplate(to: Self.name, admin) }
    }

    /// O modelo também é um banco do servidor, e um script pode tê-lo apagado.
    private func ensureTemplate(_ admin: PGConnection) throws {
        if try readyTemplate(admin) == nil { try buildTemplate(admin) { _, _ in } }
    }

    /// O modelo pronto, de volta ao nome dele se um script o trocou: montar outro leva mais de meio minuto.
    private func readyTemplate(_ admin: PGConnection) throws -> (failures: [String: String], course: ServerState)? {
        if let ready = try marker(admin) { return ready }
        let renamed = try admin.execNow("SELECT quote_ident(datname) FROM pg_database WHERE starts_with(shobj_description(oid, 'pg_database'), '\(templateMarker)|')").result.rows
        guard let name = renamed.first?.first ?? nil else { return nil }
        _ = try? admin.execNow("ALTER DATABASE \(name) RENAME TO \(Self.template)")
        return try marker(admin)
    }

    /// O servidor deixa entrar no banco store e na cópia das correções, e ainda tem as sessões que o app abriu: uma
    /// conexão só se dá por perdida depois que um comando falha nela.
    public func answers(keeping sessions: [Int32]) -> Bool {
        guard let c = try? connect("check"), (try? connectToGrade("check")) != nil,
              let rows = try? c.execNow("SELECT pid FROM pg_stat_activity").result.rows else { return false }
        return Set(sessions).isSubset(of: rows.compactMap { $0[0].flatMap(Int32.init) })
    }

    public func connect(_ purpose: String, database: String? = nil) throws -> PGConnection {
        try server.connect(database: database ?? Self.name, applicationName: "Learn Things · \(purpose)")
    }

    /// A conexão dos corretores, com os parâmetros do curso: um ALTER ROLE … SET ou um ALTER SYSTEM que o aluno gravou
    /// mudaria os planos, e uma resposta certa seria recusada.
    public func connectToGrade(_ purpose: String) throws -> PGConnection {
        try connectAsCourse(purpose, database: Self.gradingName)
    }

    private func connectAsCourse(_ purpose: String, database: String) throws -> PGConnection {
        let course = PostgresServer.settings.map { "('\($0.name)', '\($0.value)')" }.joined(separator: ", ")
        let rows = try server.administrator().execNow("""
            WITH course (name, value) AS (VALUES \(course)), changed AS (
              SELECT lower(split_part(entry, '=', 1)) AS name FROM pg_db_role_setting, unnest(setconfig) AS entry
              UNION SELECT lower(name) FROM pg_file_settings WHERE sourcefile LIKE '%/postgresql.auto.conf'
              UNION SELECT name FROM course
            )
            SELECT s.name, coalesce(c.value, (SELECT f.setting FROM pg_file_settings f WHERE lower(f.name) = lower(s.name)
                                              AND f.sourcefile NOT LIKE '%/postgresql.auto.conf' ORDER BY f.seqno DESC LIMIT 1), s.boot_val, '')
            FROM pg_settings s JOIN changed ON changed.name = lower(s.name) LEFT JOIN course c ON c.name = lower(s.name)
            WHERE s.context IN ('user', 'superuser') AND s.name <> 'TimeZone'
            """).result.rows
        return try server.connect(database: database, applicationName: "Learn Things · \(purpose)",
                                  options: rows.map { ($0[0] ?? "", $0[1] ?? "") } + [("role", "none")])
    }

    /// A conexão que cria e apaga os bancos, uma por vez no servidor inteiro. Quem fecha o app no meio
    /// da preparação deixa o servidor no ar terminando o `CREATE DATABASE`, que ainda não aparece em
    /// `pg_database`: a abertura seguinte tentava criar o mesmo banco e parava num 23505 cru. A trava
    /// é da sessão, e o servidor a solta quando percebe que o app anterior se foi.
    private func administrator() throws -> PGConnection {
        let admin = try server.administrator()
        try admin.execNow("SELECT pg_advisory_lock(\(Self.administrationLock))")
        return admin
    }

    private static let administrationLock = 7_105_116

    private func copyTemplate(to database: String, _ admin: PGConnection? = nil) throws {
        let admin = try admin ?? administrator()
        try drop(database, admin)
        // FILE_COPY copia os arquivos sem passar os ~350 MB pelo WAL.
        try admin.execNow("CREATE DATABASE \(database) TEMPLATE \(Self.template) STRATEGY FILE_COPY")
        try refreshWALRanges(in: database)
    }

    /// Os bancos de antes da mudança de nome ocupariam 350 MB cada um. Só saem se o modelo tem a marca do app: um banco
    /// `loja` que o aluno criou depois é dele.
    private func dropFormerDatabases(_ admin: PGConnection) throws {
        let template = Self.formerNames.last!
        guard try !admin.execNow("SELECT 1 FROM pg_database WHERE datname = '\(template)' AND shobj_description(oid, 'pg_database') ~ '^v[0-9]+:'").result.rows.isEmpty else { return }
        try admin.execNow("ALTER DATABASE \(template) IS_TEMPLATE false")
        for database in Self.formerNames { try drop(database, admin) }
    }

    private func exists(_ database: String, _ admin: PGConnection) throws -> Bool {
        try !admin.execNow("SELECT 1 FROM pg_database WHERE datname = '\(database)'").result.rows.isEmpty
    }

    /// Uma inscrição ou uma transação preparada (PREPARE TRANSACTION) impede o DROP DATABASE do banco dela, mesmo com
    /// FORCE, e sem este passo nenhuma cópia nova nasceria.
    private func drop(_ database: String, _ admin: PGConnection) throws {
        do { try admin.execNow("DROP DATABASE IF EXISTS \(database) WITH (FORCE)") } catch let e as PGError {
            guard e.code == "55006" else { throw e }
            try admin.execNow("ALTER DATABASE \(database) ALLOW_CONNECTIONS true CONNECTION LIMIT -1")
            // Num bloco, para a conexão fechar antes do segundo DROP.
            do {
                let inside = try server.administrator(database: database)
                let prepared = try inside.execNow("SELECT quote_literal(gid) FROM pg_prepared_xacts WHERE database = current_database()")
                for gid in prepared.result.rows.compactMap({ $0[0] }) { try inside.execNow("ROLLBACK PREPARED \(gid)") }
                let names = try inside.execNow("SELECT quote_ident(subname) FROM pg_subscription WHERE subdbid = (SELECT oid FROM pg_database WHERE datname = current_database())")
                for name in names.result.rows.compactMap({ $0[0] }) {
                    for command in ["ALTER SUBSCRIPTION \(name) DISABLE", "ALTER SUBSCRIPTION \(name) SET (slot_name = NONE)", "DROP SUBSCRIPTION \(name)"] { try inside.execNow(command) }
                }
            }
            try admin.execNow("DROP DATABASE IF EXISTS \(database) WITH (FORCE)")
        }
    }

    private var templateMarker: String { "v\(Self.buildVersion):\(info.fingerprint)" }

    /// Setups que gravam uma faixa de WAL conhecida (a partir de `pg_switch_wal()`) guardam LSNs
    /// que só valem enquanto aqueles segmentos existem. A cópia herda os LSNs do modelo, então a
    /// faixa é gravada de novo: esvazia as tabelas que ela preenche e repete os comandos.
    private func refreshWALRanges(in database: String, lockTimeout: String = "0") throws {
        let walSetups = info.setups.filter { $0.value.contains("pg_switch_wal()") }
        guard !walSetups.isEmpty else { return }
        let db = try server.administrator(database: database)
        try db.execNow("SET lock_timeout = '\(lockTimeout)'")
        let segment = try db.execNow("SELECT pg_walfile_name(pg_current_wal_insert_lsn())").result.rows.first?.first ?? nil
        for (schema, setup) in walSetups.sorted(by: { $0.key < $1.key }) {
            let statements = Self.statements(ofSetup: setup, schema: schema)
            guard let first = statements.firstIndex(where: { $0.contains("pg_switch_wal()") }) else { continue }
            let replay = statements[first...]
            let filled = Set(replay.compactMap(Self.insertTarget))
            guard !filled.isEmpty else { continue }
            let script = "TRUNCATE \(filled.sorted().joined(separator: ", "));\n" + replay.joined(separator: ";\n")
            let run = try ScriptRunner.run(db, script, searchPath: "\(schema), public", mode: .raw)
            if let e = run.error {
                throw PGError(
                    code: e.code,
                    message: language.t(
                        "Replaying WAL for \(schema) failed: \(e.message)",
                        "Regravar o WAL do \(schema) falhou: \(e.message)"
                    )
                )
            }
        }
        walSegments.withLock { $0[database] = segment }
    }

    /// Cada verificação gasta um segmento de WAL, e um script pesado gasta vários: depois de uns 17, o servidor já reciclou
    /// a faixa, e ler os LSNs dela dá 58P01. Quem roda um script pergunta antes; o arquivo no disco responde sem consulta.
    public func hasLostWALRanges(in database: String) -> Bool {
        guard let segment = walSegments.withLock({ $0[database] }) else { return false }
        return !FileManager.default.fileExists(atPath: server.dataDirectory.appending(path: "pg_wal/\(segment)").path)
    }

    /// Falha se o aluno apagou as tabelas da faixa ou as tem travadas noutra sessão.
    public func renewWALRanges(in database: String) throws {
        try refreshWALRanges(in: database, lockTimeout: "3s")
    }

    /// Os comandos do setup de um capítulo, com o `ANALYZE;` sem tabela limitado ao schema do
    /// capítulo e ao public. No guia original cada capítulo era preparado sozinho; aqui todos os
    /// schemas moram no mesmo banco, e um ANALYZE do banco inteiro apagava as estatísticas que
    /// outro capítulo deixou velhas de propósito (o capítulo 16 ensina com elas).
    static func statements(ofSetup setup: String, schema: String) -> [String] {
        SQLText.split(setup).flatMap { statement -> [String] in
            let bare = SQLText.stripComments(statement.text).trimmingCharacters(in: .whitespacesAndNewlines)
            func matches(_ pattern: String) -> Bool { bare.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil }
            guard matches(#"^(VACUUM\s+)?ANALYZE\b"#) else { return [statement.text] }
            guard matches(#"^ANALYZE\s*;?$"#) else { return wholeSample(statement.text, schema: schema) }
            return wholeSample("""
                DO $$
                DECLARE t regclass;
                BEGIN
                  FOR t IN SELECT c.oid FROM pg_class c
                           WHERE c.relnamespace IN ('\(schema)'::regnamespace, 'public'::regnamespace) AND c.relkind IN ('r', 'm', 'p')
                  LOOP EXECUTE 'ANALYZE ' || t; END LOOP;
                END $$
                """, schema: schema)
        }
    }

    /// O `ANALYZE` lendo a tabela inteira. Acima de 30 mil linhas ele sorteia uma amostra, e cada Mac montava
    /// o modelo com estatísticas um pouco diferentes: onde dois planos custam quase o mesmo, a solução
    /// oficial de um exercício passava num e era recusada noutro. O tamanho da amostra sai do maior alvo de
    /// estatística da tabela, então um objeto de estatísticas passageiro a aumenta sem mudar o que o
    /// `pg_stats` guarda de cada coluna (100 valores comuns, 100 faixas).
    ///
    /// Só nos capítulos em que isso acontece: do 13 em diante a amostra e o erro dela são assunto das aulas, e o
    /// 15 tem uma figura inteira sobre as estimativas que ela dá.
    private static func wholeSample(_ analyze: String, schema: String) -> [String] {
        guard ["c05", "c07", "c08"].contains(schema) else { return [analyze] }
        return ["""
        DO $$
        DECLARE t record;
        BEGIN
          FOR t IN SELECT c.oid, c.oid::regclass AS table_name,
                          (SELECT quote_ident(attname) FROM pg_attribute WHERE attrelid = c.oid AND attnum > 0 AND NOT attisdropped ORDER BY attnum LIMIT 1) AS column_name
                   FROM pg_class c
                   WHERE c.relnamespace IN ('\(schema)'::regnamespace, 'public'::regnamespace) AND c.relkind IN ('r', 'm')
                     AND pg_relation_size(c.oid) > 800000
          LOOP
            EXECUTE format('CREATE STATISTICS app_sample_%s ON (%s IS NULL) FROM %s', t.oid, t.column_name, t.table_name);
            EXECUTE format('ALTER STATISTICS app_sample_%s SET STATISTICS 10000', t.oid);
          END LOOP;
        END $$
        """, analyze, """
        DO $$
        DECLARE s record;
        BEGIN
          FOR s IN SELECT stxnamespace::regnamespace AS schema_name, stxname FROM pg_statistic_ext WHERE stxname LIKE 'app\\_sample\\_%'
          LOOP EXECUTE format('DROP STATISTICS %s.%I', s.schema_name, s.stxname); END LOOP;
        END $$
        """]
    }

    private static func insertTarget(_ statement: String) -> String? {
        let words = SQLText.stripComments(statement).split(whereSeparator: \.isWhitespace)
        guard words.count > 2, words[0].uppercased() == "INSERT", words[1].uppercased() == "INTO" else { return nil }
        return String(words[2].prefix { $0 != "(" })
    }

    @discardableResult
    private func buildTemplate(_ admin: PGConnection, progress: @Sendable (String, Double) -> Void) throws -> [String: String] {
        let lang = language
        progress(lang.t("Creating the \(Self.name) database", "Criando o banco \(Self.name)"), 0.02)
        if try exists(Self.template, admin) { try admin.execNow("ALTER DATABASE \(Self.template) IS_TEMPLATE false") }
        for database in [Self.name, Self.gradingName, Self.template] { try drop(database, admin) }
        try dropFormerDatabases(admin)
        try ServerState(admin).dropRoles(on: admin)
        let leftover = try ServerState(admin)
        // O template1 pode ter sobras de um script; o template0, não.
        try admin.execNow("CREATE DATABASE \(Self.template) TEMPLATE \(exists("template0", admin) ? "template0" : "template1")")
        var failures: [String: String] = [:]
        do {
            // Num bloco para a conexão fechar antes do COMMENT: um template não é copiado com gente conectada.
            // Com os parâmetros do curso: um default_statistics_target gravado pelo aluno ficaria nas estatísticas do modelo.
            let db = try connectAsCourse("template", database: Self.template)
            progress(lang.t("Installing extensions", "Instalando extensões"), 0.05)
            try check(ScriptRunner.run(db, info.bootstrap, mode: .raw), "bootstrap")
            progress(lang.t("Loading \(Self.name) data", "Carregando os dados do \(Self.name)"), 0.1)
            try check(ScriptRunner.run(db, info.seed, mode: .raw), "seed")
            let chapters = info.setups.keys.sorted { (Int($0.dropFirst()) ?? 0) < (Int($1.dropFirst()) ?? 0) }
            for (k, id) in chapters.enumerated() {
                let num = Int(id.dropFirst()) ?? 0
                progress(
                    lang.t("Preparing chapter \(num)", "Preparando o capítulo \(num)"),
                    0.15 + 0.8 * Double(k) / Double(max(chapters.count, 1))
                )
                try db.execNow("CREATE SCHEMA IF NOT EXISTS \(id)")
                let setup = Self.statements(ofSetup: info.setups[id] ?? "", schema: id).joined(separator: ";\n")
                let run = try ScriptRunner.run(db, setup, searchPath: "\(id), public", mode: .raw)
                if let e = run.error { failures[id] = e.message }
                _ = try? db.execNow("ROLLBACK")
            }
        }
        try admin.execNow("ALTER DATABASE \(Self.template) IS_TEMPLATE true")
        let course = try ServerState(admin).course(leftover: leftover, settings: PostgresServer.settings.map(\.name))
        let marker = [templateMarker, failures.keys.sorted().joined(separator: ","), String(decoding: try JSONEncoder().encode(course), as: UTF8.self)]
        try admin.execNow("COMMENT ON DATABASE \(Self.template) IS \(NestedTransaction.literal(marker.joined(separator: "|")))")
        return failures
    }

    private func check(_ run: ScriptRun, _ what: String) throws {
        if let e = run.error {
            throw PGError(
                code: e.code,
                message: language.t(
                    "Database \(what) failed at “\(run.errorStatement?.words ?? "")”: \(e.message)",
                    "O \(what) do banco falhou em “\(run.errorStatement?.words ?? "")”: \(e.message)"
                )
            )
        }
    }

    /// O que o modelo guarda no comentário dele: os capítulos que falharam e o estado do servidor quando ficou pronto.
    /// `nil` se não há modelo, ou se é de outra versão.
    private func marker(_ admin: PGConnection) throws -> (failures: [String: String], course: ServerState)? {
        let text = try admin.execNow("SELECT shobj_description(oid, 'pg_database') FROM pg_database WHERE datname = '\(Self.template)' AND datconnlimit <> -2").result.rows.first?.first ?? nil
        let parts = (text ?? "").split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0] == templateMarker, let course = try? JSONDecoder().decode(ServerState.self, from: Data(parts[2].utf8)) else { return nil }
        let failed = language.t("setup failed while creating the database", "o setup falhou ao criar o banco")
        return (Dictionary(uniqueKeysWithValues: parts[1].split(separator: ",").map { (String($0), failed) }), course)
    }
}
