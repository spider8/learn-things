import Foundation

/// What lives in the whole server, not in one database: deleting the copy a script ran in doesn't undo it.
///
/// The list is that of the catalogs the PostgreSQL 18 documentation calls shared
/// (`pg_class.relisshared`), plus the replication slots and `postgresql.auto.conf`, which are
/// files. Subscriptions (`pg_subscription`) go away with their database, in `StoreDatabase.drop`.
/// Left out are what a script writes to a file (`COPY … TO`), which PostgreSQL can't undo, the
/// role's password, which this server doesn't ask for, and the usage statistics.
public struct ServerState: Sendable, Equatable, Codable {
    public enum Kind: String, Sendable, Codable, CaseIterable {
        case role, setting, privilege, database, tablespace, slot
    }

    /// A fact about the server, with the command that removes it and the one that puts it back.
    struct Item: Hashable, Sendable, Codable {
        let kind: Kind
        let undo: String?
        let redo: String?
        /// The database it's about, when it's about one.
        let database: String?
        /// It came from initdb, or belongs to something that did.
        let isInitial: Bool
    }

    /// In the order they are undone: a role only goes after what depends on it.
    private(set) var items: [Item]
    /// Names by OID, which is what doesn't change on a RENAME.
    private var names: [String: String]

    public init(_ c: PGConnection) throws {
        items = try c.execNow(Self.itemsSQL).result.rows.map { row in
            Item(kind: Kind(rawValue: row[0] ?? "") ?? .role, undo: row[1], redo: row[2], database: row[3], isInitial: row[4] == "t")
        }
        names = [:]
        for row in try c.execNow(Self.namesSQL).result.rows { names[row[0] ?? ""] = row[1] }
    }

    /// A remade copy gets a new OID, and the server is still the same.
    public static func == (a: ServerState, b: ServerState) -> Bool { a.items == b.items }

    /// What changed from `before` to now.
    public func changes(since before: ServerState) -> Set<Kind> {
        Set(Set(items).symmetricDifference(before.items).map(\.kind))
    }

    /// The course state, read right after building the template: what the server already had before
    /// (`leftover`) and isn't from initdb or the app's settings came from the learner.
    func course(leftover: ServerState, settings: [String]) -> ServerState {
        var out = self
        let old = Set(leftover.items)
        out.items.removeAll { item in old.contains(item) && !item.isInitial && !settings.contains { item.undo == "ALTER SYSTEM RESET \($0)" } }
        return out
    }

    /// Only the roles someone created, so the new template is born without the old one's.
    func dropRoles(on admin: PGConnection) {
        for item in items where item.kind == .role && item.undo?.hasPrefix("REASSIGN") == true { _ = try? admin.execNow(item.undo!) }
    }

    /// Goes back to what it was. Whatever is still in use (a role that owns tables in another
    /// database) stays. `ignoring`: the databases the caller remakes on its own. `only`: one kind
    /// of change, and the rest stays.
    func restore(on admin: PGConnection, ignoring databases: Set<String> = [], only kind: Kind? = nil) throws {
        for (id, name) in try ServerState(admin).names where kind == nil {
            if let old = names[id], old != name { _ = try? admin.execNow("ALTER \(id.hasPrefix("role") ? "ROLE" : "DATABASE") \(name) RENAME TO \(old)") }
        }
        let applies = { (item: Item) in !databases.contains(item.database ?? "") && (kind == nil || item.kind == kind) }
        let now = try ServerState(admin).items.filter(applies)
        let wanted = items.filter(applies)
        let have = Set(now), want = Set(wanted)
        var commands: [String] = []
        for item in now where !want.contains(item) {
            // initdb's databases and tablespaces can't be recreated.
            guard let undo = item.undo, !(item.isInitial && undo.contains("DROP ")) else { continue }
            // A DROP DATABASE can't share a call with another command.
            commands += item.kind == .database ? undo.components(separatedBy: "\n") : [undo]
        }
        commands += wanted.reversed().filter { !have.contains($0) }.compactMap(\.redo)
        for command in commands { _ = try? admin.execNow(command) }
        if commands.contains(where: { $0.hasPrefix("ALTER SYSTEM") }) { try admin.execNow("SELECT pg_reload_conf()") }
    }

    private static let namesSQL = """
        SELECT 'role ' || oid, quote_ident(rolname) FROM pg_roles WHERE oid = 10 OR oid >= 16384
        UNION ALL SELECT 'database ' || oid, quote_ident(datname) FROM pg_database
        """

    /// A parameter's value as it is written in a SET. In name lists it already comes with each name
    /// quoted, and the list is pg_dump's (`variable_is_guc_list_quote`).
    private static func value(_ name: String, _ value: String) -> String {
        """
        CASE WHEN \(value) <> '' AND lower(\(name)) IN ('local_preload_libraries', 'search_path', 'session_preload_libraries',
                                                       'shared_preload_libraries', 'temp_tablespaces', 'unix_socket_directories')
             THEN \(value) ELSE quote_literal(\(value)) END
        """
    }

    private static let itemsSQL = """
        WITH config AS (
          SELECT CASE WHEN s.setrole = 0 AND s.setdatabase = 0 THEN 'ALTER ROLE ALL'
                      WHEN s.setrole = 0 THEN format('ALTER DATABASE %I', d.datname)
                      WHEN s.setdatabase = 0 THEN format('ALTER ROLE %I', pg_get_userbyid(s.setrole))
                      ELSE format('ALTER ROLE %I IN DATABASE %I', pg_get_userbyid(s.setrole), d.datname) END AS target,
                 d.datname, split_part(entry, '=', 1) AS name, substr(entry, strpos(entry, '=') + 1) AS value
          FROM pg_db_role_setting s LEFT JOIN pg_database d ON d.oid = s.setdatabase, unnest(s.setconfig) AS entry
        ), quoted AS (
          SELECT *, (SELECT string_agg(quote_ident(part), '.' ORDER BY n) FROM unnest(string_to_array(name, '.')) WITH ORDINALITY AS p(part, n)) AS parameter
          FROM config
        ), base AS (
          -- Os três do initdb, mesmo depois de apagados e criados de novo pelo app, com outro número.
          SELECT *, oid < 16384 OR datname IN ('postgres', 'template0', 'template1') AS initial FROM pg_database
        ), acl AS (
          SELECT format('DATABASE %I', datname) AS object, datname, initial, coalesce(datacl, acldefault('d', datdba)) AS acl FROM base
          UNION ALL SELECT format('TABLESPACE %I', spcname), NULL, oid < 16384, coalesce(spcacl, acldefault('t', spcowner)) FROM pg_tablespace
          UNION ALL SELECT 'PARAMETER ' || parname, NULL, false, paracl FROM pg_parameter_acl
        ), item (step, kind, undo, redo, datname, initial) AS (
          SELECT 1, 'slot', format('SELECT pg_drop_replication_slot(%L)', slot_name), NULL, NULL, false FROM pg_replication_slots
          UNION ALL SELECT 1, 'slot', format('SELECT pg_replication_origin_drop(%L)', roname), NULL, NULL, false FROM pg_replication_origin
          UNION ALL SELECT 2, 'database', format(E'ALTER DATABASE %1$I IS_TEMPLATE false\\nDROP DATABASE %1$I WITH (FORCE)', datname), NULL, datname, initial FROM base
          UNION ALL SELECT 3, 'database', NULL, format('ALTER DATABASE %I %s', datname, clause), datname, initial
                    FROM base, LATERAL (VALUES (format('OWNER TO %I', pg_get_userbyid(datdba))), ('ALLOW_CONNECTIONS ' || datallowconn),
                      ('CONNECTION LIMIT ' || datconnlimit), ('IS_TEMPLATE ' || datistemplate),
                      (format('SET TABLESPACE %I', (SELECT spcname FROM pg_tablespace t WHERE t.oid = dattablespace)))) AS c(clause)
          UNION ALL SELECT 4, 'setting', format('%s RESET %s', target, parameter), format('%s SET %s TO %s', target, parameter, \(value("name", "value"))), datname, false FROM quoted
          UNION ALL SELECT 4, 'setting', 'ALTER SYSTEM RESET ' || name, format('ALTER SYSTEM SET %s TO %s', name, \(value("name", "setting"))), NULL, false
                    FROM pg_file_settings WHERE sourcefile LIKE '%/postgresql.auto.conf'
          UNION ALL SELECT 5, 'privilege', format('REVOKE %s ON %s FROM %s CASCADE', privilege_type, object, who),
                           format('GRANT %s ON %s TO %s%s', privilege_type, object, who, CASE WHEN is_grantable THEN ' WITH GRANT OPTION' ELSE '' END), datname, initial
                    FROM acl, aclexplode(acl), LATERAL (SELECT CASE WHEN grantee = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(grantee)) END) AS w(who)
                    WHERE NOT (object LIKE 'PARAMETER %' AND grantee = 10)
          UNION ALL SELECT 6, 'role', format('REVOKE %I FROM %I GRANTED BY %I CASCADE', pg_get_userbyid(roleid), pg_get_userbyid(member), pg_get_userbyid(grantor)),
                           format('GRANT %I TO %I WITH ADMIN %s, INHERIT %s, SET %s GRANTED BY %I', pg_get_userbyid(roleid), pg_get_userbyid(member),
                                  admin_option, inherit_option, set_option, pg_get_userbyid(grantor)), NULL, oid < 16384
                    FROM pg_auth_members
          UNION ALL SELECT 7, 'tablespace', format('ALTER TABLESPACE %I RESET (%s)', spcname, split_part(o, '=', 1)), format('ALTER TABLESPACE %I SET (%s)', spcname, o), NULL, false
                    FROM pg_tablespace, unnest(spcoptions) AS o
          UNION ALL SELECT 8, 'tablespace', format('DROP TABLESPACE %I', spcname), NULL, NULL, oid < 16384 FROM pg_tablespace
          UNION ALL SELECT 9, 'role', format('COMMENT ON ROLE %I IS NULL', rolname), format('COMMENT ON ROLE %I IS %L', rolname, note), NULL, false
                    FROM pg_roles, LATERAL shobj_description(oid, 'pg_authid') AS d(note) WHERE note IS NOT NULL AND (oid = 10 OR oid >= 16384)
          UNION ALL SELECT 10, 'role', NULL, format('ALTER ROLE %I %s', rolname, concat_ws(' ',
                             CASE WHEN rolsuper THEN 'SUPERUSER' ELSE 'NOSUPERUSER' END, CASE WHEN rolinherit THEN 'INHERIT' ELSE 'NOINHERIT' END,
                             CASE WHEN rolcreaterole THEN 'CREATEROLE' ELSE 'NOCREATEROLE' END, CASE WHEN rolcreatedb THEN 'CREATEDB' ELSE 'NOCREATEDB' END,
                             CASE WHEN rolcanlogin THEN 'LOGIN' ELSE 'NOLOGIN' END, CASE WHEN rolreplication THEN 'REPLICATION' ELSE 'NOREPLICATION' END,
                             CASE WHEN rolbypassrls THEN 'BYPASSRLS' ELSE 'NOBYPASSRLS' END, 'CONNECTION LIMIT ' || rolconnlimit,
                             format('VALID UNTIL %L', coalesce(rolvaliduntil::text, 'infinity')))), NULL, oid < 16384
                    FROM pg_roles WHERE oid = 10 OR oid >= 16384
          UNION ALL SELECT 11, 'role', format('REASSIGN OWNED BY %1$I TO postgres; DROP OWNED BY %1$I; DROP ROLE %1$I', rolname), format('CREATE ROLE %I', rolname), NULL, false
                    FROM pg_roles WHERE oid >= 16384
        )
        SELECT kind, undo, redo, datname, initial FROM item ORDER BY step, coalesce(undo, redo)
        """
}
