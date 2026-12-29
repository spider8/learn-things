import Foundation
import LearnCore

/// O banco "loja" do guia. Na primeira vez, cria `loja_modelo` com extensões, seed e os schemas
/// de todos os capítulos (c02, c03…), e marca como template. Os bancos de uso são cópias dele
/// (FILE_COPY, meio segundo): `loja`, onde a pessoa roda exemplos e consultas, e `loja_correcao`,
/// onde os corretores rodam. Restaurar um banco é apagar a cópia e copiar de novo.
public final class StoreDatabase: Sendable {
    public static let name = "loja"
    public static let gradingName = "loja_correcao"
    public static let template = "loja_modelo"
    /// Sobe quando muda o jeito de montar o modelo, para os bancos antigos serem refeitos.
    static let buildVersion = 7

    public let server: PostgresServer
    public let info: DatabaseInfo
    /// Só para as mensagens de progresso e de erro.
    public let language: AppLanguage

    public init(server: PostgresServer, info: DatabaseInfo, language: AppLanguage = .en) {
        self.server = server
        self.info = info
        self.language = language
    }

    /// Sobe o servidor e garante o modelo e a cópia. `progress` recebe o passo e a fração feita.
    /// Devolve os capítulos cujo setup falhou (o resto do guia funciona sem eles).
    @discardableResult
    public func prepare(progress: @Sendable (String, Double) -> Void = { _, _ in }) throws -> [String: String] {
        let lang = language
        progress(lang.t("Starting PostgreSQL", "Iniciando o PostgreSQL"), 0)
        try server.start()
        let admin = try administrator()
        let marker = try admin.execNow("""
            SELECT shobj_description(oid, 'pg_database') FROM pg_database WHERE datname = '\(Self.template)'
            """).result.rows.first?.first ?? nil
        let current = marker?.hasPrefix(templateMarker) == true
        let failures = current ? decodeFailures(marker ?? "") : try buildTemplate(admin, progress: progress)
        let dbExists = try admin.execNow("SELECT 1 FROM pg_database WHERE datname = '\(Self.name)'").result.rows.count == 1
        if !current || !dbExists {
            progress(lang.t("Copying the \(Self.name) database", "Copiando o banco \(Self.name)"), 0.97)
            try copyTemplate(to: Self.name, admin)
        } else {
            try refreshWALRanges(in: Self.name)
        }
        try copyTemplate(to: Self.gradingName, admin)
        progress(lang.t("Ready", "Pronto"), 1)
        return failures
    }

    /// Volta o banco loja ao estado original.
    public func reset() throws {
        try copyTemplate(to: Self.name)
    }

    /// Troca o banco dos corretores por uma cópia nova do modelo. Mesmo revertidas, as escritas
    /// de uma correção deixam páginas a mais nas tabelas, e o planner estima linhas pelo tamanho
    /// do arquivo: sem isso, os planos se afastam dos do guia conforme a pessoa usa o app.
    /// Com `before`, desfaz também o que o script mudou no servidor, fora do banco.
    public func renewGradingCopy(restoring before: ServerState? = nil) throws {
        let admin = try administrator()
        try copyTemplate(to: Self.gradingName, admin)
        if let before { try before.restore(on: admin) }
    }

    public func connect(_ purpose: String, database: String? = nil) throws -> PGConnection {
        try server.connect(database: database ?? Self.name, applicationName: "Learn Things · \(purpose)")
    }

    /// A conexão que cria e apaga os bancos, uma por vez no servidor inteiro. Quem fecha o app no meio
    /// da preparação deixa o servidor no ar terminando o `CREATE DATABASE`, que ainda não aparece em
    /// `pg_database`: a abertura seguinte tentava criar o mesmo banco e parava num 23505 cru. A trava
    /// é da sessão, e o servidor a solta quando percebe que o app anterior se foi.
    private func administrator() throws -> PGConnection {
        let admin = try server.connect(database: "postgres", applicationName: "Learn Things · admin")
        try admin.execNow("SELECT pg_advisory_lock(\(Self.administrationLock))")
        return admin
    }

    private static let administrationLock = 7_105_116

    private func copyTemplate(to database: String, _ admin: PGConnection? = nil) throws {
        let admin = try admin ?? administrator()
        try admin.execNow("DROP DATABASE IF EXISTS \(database) WITH (FORCE)")
        // FILE_COPY copia os arquivos sem passar os ~350 MB pelo WAL.
        try admin.execNow("CREATE DATABASE \(database) TEMPLATE \(Self.template) STRATEGY FILE_COPY")
        try refreshWALRanges(in: database)
    }

    private var templateMarker: String { "v\(Self.buildVersion):\(info.fingerprint)" }

    /// Setups que gravam uma faixa de WAL conhecida (a partir de `pg_switch_wal()`) guardam LSNs
    /// que só valem enquanto aqueles segmentos existem. A cópia herda os LSNs do modelo, então a
    /// faixa é gravada de novo: esvazia as tabelas que ela preenche e repete os comandos.
    private func refreshWALRanges(in database: String) throws {
        let walSetups = info.setups.filter { $0.value.contains("pg_switch_wal()") }
        guard !walSetups.isEmpty else { return }
        let db = try connect("setup", database: database)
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
          FOR t IN SELECT c.oid, c.oid::regclass AS tabela,
                          (SELECT quote_ident(attname) FROM pg_attribute WHERE attrelid = c.oid AND attnum > 0 AND NOT attisdropped ORDER BY attnum LIMIT 1) AS coluna
                   FROM pg_class c
                   WHERE c.relnamespace IN ('\(schema)'::regnamespace, 'public'::regnamespace) AND c.relkind IN ('r', 'm')
                     AND pg_relation_size(c.oid) > 800000
          LOOP
            EXECUTE format('CREATE STATISTICS app_amostra_%s ON (%s IS NULL) FROM %s', t.oid, t.coluna, t.tabela);
            EXECUTE format('ALTER STATISTICS app_amostra_%s SET STATISTICS 10000', t.oid);
          END LOOP;
        END $$
        """, analyze, """
        DO $$
        DECLARE s record;
        BEGIN
          FOR s IN SELECT stxnamespace::regnamespace AS esquema, stxname FROM pg_statistic_ext WHERE stxname LIKE 'app\\_amostra\\_%'
          LOOP EXECUTE format('DROP STATISTICS %s.%I', s.esquema, s.stxname); END LOOP;
        END $$
        """]
    }

    private static func insertTarget(_ statement: String) -> String? {
        let words = SQLText.stripComments(statement).split(whereSeparator: \.isWhitespace)
        guard words.count > 2, words[0].uppercased() == "INSERT", words[1].uppercased() == "INTO" else { return nil }
        return String(words[2].prefix { $0 != "(" })
    }

    private func buildTemplate(_ admin: PGConnection, progress: @Sendable (String, Double) -> Void) throws -> [String: String] {
        let lang = language
        progress(lang.t("Creating the \(Self.name) database", "Criando o banco \(Self.name)"), 0.02)
        if try admin.execNow("SELECT 1 FROM pg_database WHERE datname = '\(Self.template)'").result.rows.count == 1 {
            try admin.execNow("ALTER DATABASE \(Self.template) IS_TEMPLATE false")
            try admin.execNow("DROP DATABASE \(Self.template) WITH (FORCE)")
        }
        try admin.execNow("CREATE DATABASE \(Self.template)")
        var failures: [String: String] = [:]
        do {
            // Num bloco para a conexão fechar antes do COMMENT: um template não é copiado com gente conectada.
            let db = try server.connect(database: Self.template, applicationName: "Learn Things · setup")
            progress(lang.t("Installing extensions", "Instalando extensões"), 0.05)
            try check(ScriptRunner.run(db, info.bootstrap, mode: .raw), "bootstrap")
            progress(lang.t("Loading \(Self.name) data", "Carregando os dados da \(Self.name)"), 0.1)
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
        let marker = templateMarker + (failures.isEmpty ? "" : "|" + failures.keys.sorted().joined(separator: ","))
        try admin.execNow("COMMENT ON DATABASE \(Self.template) IS '\(marker)'")
        try admin.execNow("ALTER DATABASE \(Self.template) IS_TEMPLATE true")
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

    private func decodeFailures(_ marker: String) -> [String: String] {
        guard let bar = marker.firstIndex(of: "|") else { return [:] }
        let msg = language.t("setup failed while creating the database", "o setup falhou ao criar o banco")
        return Dictionary(uniqueKeysWithValues: marker[marker.index(after: bar)...].split(separator: ",").map { (String($0), msg) })
    }
}

/// O que um script grava no servidor inteiro, e não no banco em que rodou: apagar a cópia não desfaz.
public struct ServerState: Sendable, Equatable {
    private var roles: Set<String> = []
    private var databases: Set<String> = []
    private var slots: Set<String> = []
    /// O que o ALTER SYSTEM deixou escrito em postgresql.auto.conf.
    private var settings: [String: String] = [:]

    public init(_ c: PGConnection) throws {
        func names(_ sql: String) throws -> Set<String> { Set(try c.execNow(sql).result.rows.compactMap { $0[0] }) }
        roles = try names("SELECT rolname FROM pg_roles")
        databases = try names("SELECT datname FROM pg_database")
        slots = try names("SELECT slot_name FROM pg_replication_slots")
        for row in try c.execNow("SELECT name, setting FROM pg_file_settings WHERE sourcefile LIKE '%/postgresql.auto.conf'").result.rows {
            if let name = row[0] { settings[name] = row[1] ?? "" }
        }
    }

    /// Volta ao que era. A cópia já foi apagada, então nada mais depende dos papéis que nasceram nela.
    func restore(on admin: PGConnection) throws {
        let now = try ServerState(admin)
        guard now != self else { return }
        func quoted(_ name: String) -> String { "\"" + name.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        func literal(_ text: String) -> String { "'" + text.replacingOccurrences(of: "'", with: "''") + "'" }
        for slot in now.slots.subtracting(slots) { _ = try? admin.execNow("SELECT pg_drop_replication_slot(\(literal(slot)))") }
        for database in now.databases.subtracting(databases) { _ = try? admin.execNow("DROP DATABASE \(quoted(database)) WITH (FORCE)") }
        for role in now.roles.subtracting(roles) { _ = try? admin.execNow("DROP ROLE \(quoted(role))") }
        guard now.settings != settings else { return }
        for name in now.settings.keys where settings[name] == nil { _ = try? admin.execNow("ALTER SYSTEM RESET \(name)") }
        for (name, value) in settings where now.settings[name] != value { _ = try? admin.execNow("ALTER SYSTEM SET \(name) = \(literal(value))") }
        try admin.execNow("SELECT pg_reload_conf()")
    }
}
