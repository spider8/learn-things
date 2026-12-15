import AppKit
import Observation
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// O esquema da loja lido do catálogo: tamanhos e contagens ao vivo, e o detalhe de cada tabela
/// sob demanda. Tudo é descartado quando o banco loja é restaurado.
@MainActor
@Observable
final class SchemaBrowser {
    enum Tab: String, CaseIterable, Hashable {
        case tables
        case diagram

        func label(for lang: AppLanguage) -> String {
            switch self {
            case .tables: lang.t("Tables", "Tabelas")
            case .diagram: lang.t("Diagram", "Diagrama")
            }
        }
    }

    struct Stats: Sendable {
        let rows: Int
        let bytes: Int64
    }

    struct Column: Sendable, Hashable {
        let name: String
        let type: String
        let notNull: Bool
        let defaultValue: String?
    }

    struct Index: Sendable, Hashable {
        let name: String
        let definition: String
        let bytes: Int64
    }

    struct Constraint: Sendable, Hashable {
        let name: String
        let kind: String
        let definition: String
        /// Preenchido nas FKs de outras tabelas que apontam para esta.
        let from: String?
    }

    struct Detail: Sendable {
        let columns: [Column]
        let indexes: [Index]
        let constraints: [Constraint]
        let referencedBy: [Constraint]
    }

    var tab: Tab = .tables
    var selection: String? = "produtos"
    private(set) var stats: [String: Stats] = [:]
    private(set) var details: [String: Detail] = [:]
    private(set) var samples: [String: PGResult] = [:]
    private(set) var error: PGError?
    private(set) var loadingSample = false
    @ObservationIgnored private var generation = -1


    /// Lê contagens e tamanhos de todas as tabelas; se o banco foi restaurado, esquece o resto.
    func load(_ db: DatabaseService, tables: [String]) async {
        guard db.isReady else { return }
        if generation != db.generation {
            generation = db.generation
            details = [:]
            samples = [:]
            stats = [:]
        }
        let sql = tables.map { t in
            "SELECT '\(t)', count(*), pg_total_relation_size('public.\(t)') FROM public.\(t)"
        }
        .joined(separator: "\nUNION ALL\n")
        do {
            let rows = try await db.run { try $0.execNow(sql).result.rows }
            var next: [String: Stats] = [:]
            for row in rows {
                guard let name = row[0] else { continue }
                next[name] = Stats(rows: row[1].flatMap { Int($0) } ?? 0, bytes: row[2].flatMap { Int64($0) } ?? 0)
            }
            stats = next
            error = nil
        } catch {
            self.error = error as? PGError ?? PGError(message: error.localizedDescription)
        }
        if let selection { await loadDetail(selection, db) }
    }

    func loadDetail(_ table: String, _ db: DatabaseService) async {
        guard db.isReady, details[table] == nil else { return }
        let rel = "'public.\(table)'::regclass"
        do {
            let detail = try await db.run { c in
                let columns = try c.execNow("""
                    SELECT a.attname, format_type(a.atttypid, a.atttypmod), a.attnotnull, pg_get_expr(d.adbin, d.adrelid)
                    FROM pg_attribute a
                    LEFT JOIN pg_attrdef d ON d.adrelid = a.attrelid AND d.adnum = a.attnum
                    WHERE a.attrelid = \(rel) AND a.attnum > 0 AND NOT a.attisdropped
                    ORDER BY a.attnum
                    """).result.rows.map {
                    Column(name: $0[0] ?? "", type: $0[1] ?? "", notNull: $0[2] == "t", defaultValue: $0[3])
                }
                let indexes = try c.execNow("""
                    SELECT indexname, indexdef, pg_relation_size(format('%I.%I', schemaname, indexname)::regclass)
                    FROM pg_indexes
                    WHERE schemaname = 'public' AND tablename = '\(table)'
                    ORDER BY indexname
                    """).result.rows.map {
                    Index(name: $0[0] ?? "", definition: $0[1] ?? "", bytes: $0[2].flatMap { Int64($0) } ?? 0)
                }
                // Em PostgreSQL 18 os NOT NULL também viram linhas de pg_constraint (contype 'n'):
                // eles já aparecem na lista de colunas.
                let constraints = try c.execNow("""
                    SELECT conname, contype::text, pg_get_constraintdef(oid), NULL
                    FROM pg_constraint
                    WHERE conrelid = \(rel) AND contype <> 'n'
                    ORDER BY array_position(ARRAY['p', 'u', 'f', 'c', 'x'], contype::text), conname
                    """).result.rows
                let referencedBy = try c.execNow("""
                    SELECT conname, contype::text, pg_get_constraintdef(oid), conrelid::regclass::text
                    FROM pg_constraint
                    WHERE confrelid = \(rel) AND contype = 'f' AND conrelid <> confrelid
                    ORDER BY 4, 1
                    """).result.rows
                let read = { (rows: [[String?]]) in
                    rows.map { Constraint(name: $0[0] ?? "", kind: $0[1] ?? "", definition: $0[2] ?? "", from: $0[3]) }
                }
                return Detail(columns: columns, indexes: indexes, constraints: read(constraints), referencedBy: read(referencedBy))
            }
            details[table] = detail
        } catch {
            self.error = error as? PGError ?? PGError(message: error.localizedDescription)
        }
    }

    func loadSample(_ table: String, _ db: DatabaseService) async {
        guard db.isReady else { return }
        loadingSample = true
        defer { loadingSample = false }
        do {
            samples[table] = try await db.run { try $0.execNow("SELECT * FROM public.\(table) LIMIT 100").result }
        } catch {
            self.error = error as? PGError ?? PGError(message: error.localizedDescription)
        }
    }

    func hideSample(_ table: String) {
        samples[table] = nil
    }

    static func size(_ bytes: Int64, language: AppLanguage) -> String {
        bytes.formatted(.byteCount(style: .binary).locale(language.locale))
    }

    static func selectStatement(_ table: DatabaseInfo.Table) -> String {
        "SELECT " + table.columns.map(\.name).joined(separator: ", ") + "\nFROM " + table.name + "\nLIMIT 100;"
    }
}

/// "Esquema da loja": as tabelas com o detalhe da selecionada, ou o diagrama ER.
struct SchemaView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let lang = app.language
        @Bindable var browser = app.schemaBrowser
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScreenHeader(
                    title: lang.t("Store schema", "Esquema da loja"),
                    subtitle: lang.t(
                        "The \(app.info.storeTables.count) tables in the public schema, read from the loja database catalog.",
                        "As \(app.info.storeTables.count) tabelas do schema public, lidas do catálogo do banco loja."
                    )
                ) {
                    Picker(lang.t("View", "Vista"), selection: $browser.tab) {
                        ForEach(SchemaBrowser.Tab.allCases, id: \.self) { Text($0.label(for: lang)).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .controlSize(.small)
                    .labelsHidden()
                    .fixedSize()
                }
                if let error = browser.error {
                    ErrorBox(error: error)
                }
                switch browser.tab {
                case .tables:
                    // Na largura mínima da janela a lista ao lado espremia o detalhe até quebrar os
                    // nomes das colunas no meio: ali a lista vira um menu acima dele.
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 16) {
                            SchemaTableList(browser: browser, tables: app.info.storeTables)
                                .frame(width: 250)
                            tableDetail(browser)
                                .frame(minWidth: 440, idealWidth: 440, maxWidth: .infinity, alignment: .leading)
                        }
                        VStack(alignment: .leading, spacing: 14) {
                            Picker(lang.t("Table", "Tabela"), selection: $browser.selection) {
                                ForEach(app.info.storeTables) { Text($0.name).tag(Optional($0.name)) }
                            }
                            .pickerStyle(.menu)
                            .fixedSize()
                            tableDetail(browser)
                        }
                    }
                case .diagram:
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            LabelText(lang.t("Entity-relationship diagram", "Diagrama entidade-relacionamento"))
                            if let image = FigureImage.image(app.info.er, scheme: scheme) {
                                Image(nsImage: image)
                                    .resizable()
                                    .interpolation(.high)
                                    .aspectRatio(contentMode: .fit)
                                    .frame(maxWidth: .infinity)
                                    .accessibilityLabel(lang.t("Diagram of store tables and foreign keys between them", "Diagrama das tabelas da loja e das chaves estrangeiras entre elas"))
                            } else {
                                Text(lang.t("Could not render the diagram.", "Não foi possível desenhar o diagrama.")).foregroundStyle(Theme.secondary)
                            }
                            Text(lang.t("Arrows originate at the foreign key and point to the referenced table.", "As setas saem da chave estrangeira e apontam para a tabela referenciada."))
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.secondary)
                        }
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
            .frame(maxWidth: Theme.labMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .task(id: "\(app.language.rawValue)-\(app.db.generation)-\(app.db.isReady)") {
            await browser.load(app.db, tables: app.info.storeTables.map(\.name))
        }
        .task(id: browser.selection) {
            if let selection = browser.selection { await browser.loadDetail(selection, app.db) }
        }
        .motionSafeAnimation(.smooth, value: browser.tab)
    }
}

extension SchemaView {
    @ViewBuilder fileprivate func tableDetail(_ browser: SchemaBrowser) -> some View {
        let lang = app.language
        if let name = browser.selection, let table = app.info.storeTables.first(where: { $0.name == name }) {
            SchemaTableDetail(browser: browser, table: table)
        } else {
            EmptyState(
                symbol: "tablecells",
                title: lang.t("Select a table", "Escolha uma tabela"),
                message: lang.t("Columns, indexes, constraints, and a data sample appear here.", "Colunas, índices, constraints e uma amostra dos dados aparecem aqui.")
            )
                .frame(minHeight: 240)
        }
    }
}

private struct SchemaTableList: View {
    /// Em inglês as tabelas continuam com o nome em português (o SQL do guia usa esses nomes); a
    /// lista diz o que cada uma guarda.
    static let meaning = [
        "avaliacoes": "reviews", "categorias": "categories", "clientes": "customers", "funcionarios": "employees",
        "itens_pedido": "order items", "pagamentos": "payments", "pedidos": "orders", "produtos": "products",
    ]

    @Environment(\.appLanguage) private var lang
    @Bindable var browser: SchemaBrowser
    let tables: [DatabaseInfo.Table]

    var body: some View {
        Card(padding: 6) {
            VStack(spacing: 2) {
                ForEach(tables) { table in
                    let selected = browser.selection == table.name
                    let stats = browser.stats[table.name]
                    Button {
                        browser.selection = table.name
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "tablecells")
                                .font(.system(size: 12))
                                .foregroundStyle(selected ? Theme.link : Theme.secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(table.name)
                                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(Theme.text)
                                let rowsText = Numbers.integer(stats?.rows ?? table.rows, language: lang)
                                if lang == .en, let meaning = Self.meaning[table.name] {
                                    Text(meaning)
                                        .font(.system(size: 11))
                                        .foregroundStyle(Theme.secondary)
                                }
                                Text(lang.t("\(rowsText) rows · \(table.columns.count) columns", "\(rowsText) linhas · \(table.columns.count) colunas"))
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.secondary)
                                    .monospacedDigit()
                                    .lineLimit(1)
                            }
                            .layoutPriority(1)
                            Spacer(minLength: 4)
                            if let stats {
                                Text(SchemaBrowser.size(stats.bytes, language: lang))
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.secondary)
                                    .monospacedDigit()
                                    .fixedSize()
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(selected ? Theme.selection : .clear,
                                    in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }
}

private struct SchemaTableDetail: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let browser: SchemaBrowser
    let table: DatabaseInfo.Table

    var body: some View {
        let lang = app.language
        let detail = browser.details[table.name]
        let stats = browser.stats[table.name]
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(table.name).font(Theme.scaled(18, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                if let stats {
                    let rows = Numbers.integer(stats.rows, language: lang)
                    Text(lang.t("\(rows) rows · \(SchemaBrowser.size(stats.bytes, language: lang)) with indexes and TOAST", "\(rows) linhas · \(SchemaBrowser.size(stats.bytes, language: lang)) com índices e TOAST"))
                        .font(Theme.scaled(12, scale: scale))
                        .foregroundStyle(Theme.secondary)
                        .monospacedDigit()
                }
                Spacer()
                if browser.samples[table.name] == nil {
                    Button {
                        Task { await browser.loadSample(table.name, app.db) }
                    } label: {
                        Label(lang.t("View data", "Ver dados"), systemImage: "eye")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(browser.loadingSample || !app.db.isReady)
                }
            }

            if let sample = browser.samples[table.name] {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            LabelText(lang.t("Data · first \(sample.rows.count) rows", "Dados · primeiras \(sample.rows.count) linhas"))
                            Spacer()
                            Button(lang.t("Hide", "Esconder")) { browser.hideSample(table.name) }
                                .buttonStyle(.link)
                                .font(Theme.scaled(12, scale: scale))
                        }
                        ResultGrid(result: sample, total: sample.rows.count, maxRows: 100, maxHeight: 340)
                    }
                }
            }

            if let detail {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        LabelText(lang.t("Columns", "Colunas"))
                        columns(detail.columns)
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        LabelText(lang.t("Indexes", "Índices"))
                        if detail.indexes.isEmpty {
                            empty(lang.t("No indexes.", "Nenhum índice."))
                        }
                        ForEach(detail.indexes, id: \.name) { index in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(index.name).font(Theme.scaled(12, scale: scale, weight: .semibold, design: .monospaced))
                                    Spacer()
                                    Text(SchemaBrowser.size(index.bytes, language: lang))
                                        .font(Theme.scaled(11, scale: scale))
                                        .foregroundStyle(Theme.secondary)
                                        .monospacedDigit()
                                        .frame(minWidth: 56, alignment: .trailing)
                                }
                                Text(CodePalette.attributed(index.definition, size: max(11 * scale, Theme.minimumSize)))
                                    .textSelection(.enabled)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .well()
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        LabelText("Constraints")
                        if detail.constraints.isEmpty {
                            empty(lang.t("No constraints other than NOT NULL.", "Nenhuma constraint além de NOT NULL."))
                        }
                        ForEach(detail.constraints, id: \.name) { constraint($0) }
                        if !detail.referencedBy.isEmpty {
                            LabelText(lang.t("Referenced by", "Referenciada por"))
                                .padding(.top, 6)
                            ForEach(detail.referencedBy, id: \.name) { constraint($0) }
                        }
                    }
                }
            } else if !app.db.isReady {
                Card { DatabaseWaitingState(db: app.db) }
            } else {
                ProgressView()
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, minHeight: 120)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Tabela de colunas com faixa inteira por linha (evita a zebra retalhada do GridRow).
    private func columns(_ columns: [SchemaBrowser.Column]) -> some View {
        let lang = app.language
        let keys = Dictionary(table.columns.map { ($0.name, $0.key) }, uniquingKeysWith: { a, _ in a })
        let factor = min(scale, 1.35)
        // A chave ganhou largura para "FK" e o destino em duas linhas. Na janela mínima o padrão
        // fica com o que sobra: "preco_unitario", "numeric(10,2)" e '{}'::text[] cabem inteiros.
        let colW = 104 * factor
        let typeW = 100 * factor
        let nullW = 48 * factor
        let keyW = 74 * factor
        let defaultW = 86 * factor

        let tableContent = VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(lang.t("column", "coluna")).frame(width: colW, alignment: .leading)
                Text(lang.t("type", "tipo")).frame(width: typeW, alignment: .leading)
                Text(lang.t("nullable", "nulo")).frame(width: nullW, alignment: .leading)
                Text(lang.t("key", "chave")).frame(width: keyW, alignment: .leading)
                Text(lang.t("default", "padrão")).frame(minWidth: defaultW, maxWidth: .infinity, alignment: .leading)
            }
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold))
            .foregroundStyle(Theme.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)

            Divider().overlay(Theme.hairline)

            ForEach(Array(columns.enumerated()), id: \.offset) { i, column in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(column.name)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: keys[column.name]?.contains("PK") == true ? .bold : .regular, design: .monospaced))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(width: colW, alignment: .leading)
                    Text(column.type)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, design: .monospaced))
                        .foregroundStyle(TokenPalette.type)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(width: typeW, alignment: .leading)
                    Text(column.notNull ? lang.t("no", "não") : lang.t("yes", "sim"))
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                        .foregroundStyle(column.notNull ? Theme.secondary : Theme.warn)
                        .frame(width: nullW, alignment: .leading)
                    key(keys[column.name] ?? "")
                        .frame(width: keyW, alignment: .leading)
                    Text(column.defaultValue ?? "")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(minWidth: defaultW, maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    i.isMultiple(of: 2) ? Color.clear : Theme.stripe,
                    in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                )
            }
        }
        .textSelection(.enabled)

        return Group {
            if scale > 1.2 {
                ScrollView(.horizontal) {
                    tableContent.frame(minWidth: colW + typeW + nullW + keyW + defaultW + 48)
                }
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .horizontalScrollCue()
            } else {
                tableContent
            }
        }
    }

    /// "FK → categorias" em duas linhas: o tipo da chave em cima e o destino embaixo, menor.
    private func key(_ text: String) -> some View {
        let parts = text.components(separatedBy: " → ")
        return VStack(alignment: .leading, spacing: 1) {
            Text(parts[0])
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                .foregroundStyle(Theme.link)
                .lineLimit(1)
            if parts.count > 1 {
                Text("→ " + parts[1])
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .help(text)
    }

    private func constraint(_ c: SchemaBrowser.Constraint) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(Self.kindName(c.kind))
                .font(Theme.label())
                .tracking(0.8)
                .foregroundStyle(Self.kindColor(c.kind))
                .frame(width: 58, alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
                Text(c.from.map { "\($0) · \(c.name)" } ?? c.name)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                Text(CodePalette.attributed(c.definition, size: 12))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .well()
    }

    private func empty(_ text: String) -> some View {
        Text(text).font(.system(size: 12)).foregroundStyle(Theme.secondary)
    }

    private static func kindName(_ kind: String) -> String {
        switch kind {
        case "p": "PK"
        case "u": "UNIQUE"
        case "f": "FK"
        case "c": "CHECK"
        case "x": "EXCLUDE"
        case "t": "TRIGGER"
        default: kind.uppercased()
        }
    }

    private static func kindColor(_ kind: String) -> Color {
        switch kind {
        case "p": TokenPalette.number
        case "f": TokenPalette.identifier
        case "u": TokenPalette.type
        default: TokenPalette.keyword
        }
    }
}

/// O painel da direita: o banco em resumo e atalhos para a tabela escolhida.
struct SchemaInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale
    @State private var copied = false

    var body: some View {
        let lang = app.language
        let browser = app.schemaBrowser
        let tables = app.info.storeTables
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 4) {
                    LabelText(lang.t("Lab", "Laboratório"), color: Catalog.lab)
                    Text(lang.t("Store schema", "Esquema da loja"))
                        .font(Theme.panelTitle(scale))
                        .foregroundStyle(Theme.text)
                }
                section(lang.t("Database", "Banco")) {
                    VStack(alignment: .leading, spacing: 8) {
                        fact(lang.t("Name", "Nome"), StoreDatabase.name)
                        fact(lang.t("Server", "Servidor"), app.db.statusText)
                        fact(lang.t("Tables", "Tabelas"), lang.t("\(tables.count) in public", "\(tables.count) em public"))
                        if !browser.stats.isEmpty {
                            fact(lang.t("Rows", "Linhas"), Numbers.integer(browser.stats.values.map(\.rows).reduce(0, +), language: lang))
                            fact(lang.t("Size", "Tamanho"), SchemaBrowser.size(browser.stats.values.map(\.bytes).reduce(0, +), language: lang))
                        }
                    }
                }

                if let name = browser.selection, let table = tables.first(where: { $0.name == name }) {
                    section(lang.t("Table \(table.name)", "Tabela \(table.name)")) {
                        CodeBlock(code: SchemaBrowser.selectStatement(table))
                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(SchemaBrowser.selectStatement(table), forType: .string)
                            copied = true
                        } label: {
                            Label(copied ? lang.t("Copied", "Copiado") : lang.t("Copy SELECT", "Copiar SELECT"), systemImage: copied ? "checkmark" : "doc.on.doc")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .task(id: copied) {
                            guard copied else { return }
                            try? await Task.sleep(for: .seconds(1.5))
                            copied = false
                        }
                    }
                }

                section(lang.t("Extensions", "Extensões")) {
                    Text(app.info.extensions.joined(separator: ", "))
                        .font(Theme.scaled(12, scale: scale, design: .monospaced))
                        .foregroundStyle(Theme.prose)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }

                section(lang.t("Chapter schemas", "Schemas dos capítulos")) {
                    Text(lang.t(
                        "Chapters with their own tables run in their own schema, with loja (public) right behind in search_path.",
                        "Capítulos com tabelas próprias rodam no schema deles, com a loja (public) atrás no search_path."
                    ))
                        .font(Theme.scaled(12, scale: scale))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(chapterSchemas, id: \.self) { id in
                            Button {
                                nav.go(.chapter(id))
                            } label: {
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text(id)
                                        .font(Theme.scaled(12, scale: scale, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(Theme.link)
                                    Text(app.guide.chapter(id: id)?.title ?? "")
                                        .font(Theme.scaled(12, scale: scale))
                                        .foregroundStyle(Theme.prose)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }

    private var chapterSchemas: [String] {
        app.info.setups.keys.sorted { (Int($0.dropFirst()) ?? 0) < (Int($1.dropFirst()) ?? 0) }
    }

    private func fact(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(Theme.scaled(12, scale: scale)).foregroundStyle(Theme.secondary)
            Spacer(minLength: 12)
            Text(value).font(Theme.scaled(12, scale: scale, weight: .medium)).foregroundStyle(Theme.text).monospacedDigit()
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LabelText(title)
            content()
        }
    }
}
