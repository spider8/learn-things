import AppKit
import Observation
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// O esquema da loja, ou o de um capítulo com tabelas próprias, lido do catálogo: tamanhos e
/// contagens ao vivo, e o detalhe de cada tabela sob demanda. Tudo é descartado quando o banco loja
/// é restaurado ou outro schema é escolhido.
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

    static let store = "public"

    var tab: Tab = .tables
    /// O schema mostrado: `public`, com a loja, ou o de um capítulo (`c03`).
    private(set) var schema = SchemaBrowser.store
    var selection: String? = "produtos"
    /// `nil` enquanto o catálogo não foi lido.
    private(set) var tables: [SchemaCatalog.Table]?
    private(set) var diagram: SchemaDiagram?
    private(set) var details: [String: SchemaCatalog.Detail] = [:]
    private(set) var samples: [String: PGResult] = [:]
    private(set) var error: PGError?
    private(set) var loadingSample = false
    @ObservationIgnored private var generation = -1

    var selected: SchemaCatalog.Table? { tables?.first { $0.name == selection } }

    func show(_ schema: String) {
        guard schema != self.schema else { return }
        self.schema = schema
        selection = schema == Self.store ? "produtos" : nil
        forget()
    }

    private func forget() {
        tables = nil
        diagram = nil
        details = [:]
        samples = [:]
        error = nil
    }

    /// O que uma leitura do catálogo traz de um schema.
    struct Reading: Sendable {
        let tables: [SchemaCatalog.Table], diagram: SchemaDiagram

        init(_ c: PGConnection, schema: String) throws {
            tables = try SchemaCatalog.tables(c, schema: schema)
            diagram = try SchemaCatalog.diagram(c, schema: schema)
        }
    }

    func take(_ found: Reading) {
        tables = found.tables
        diagram = found.diagram
        details = [:] // o editor pode ter mudado as tabelas desde a última visita
        if selected == nil { selection = found.tables.first?.name }
        error = nil
    }

    /// Lê as tabelas do schema; se o banco foi restaurado, esquece o resto.
    func load(_ db: DatabaseService) async {
        guard db.isReady else { return }
        if generation != db.generation {
            generation = db.generation
            forget()
        }
        let schema = schema
        do {
            let found = try await db.run { try Reading($0, schema: schema) }
            guard schema == self.schema else { return }
            take(found)
        } catch {
            report(error, from: schema)
        }
        if let selection { await loadDetail(selection, db) }
    }

    func loadDetail(_ table: String, _ db: DatabaseService) async {
        let schema = schema
        guard db.isReady, tables?.contains(where: { $0.name == table }) == true, details[table] == nil else { return }
        do {
            let detail = try await db.run { try SchemaCatalog.detail($0, schema: schema, table: table) }
            if schema == self.schema { details[table] = detail }
        } catch {
            report(error, from: schema)
        }
    }

    func loadSample(_ table: String, _ db: DatabaseService) async {
        guard db.isReady else { return }
        let schema = schema
        loadingSample = true
        defer { loadingSample = false }
        do {
            let sample = try await db.run { try SchemaCatalog.sample($0, schema: schema, table: table) }
            if schema == self.schema { samples[table] = sample }
        } catch {
            report(error, from: schema)
        }
    }

    private func report(_ error: Error, from schema: String) {
        guard schema == self.schema else { return }
        self.error = error as? PGError ?? PGError(message: error.localizedDescription)
    }

    func hideSample(_ table: String) {
        samples[table] = nil
    }

    static func size(_ bytes: Int64, language: AppLanguage) -> String {
        bytes.formatted(.byteCount(style: .binary).locale(language.locale))
    }
}

/// "Esquema da loja": as tabelas com o detalhe da selecionada, ou o diagrama ER.
struct SchemaView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.colorScheme) private var scheme
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    @State private var position = ScrollPosition(edge: .top)

    var body: some View {
        let lang = app.language
        @Bindable var browser = app.schemaBrowser
        // As que o aluno criou em public entram na lista, e na conta.
        let count = browser.tables?.count ?? app.info.storeTables.count
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScreenHeader(
                    title: lang.t("Store schema", "Esquema da loja"),
                    subtitle: browser.schema == SchemaBrowser.store
                        ? lang.t(
                            "The \(lang.many(count, "table", "tables", "tabela", "tabelas")) in the public schema, read from the loja database catalog. Names and data are in Portuguese; the English meaning is beside each one.",
                            "As \(count) tabelas do schema public, lidas do catálogo do banco loja."
                        )
                        : lang.t(
                            "The tables that belong to one chapter, in the schema \(browser.schema) of the loja database.",
                            "As tabelas próprias de um capítulo, no schema \(browser.schema) do banco loja."
                        )
                ) {
                    Picker(lang.t("View", "Vista"), selection: $browser.tab) {
                        ForEach(SchemaBrowser.Tab.allCases, id: \.self) { Text($0.label(for: lang)).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .figureControls()
                    .labelsHidden()
                    .fixedSize()
                }
                schemaPicker(browser)
                if let error = browser.error {
                    ErrorBox(error: error)
                }
                switch browser.tab {
                case .tables:
                    tables(browser)
                case .diagram:
                    diagram(browser)
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
            .frame(maxWidth: Theme.labMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .task(id: "\(browser.schema)-\(app.db.generation)-\(app.db.isReady)") {
            await browser.load(app.db)
        }
        .task(id: browser.selection) {
            if let selection = browser.selection { await browser.loadDetail(selection, app.db) }
        }
        .scrollPosition($position)
        // Uma tabela clicada embaixo no diagrama abria com o começo do detalhe acima da borda.
        .onChange(of: browser.tab) { position.scrollTo(edge: .top) }
        .motionSafeAnimation(.smooth, value: browser.tab)
    }
}

extension SchemaView {
    private func schemaPicker(_ browser: SchemaBrowser) -> some View {
        let lang = app.language
        return Picker(lang.t("Tables from", "Tabelas de"), selection: Binding { browser.schema } set: { browser.show($0) }) {
            Text(lang.t("The store (public)", "Loja (public)")).tag(SchemaBrowser.store)
            Divider()
            ForEach(app.chaptersWithTables) { chapter in
                Text(lang.t("Chapter \(chapter.num): \(chapter.title) (\(chapter.id))", "Capítulo \(chapter.num): \(chapter.title) (\(chapter.id))"))
                    .tag(chapter.id)
            }
        }
        .pickerStyle(.menu)
        // Num `fixedSize`, o menu tem a largura do título de capítulo mais comprido e alarga a tela.
        .frame(maxWidth: 460, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func diagram(_ browser: SchemaBrowser) -> some View {
        let lang = app.language
        if let diagram = browser.diagram {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    LabelText(lang.t("Entity-relationship diagram", "Diagrama entidade-relacionamento"))
                    SchemaDiagramView(diagram: diagram) { table in
                        browser.selection = table
                        browser.tab = .tables
                    }
                    Text(diagram.links.isEmpty
                        ? lang.t("No table here has a foreign key. Click a table to see its details.",
                                 "Nenhuma tabela daqui tem chave estrangeira. Clique numa tabela para ver o detalhe.")
                        : lang.t("Arrows originate at the foreign key and point to the referenced table. Click a table to see its details.",
                                 "As setas saem da chave estrangeira e apontam para a tabela referenciada. Clique numa tabela para ver o detalhe."))
                        .font(Theme.scaled(12, scale: scale))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } else {
            tableDetail(browser)
        }
    }

    /// Na janela estreita a lista ao lado espremia o detalhe até quebrar os nomes das colunas no
    /// meio: ali a lista vira um menu acima dele.
    @ViewBuilder private func tables(_ browser: SchemaBrowser) -> some View {
        let lang = app.language
        @Bindable var browser = browser
        let factor = max(1, min(scale, 1.35))
        let list = 250 * factor
        if pane.width(upTo: Theme.labMaxWidth, margins: 56) >= list + 16 + 440 * factor {
            HStack(alignment: .top, spacing: 16) {
                SchemaTableList(browser: browser, tables: browser.tables ?? [])
                    .frame(width: list)
                tableDetail(browser)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            VStack(alignment: .leading, spacing: 14) {
                Picker(lang.t("Table", "Tabela"), selection: $browser.selection) {
                    ForEach(browser.tables ?? []) { Text($0.name).tag(Optional($0.name)) }
                }
                .pickerStyle(.menu)
                .fixedSize()
                tableDetail(browser)
            }
        }
    }

    @ViewBuilder private func tableDetail(_ browser: SchemaBrowser) -> some View {
        let lang = app.language
        if let table = browser.selected {
            SchemaTableDetail(browser: browser, table: table)
        } else if !app.db.isReady {
            Card { DatabaseWaitingState(db: app.db) }
        } else if browser.tables == nil, browser.error == nil {
            ProgressView()
                .controlSize(.small)
                .frame(maxWidth: .infinity, minHeight: 120)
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
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Bindable var browser: SchemaBrowser
    let tables: [SchemaCatalog.Table]

    var body: some View {
        Card(padding: 6) {
            VStack(spacing: 2) {
                ForEach(tables) { table in
                    let selected = browser.selection == table.name
                    Button {
                        browser.selection = table.name
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "tablecells")
                                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                                .foregroundStyle(selected ? Theme.link : Theme.secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(table.name)
                                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.35, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(Theme.text)
                                if lang == .en, let meaning = StoreGlossary.table(table.name) {
                                    Text(meaning)
                                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
                                        .foregroundStyle(Theme.secondary)
                                }
                                Text(lang.many(table.rows, "row", "rows", "linha", "linhas") + " · " + lang.many(table.columns.count, "column", "columns", "coluna", "colunas"))
                                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
                                    .foregroundStyle(Theme.secondary)
                                    .monospacedDigit()
                                    .lineLimit(1)
                            }
                            .layoutPriority(1)
                            Spacer(minLength: 4)
                            Text(SchemaBrowser.size(table.bytes, language: lang))
                                .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
                                .foregroundStyle(Theme.secondary)
                                .monospacedDigit()
                                .fixedSize()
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
    @Environment(\.pane) private var pane
    let browser: SchemaBrowser
    let table: SchemaCatalog.Table

    var body: some View {
        let lang = app.language
        let detail = browser.details[table.name]
        VStack(alignment: .leading, spacing: 14) {
            // Estreita, a janela põe o botão embaixo do nome em vez de empurrá-lo para fora.
            let narrow = pane.width(upTo: Theme.labMaxWidth, margins: 56) < 560 * min(max(scale, 1), 1.4)
            let layout = narrow ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
            layout {
                Text(table.name).font(Theme.scaled(18, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                let rows = lang.many(table.rows, "row", "rows", "linha", "linhas")
                let size = SchemaBrowser.size(table.bytes, language: lang)
                Text(lang.t("\(rows) · \(size) with indexes and TOAST", "\(rows) · \(size) com índices e TOAST"))
                    .font(Theme.scaled(12, scale: scale))
                    .foregroundStyle(Theme.secondary)
                    .monospacedDigit()
                if !narrow { Spacer() }
                if browser.samples[table.name] == nil {
                    Button {
                        Task { await browser.loadSample(table.name, app.db) }
                    } label: {
                        Label(lang.t("View data", "Ver dados"), systemImage: "eye")
                    }
                    .buttonStyle(.bordered)
                    .figureControls()
                    .disabled(browser.loadingSample || !app.db.isReady)
                }
            }

            if let sample = browser.samples[table.name] {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            LabelText(sample.rows.count < table.rows
                                ? lang.t("Data · first \(sample.rows.count) rows", "Dados · primeiras \(sample.rows.count) linhas")
                                : lang.t("Data · ", "Dados · ") + lang.many(sample.rows.count, "row", "rows", "linha", "linhas"))
                            Spacer()
                            Button(lang.t("Hide", "Esconder")) { browser.hideSample(table.name) }
                                .buttonStyle(.link)
                                .font(Theme.scaled(12, scale: scale))
                        }
                        ResultGrid(result: sample, total: sample.rows.count, maxRows: 100, maxHeight: pane.height(0.6, atLeast: 260))
                    }
                }
            }

            if let detail {
                LabColumns(splitsAt: 900 * min(max(scale, 1), 1.35), spacing: 14) {
                    columnsCard(detail)
                    indexesCard(detail)
                    constraintsCard(detail).inTrailingColumn()
                    if lang == .en, browser.schema == SchemaBrowser.store, !StoreGlossary.values(of: table.name).isEmpty {
                        valuesCard.inTrailingColumn()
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

    private func columnsCard(_ detail: SchemaCatalog.Detail) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                LabelText(app.language.t("Columns", "Colunas"))
                columns(detail.columns)
            }
        }
    }

    /// Os textos da tabela e o que dizem em inglês: as consultas comparam com eles como estão no banco.
    private var valuesCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                LabelText(app.language.t("Values in English", "Valores em inglês"))
                ForEach(StoreGlossary.values(of: table.name), id: \.column) { column, values in
                    Text(column)
                        .font(Theme.scaled(12, scale: scale, weight: .semibold, design: .monospaced))
                        .padding(.top, 4)
                    FlexTable(
                        header: [],
                        rows: values.map { [cell($0.text, design: .monospaced), cell($0.meaning, color: Theme.prose)] },
                        insets: EdgeInsets(top: 4, leading: 5, bottom: 4, trailing: 5),
                        rowFill: { $0.isMultiple(of: 2) ? .clear : Theme.stripe }
                    )
                }
            }
            .textSelection(.enabled)
        }
    }

    private func indexesCard(_ detail: SchemaCatalog.Detail) -> some View {
        let lang = app.language
        return Card {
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
                        Text(CodePalette.attributed(index.definition, size: 11 * scale))
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .well()
                }
            }
        }
    }

    private func constraintsCard(_ detail: SchemaCatalog.Detail) -> some View {
        let lang = app.language
        return Card {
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
    }

    private func columns(_ columns: [SchemaCatalog.Column]) -> some View {
        let lang = app.language
        let glossed = lang == .en && columns.contains { StoreGlossary.column($0.name) != nil }
        var titles = [lang.t("column", "coluna"), lang.t("type", "tipo"), lang.t("nullable", "nulo"), lang.t("key", "chave"), lang.t("default", "padrão")]
        if glossed { titles.insert(lang.t("meaning", "significado"), at: 1) }
        return FlexTable(
            header: titles.map { cell($0, size: 11, weight: .semibold, color: Theme.secondary) },
            rows: columns.map { column in
                var cells = [
                    cell(column.name, weight: column.key.contains("PK") ? .bold : .regular, design: .monospaced),
                    cell(column.type, color: TokenPalette.type, design: .monospaced),
                    cell(column.notNull ? lang.t("no", "não") : lang.t("yes", "sim"), color: column.notNull ? Theme.secondary : Theme.warn),
                    cell(column.key, color: Theme.link),
                    cell(column.defaultValue ?? "", color: Theme.secondary, design: .monospaced),
                ]
                if glossed { cells.insert(cell(StoreGlossary.column(column.name) ?? "", color: Theme.prose), at: 1) }
                return cells
            },
            insets: EdgeInsets(top: 5, leading: 5, bottom: 5, trailing: 5),
            rowFill: { $0.isMultiple(of: 2) ? .clear : Theme.stripe }
        )
        .textSelection(.enabled)
    }

    private func cell(_ text: String, size: CGFloat = 12, weight: Font.Weight = .regular, color: Color = Theme.text, design: Font.Design = .default) -> FlexCell {
        let points = max(size * min(scale, 1.35), Theme.minimumSize)
        let font = design == .monospaced
            ? NSFont.monospacedSystemFont(ofSize: points, weight: .bold)
            : NSFont.systemFont(ofSize: points, weight: .semibold)
        // Um padrão comprido sem espaços quebra no meio em vez de fazer a tabela inteira rolar.
        return FlexCell(minWidth: min(FlexColumns.longestWord(text, font: font), 170 * min(scale, 1.35))) {
            Text(text)
                .font(Theme.scaled(size, scale: scale, maxFactor: 1.35, weight: weight, design: design))
                .foregroundStyle(color)
        }
    }

    private func constraint(_ c: SchemaCatalog.Constraint) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(Self.kindName(c.kind))
                .font(Theme.label(scale: scale))
                .tracking(0.8)
                .foregroundStyle(Self.kindColor(c.kind))
                .frame(width: 58 * min(max(scale, 1), 1.4), alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
                Text(c.from.map { "\($0) · \(c.name)" } ?? c.name)
                    .font(Theme.scaled(12, scale: scale, design: .monospaced))
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(Theme.secondary)
                Text(CodePalette.attributed(c.definition, size: 12 * scale))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .well()
    }

    private func empty(_ text: String) -> some View {
        Text(text).font(Theme.scaled(12, scale: scale)).foregroundStyle(Theme.secondary)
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
        let tables = browser.tables ?? []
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
                        fact(lang.t("Tables", "Tabelas"), lang.t("\(tables.count) in \(browser.schema)", "\(tables.count) em \(browser.schema)"))
                        if !tables.isEmpty {
                            fact(lang.t("Rows", "Linhas"), Numbers.integer(tables.map(\.rows).reduce(0, +), language: lang))
                            fact(lang.t("Size", "Tamanho"), SchemaBrowser.size(tables.map(\.bytes).reduce(0, +), language: lang))
                        }
                    }
                }

                if let table = browser.selected {
                    section(lang.t("Table \(table.name)", "Tabela \(table.name)")) {
                        CodeBlock(code: SchemaCatalog.select(table, in: browser.schema))
                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(SchemaCatalog.select(table, in: browser.schema), forType: .string)
                            copied = true
                        } label: {
                            Label(copied ? lang.t("Copied", "Copiado") : lang.t("Copy SELECT", "Copiar SELECT"), systemImage: copied ? "checkmark" : "doc.on.doc")
                        }
                        .buttonStyle(.bordered)
                        .figureControls()
                        .task(id: copied) {
                            guard copied else { return }
                            try? await Task.sleep(for: .seconds(1.5))
                            copied = false
                        }
                    }
                }

                if let chapter = app.guide.chapter(id: browser.schema) {
                    Button(lang.t("Open chapter \(chapter.num)", "Abrir o capítulo \(chapter.num)")) { nav.go(.chapter(chapter.id)) }
                        .buttonStyle(.bordered)
                        .figureControls()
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
                        "Chapters with their own tables run in their own schema, with loja (public) right behind in search_path. Click one to see its tables.",
                        "Capítulos com tabelas próprias rodam no schema deles, com a loja (public) atrás no search_path. Clique num deles para ver as tabelas."
                    ))
                        .font(Theme.scaled(12, scale: scale))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(app.chaptersWithTables) { chapter in
                            let selected = browser.schema == chapter.id
                            Button {
                                browser.tab = .tables
                                browser.show(chapter.id)
                            } label: {
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text(chapter.id)
                                        .font(Theme.scaled(12, scale: scale, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(Theme.link)
                                    Text("\(chapter.num). \(chapter.title)")
                                        .font(Theme.scaled(12, scale: scale, weight: selected ? .semibold : .regular))
                                        .foregroundStyle(selected ? Theme.text : Theme.prose)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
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
