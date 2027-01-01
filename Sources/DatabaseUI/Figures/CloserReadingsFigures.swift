import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum CloserReadingsFigures: String, FigureGroup {
    case schemaRename = "schema-rename"
    case shortRecord = "short-record"
    case dropColumn = "drop-column"
    case affinityRules = "affinity-rules"
    case alterForms = "alter-forms"

    var body: some View {
        switch self {
        case .schemaRename: SchemaRenameFigure()
        case .shortRecord: ShortRecordFigure()
        case .dropColumn: DropColumnFigure()
        case .affinityRules: AffinityRulesFigure()
        case .alterForms: AlterFormsFigure()
        }
    }
}

// The examples, which CloserReadingsFigureTests checks against the reference engine.
nonisolated extension CloserReadingsFigures {
    /// A schema text with what leaves it and what enters. `name` only highlights.
    enum Edit {
        case keep(String), name(String), cut(String), add(String)

        static func before(_ edits: [Edit]) -> String { edits.map { if case .add = $0 { "" } else { $0.text } }.joined() }
        static func after(_ edits: [Edit]) -> String { edits.map { if case .cut = $0 { "" } else { $0.text } }.joined() }

        var text: String {
            switch self {
            case .keep(let text), .name(let text), .cut(let text), .add(let text): text
            }
        }
    }

    enum Rename: CaseIterable {
        case stored, column, table

        /// The command, on the table and the index as they were created.
        var sql: String? {
            switch self {
            case .stored: nil
            case .column: "ALTER TABLE customer RENAME COLUMN city TO town"
            case .table: "ALTER TABLE customer RENAME TO client"
            }
        }

        var tableText: [Edit] {
            switch self {
            case .stored: [.keep("CREATE TABLE customer("), .name("id"), .keep(" INTEGER PRIMARY KEY, "), .name("name"), .keep(" TEXT, "), .name("city"), .keep(" TEXT) STRICT")]
            case .column: [.keep("CREATE TABLE customer(id INTEGER PRIMARY KEY, name TEXT, "), .cut("city"), .add("town"), .keep(" TEXT) STRICT")]
            case .table: [.keep("CREATE TABLE "), .cut("customer"), .add("\"client\""), .keep("(id INTEGER PRIMARY KEY, name TEXT, city TEXT) STRICT")]
            }
        }

        var indexText: [Edit] {
            switch self {
            case .stored: [.keep("CREATE INDEX cust_city ON customer("), .name("city"), .keep(")")]
            case .column: [.keep("CREATE INDEX cust_city ON customer("), .cut("city"), .add("town"), .keep(")")]
            case .table: [.keep("CREATE INDEX cust_city ON "), .cut("customer"), .add("\"client\""), .keep("(city)")]
            }
        }

        /// The table name, as it appears in `name` and `tbl_name`.
        var owner: [Edit] { self == .table ? [.cut("customer"), .add("client")] : [.keep("customer")] }
    }

    static let oldRow = ["03", "00", "13", "61", "6e", "61"]
    static let newRow = ["04", "00", "13", "09", "62", "69", "61"]

    static let dropped: [Edit] = [.keep("CREATE TABLE customer(id INTEGER PRIMARY KEY, name TEXT"), .cut(", city TEXT"), .keep(", age INTEGER)")]

    struct AffinityRule {
        let pieces: [String]
        let affinity: String
        let examples: [String]
    }

    static let rules = [
        AffinityRule(pieces: ["INT"], affinity: "INTEGER", examples: ["INT", "BIGINT", "TINYINT", "FLOATING POINT"]),
        AffinityRule(pieces: ["CHAR", "CLOB", "TEXT"], affinity: "TEXT", examples: ["VARCHAR(80)", "NCHAR(10)", "TEXT"]),
        AffinityRule(pieces: ["BLOB"], affinity: "BLOB", examples: ["BLOB", ""]),
        AffinityRule(pieces: ["REAL", "FLOA", "DOUB"], affinity: "REAL", examples: ["REAL", "FLOAT", "DOUBLE PRECISION"]),
        AffinityRule(pieces: [], affinity: "NUMERIC", examples: ["NUMERIC", "DECIMAL(10, 2)", "BOOLEAN", "DATE", "STRING"]),
    ]

    /// The types the figure lets you pick; the empty one is a column without a type.
    static let triedTypes = ["FLOATING POINT", "CHARINT", "VARCHAR(80)", "DOUBLE", "STRING", ""]

    /// The first rule that matches an uppercase type, and the piece of it that matched.
    static func decide(_ type: String) -> (rule: Int, piece: Range<String.Index>?) {
        for (index, rule) in rules.enumerated() {
            if let piece = rule.pieces.lazy.compactMap({ type.range(of: $0) }).first { return (index, piece) }
            if rule.affinity == "BLOB", type.isEmpty { return (index, nil) }
        }
        return (rules.count - 1, nil)
    }

    struct Form {
        let sql: String
        let text: [Edit]
        let indexes: Bool
        let rows: Bool
    }

    /// The four forms on `person`; `…` stands for `INTEGER PRIMARY KEY`.
    static let forms = [
        Form(sql: "RENAME TO client", text: [.keep("CREATE TABLE "), .cut("person"), .add("\"client\""), .keep("(id …, name TEXT) STRICT")], indexes: true, rows: false),
        Form(sql: "RENAME COLUMN name TO full_name", text: [.keep("CREATE TABLE person(id …, "), .cut("name"), .add("full_name"), .keep(" TEXT) STRICT")], indexes: true, rows: false),
        Form(sql: "ADD COLUMN vip INTEGER DEFAULT 0", text: [.keep("CREATE TABLE person(id …, name TEXT"), .add(", vip INTEGER DEFAULT 0"), .keep(") STRICT")], indexes: false, rows: false),
        Form(sql: "DROP COLUMN name", text: [.keep("CREATE TABLE person(id …"), .cut(", name TEXT"), .keep(") STRICT")], indexes: false, rows: true),
    ]
}

private typealias Edit = CloserReadingsFigures.Edit

/// The stored SQL, with what left struck through and what came in beside it.
private struct EditedText: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let edits: [Edit]

    init(_ edits: [Edit]) { self.edits = edits }

    var body: some View {
        Text(edits.reduce(into: AttributedString()) { text, edit in
            // A gap between what left and what came in, only in the drawing.
            if case .add = edit, text.runs.last?.strikethroughStyle != nil { text += AttributedString("\u{2009}") }
            text += styled(edit)
        })
            .font(Theme.scaled(12.5, scale: scale, design: .monospaced))
            .foregroundStyle(Theme.text)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(spoken)
    }

    private var spoken: String {
        let before = Edit.before(edits), after = Edit.after(edits)
        return before == after ? before : lang.t("\(after), was \(before)", "\(after), era \(before)")
    }

    private func styled(_ edit: Edit) -> AttributedString {
        var text = AttributedString(edit.text)
        switch edit {
        case .keep: break
        case .name:
            text.foregroundColor = TokenPalette.identifier
            text.backgroundColor = TokenPalette.identifier.opacity(0.18)
        case .cut:
            text.foregroundColor = Theme.fail
            text.strikethroughStyle = .single
        case .add:
            text.foregroundColor = Theme.pass
            text.backgroundColor = Theme.pass.opacity(0.18)
        }
        return text
    }
}

/// The rows of the table and the index in `sqlite_schema`, and what each RENAME changes in them.
private struct SchemaRenameFigure: View {
    @Environment(\.appLanguage) private var lang
    private static let indexName = [Edit.keep("cust_city")]
    @State private var rename = CloserReadingsFigures.Rename.stored

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Command", "Comando"), selection: $rename, options: [
                (.stored, lang.t("As stored", "Como está")),
                (.column, "RENAME COLUMN city TO town"),
                (.table, "RENAME TO client"),
            ])
            VStack(spacing: 10) {
                entry("table", name: rename.owner, root: "2", sql: rename.tableText, reserving: \.tableText)
                entry("index", name: Self.indexName, root: "3", sql: rename.indexText, reserving: \.indexText)
            }
            FigureNote(note(rename), reserving: CloserReadingsFigures.Rename.allCases.map(note), lines: .center)
        }
    }

    private func entry(_ type: String, name: [Edit], root: String, sql: [Edit], reserving: KeyPath<CloserReadingsFigures.Rename, [Edit]>) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 10) {
                FlowLayout(spacing: 14) {
                    field("type", [.keep(type)])
                    field("name", name, reserving: [rename.owner, Self.indexName])
                    field("tbl_name", rename.owner)
                    field("rootpage", [.keep(root)])
                }
                VStack(alignment: .leading, spacing: 2) {
                    FigureNote("sql")
                    ZStack(alignment: .topLeading) {
                        ForEach(CloserReadingsFigures.Rename.allCases, id: \.self) { EditedText($0[keyPath: reserving]).hidden() }
                        EditedText(sql)
                    }
                }
            }
        }
    }

    /// - reserving: the field's values in both rows, so the columns of one fall under those of the other.
    private func field(_ name: String, _ value: [Edit], reserving: [[Edit]] = []) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            FigureNote(name)
            ZStack(alignment: .leading) {
                ForEach(reserving.indices, id: \.self) { EditedText(reserving[$0]).hidden() }
                EditedText(value)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ rename: CloserReadingsFigures.Rename) -> String {
        switch rename {
        case .stored: lang.t("The highlighted words are the only places in the file where the column names are written.",
                             "As palavras destacadas são os únicos lugares do arquivo em que os nomes das colunas estão escritos.")
        case .column: lang.t("One token in each text. `cust_city` only contains the word, and stays. No row of `customer` is touched.",
                             "Um token em cada texto. `cust_city` só contém a palavra, e fica. Nenhuma linha de `customer` é tocada.")
        case .table: lang.t("The table's row and its index's change. The root pages, 2 and 3, stay, and so do the trees.",
                            "Mudam a linha da tabela e a do índice dela. As páginas raiz, 2 e 3, ficam, e as árvores também.")
        }
    }
}

/// A row written before ADD COLUMN and one after: the record's bytes and what SELECT reads.
private struct ShortRecordFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    private static let id = TokenPalette.identifier, name = TokenPalette.string, vip = TokenPalette.number

    var body: some View {
        let old = CloserReadingsFigures.oldRow, new = CloserReadingsFigures.newRow
        VStack(spacing: 10) {
            row(lang.t("Row 1, written before", "Linha 1, gravada antes"), bytes: [
                header(old[0]), idType(old[1]), nameType(old[2]), text(old[3...], "'ana'"),
            ], id: "1", name: "'ana'", vip: "0", missing: true)
            row(lang.t("Row 2, written after", "Linha 2, gravada depois"), bytes: [
                header(new[0]), idType(new[1]), nameType(new[2]),
                ByteField([new[3]], name: lang.t("type of vip", "tipo de vip"), note: lang.t("integer 1", "inteiro 1"), tint: Self.vip),
                text(new[4...], "'bia'"),
            ], id: "2", name: "'bia'", vip: "1", missing: false)
        }
    }

    private func header(_ byte: String) -> ByteField {
        ByteField([byte], name: lang.t("header", "cabeçalho"), note: lang.many(Int(byte, radix: 16)!, "byte", "bytes", "byte", "bytes"))
    }

    private func idType(_ byte: String) -> ByteField { ByteField([byte], name: lang.t("type of id", "tipo de id"), note: "NULL", tint: Self.id) }

    private func nameType(_ byte: String) -> ByteField {
        ByteField([byte], name: lang.t("type of name", "tipo de name"), note: lang.t("text, 3 bytes", "texto, 3 bytes"), tint: Self.name)
    }

    private func text(_ bytes: ArraySlice<String>, _ value: String) -> ByteField {
        ByteField(Array(bytes), name: "name", note: value, tint: Self.name)
    }

    private func row(_ title: String, bytes: [ByteField], id: String, name: String, vip: String, missing: Bool) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 12) {
                FigureTitle(title)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        ByteStrip(bytes).fixedSize()
                        Spacer(minLength: 0)
                        FigureArrow()
                        read(id: id, name: name, vip: vip, missing: missing).frame(width: 300 * scale.figureScale)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        ByteStrip(bytes)
                        FigureArrow(symbol: "arrow.down")
                        read(id: id, name: name, vip: vip, missing: missing)
                    }
                }
            }
        }
    }

    private func read(id: String, name: String, vip: String, missing: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            FigureNote(lang.t("a `SELECT` reads", "um `SELECT` lê"))
            HStack(spacing: 6) {
                value("id", id, lang.t("the rowid", "o rowid"), Self.id)
                value("name", name, lang.t("the record", "o registro"), Self.name)
                value("vip", vip, missing ? lang.t("the DEFAULT", "o DEFAULT") : lang.t("the record", "o registro"), Self.vip, missing: missing)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func value(_ column: String, _ value: String, _ source: String, _ tint: Color, missing: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 2) {
            FigureNote(column, color: tint)
            FigureTitle(value, mono: true)
            FigureNote(source)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(tint.opacity(missing ? 0 : 0.14), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: missing ? [4, 3] : [])))
        .accessibilityElement(children: .combine)
    }
}

/// DROP COLUMN in the schema text, and in a record: the value leaves and the next one changes slot.
private struct DropColumnFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    private let columns = [("id", "NULL"), ("name", "'ana'"), ("city", "'Natal'"), ("age", "31")]
    private let gone = 2
    private static let gap: CGFloat = 6

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                FigureTitle(lang.t("In the schema, once", "No esquema, uma vez"))
                EditedText(CloserReadingsFigures.dropped)
            }
            VStack(spacing: 6) {
                FigureTitle(lang.t("In the record of every row", "No registro de cada linha"))
                record
            }
        }
    }

    private var record: some View {
        VStack(spacing: 4) {
            FigureNote(lang.t("before", "antes"))
            HStack(spacing: Self.gap) {
                ForEach(columns.indices, id: \.self) { cell($0, position: $0) }
            }
            ShiftLines(count: columns.count, gone: gone, gap: Self.gap)
                .stroke(Theme.tertiary, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                .frame(height: 30 * scale.figureScale)
            HStack(spacing: Self.gap) {
                ForEach(columns.indices.filter { $0 != gone }, id: \.self) { cell($0, position: $0 > gone ? $0 - 1 : $0, moved: $0 > gone) }
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            }
            FigureNote(lang.t("after", "depois"))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Before: NULL, 'ana', 'Natal', 31. After: NULL, 'ana', 31. The age moves from position 3 to position 2.",
                                   "Antes: NULL, 'ana', 'Natal', 31. Depois: NULL, 'ana', 31. O age passa da posição 3 para a 2."))
    }

    private func cell(_ column: Int, position: Int, moved: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let tint = column == gone ? Theme.fail : column > gone ? Theme.warn : Theme.tertiary
        return VStack(spacing: 2) {
            Text("\(position)")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: moved ? .bold : .regular, design: .monospaced))
                .foregroundStyle(column >= gone ? tint : Theme.secondary)
            Text(columns[column].1)
                .strikethrough(column == gone)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(column == gone ? Theme.fail : Theme.text)
                .lineLimit(1)
            FigureNote(columns[column].0)
        }
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity)
        .background(tint.opacity(0.14), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.5)))
    }
}

/// From each slot on top to the one below; the one that left goes nowhere.
private struct ShiftLines: Shape {
    let count: Int
    let gone: Int
    let gap: CGFloat

    func path(in rect: CGRect) -> Path {
        let step = (rect.width + gap) / CGFloat(count)
        func center(_ index: Int) -> CGFloat { rect.minX + step * CGFloat(index) + (step - gap) / 2 }
        return Path { path in
            for index in 0..<count where index != gone {
                let start = CGPoint(x: center(index), y: rect.minY + 3)
                let end = CGPoint(x: center(index > gone ? index - 1 : index), y: rect.maxY - 3)
                path.move(to: start)
                path.addLine(to: end)
                let angle = atan2(end.y - start.y, end.x - start.x)
                for side in [-0.6, 0.6] {
                    path.move(to: end)
                    path.addLine(to: CGPoint(x: end.x - 7 * cos(angle + side), y: end.y - 7 * sin(angle + side)))
                }
            }
        }
    }
}

/// A declared type going down the five rules to the first one that matches.
private struct AffinityRulesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var type = CloserReadingsFigures.triedTypes[0]

    var body: some View {
        let decision = CloserReadingsFigures.decide(type)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Declared type", "Tipo declarado"), selection: $type,
                         options: CloserReadingsFigures.triedTypes.map { ($0, shown($0)) })
            HStack(spacing: 10) {
                Text(declared(decision.piece))
                    .font(Theme.scaled(17, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                FigureArrow()
                FigureTitle(CloserReadingsFigures.rules[decision.rule].affinity, color: accent, mono: true)
            }
            .accessibilityElement(children: .combine)
            VStack(spacing: 4) {
                ForEach(CloserReadingsFigures.rules.indices, id: \.self) { row($0, decided: decision.rule) }
            }
        }
    }

    private func shown(_ type: String) -> String { type.isEmpty ? lang.t("no type", "sem tipo") : type }

    private func declared(_ piece: Range<String.Index>?) -> AttributedString {
        guard let piece else { return AttributedString(shown(type)) }
        var hit = AttributedString(type[piece])
        hit.foregroundColor = accent
        hit.backgroundColor = accent.opacity(0.2)
        return AttributedString(type[..<piece.lowerBound]) + hit + AttributedString(type[piece.upperBound...])
    }

    private func row(_ index: Int, decided: Int) -> some View {
        let rule = CloserReadingsFigures.rules[index]
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let hit = index == decided
        return HStack(alignment: .top, spacing: 10) {
            StageNumber(number: index + 1)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    FigureNote(condition(rule), color: Theme.text)
                    Spacer(minLength: 0)
                    FigureTitle(rule.affinity, color: hit ? accent : Theme.text, mono: true)
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    FigureNote(rule.examples.map { $0.isEmpty ? lang.t("a column with just a name", "uma coluna só com o nome") : "`\($0)`" }.joined(separator: ", "))
                    Spacer(minLength: 0)
                    verdict(index, decided: decided)
                }
            }
        }
        .padding(8)
        .background(hit ? accent.opacity(0.14) : .clear, in: shape)
        .overlay(shape.strokeBorder(hit ? accent.opacity(0.6) : Theme.hairline))
        .accessibilityElement(children: .combine)
    }

    private func condition(_ rule: CloserReadingsFigures.AffinityRule) -> String {
        if rule.pieces.isEmpty { return lang.t("anything else", "qualquer outra coisa") }
        let names = rule.pieces.map { "`\($0)`" }
        let list = names.count == 1 ? names[0] : names.dropLast().joined(separator: ", ") + lang.t(" or ", " ou ") + names.last!
        return lang.t("contains ", "contém ") + list + (rule.affinity == "BLOB" ? lang.t(", or no type", ", ou sem tipo") : "")
    }

    /// Always as wide as the longest one, so the examples beside it don't rewrap with each choice.
    private func verdict(_ index: Int, decided: Int) -> some View {
        let all = [(lang.t("no", "não"), "xmark"), (lang.t("matches", "bate"), "checkmark"), (lang.t("not tried", "nem tenta"), "minus")]
        let current = index < decided ? 0 : index == decided ? 1 : 2
        return ZStack(alignment: .trailing) {
            ForEach(all.indices, id: \.self) { i in
                HStack(spacing: 4) {
                    Image(systemName: all[i].1).accessibilityRemoveTraits(.isSelected).font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .bold))
                    Text(all[i].0).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium))
                }
                .opacity(i == current ? 1 : 0)
                .accessibilityHidden(i != current)
            }
        }
        .foregroundStyle(index == decided ? accent : Theme.secondary)
        .fixedSize()
    }
}

/// What each form of ALTER TABLE edits in the table's text, and whether it touches the rows.
private struct AlterFormsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(spacing: 8) {
            ForEach(CloserReadingsFigures.forms, id: \.sql) { form in
                FigureTile(tint: form.rows ? Theme.warn : nil) {
                    VStack(alignment: .leading, spacing: 8) {
                        FigureTitle(form.sql, mono: true)
                        EditedText(form.text)
                        VStack(alignment: .leading, spacing: 3) {
                            line("text.alignleft", form.indexes ? lang.t("edits the text of the table and its indexes", "edita o texto da tabela e dos índices dela")
                                : lang.t("edits the text of the table", "edita o texto da tabela"))
                            line("tablecells", form.rows ? lang.t("**rewrites every row with a value there**", "**regrava toda linha que tem o valor**")
                                : lang.t("rewrites no row", "não regrava linha nenhuma"), color: form.rows ? Theme.warn : Theme.secondary)
                        }
                    }
                }
            }
        }
    }

    private func line(_ symbol: String, _ text: String, color: Color = Theme.secondary) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: symbol)
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                .foregroundStyle(color)
                .frame(width: 16 * scale.figureScale)
                .accessibilityHidden(true)
            FigureNote(text, color: color)
        }
    }
}
