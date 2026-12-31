import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 2: tables, types and constraints.
enum C02DefinitionFigures: String, FigureGroup {
    case instant = "timestamptz-in-out"
    case referential = "referential-actions"
    case alter = "alter-table-cost"

    var body: some View {
        switch self {
        case .instant: InstantFigure()
        case .referential: ReferentialFigure()
        case .alter: AlterCostFigure()
        }
    }
}

/// The same text on input, on disk and on output, with each session's time zone to choose.
private struct InstantFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var literal = InstantSketch.Literal.bare
    @State private var writer = InstantSketch.Zone.saoPaulo
    @State private var reader = InstantSketch.Zone.utc
    @State private var absolute = true

    var body: some View {
        let sketch = InstantSketch(literal, writer: writer, reader: reader, absolute: absolute)
        let zones = InstantSketch.Zone.allCases.map { ($0, $0.rawValue) }
        VStack(spacing: 14) {
            FlowLayout(spacing: 14) {
                FigureMenu(lang.t("Text", "Texto"), selection: $literal, options: InstantSketch.Literal.allCases.map { ($0, "'\($0.rawValue)'") })
                FigureMenu(lang.t("Column type", "Tipo da coluna"), selection: $absolute, options: [(true, "timestamptz"), (false, "timestamp")])
                FigureMenu(lang.t("Writer's TimeZone", "TimeZone de quem grava"), selection: $writer, options: zones)
                FigureMenu(lang.t("Reader's TimeZone", "TimeZone de quem lê"), selection: $reader, options: zones)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            SideBySide(minimum: 660, spacing: 8, alignment: .center) {
                card(lang.t("1. the text comes in", "1. o texto entra"), RowInk.left, literal.rawValue, detail: input(sketch))
                FlowArrow()
                card(lang.t("2. it is stored", "2. é gravado"), RowInk.work, absolute ? "\(sketch.utc) UTC" : sketch.shown, detail: absolute ? "\(lang.decimal(Double(sketch.micros), digits: 0)) µs" : lang.t("the clock, with no time zone", "o relógio, sem fuso nenhum"))
                FlowArrow()
                card(lang.t("3. it is read", "3. é lido"), RowInk.kept, sketch.shown, detail: absolute ? lang.t("converted to the reader's `\(InstantSketch.offset(reader.hours))`", "convertido para o `\(InstantSketch.offset(reader.hours))` de quem lê") : lang.t("as it was stored", "como foi gravado"))
            }
            .fixedSize(horizontal: false, vertical: true)
            FigureNote(note(sketch), reserving: notes, lines: .center).frame(maxWidth: 560)
        }
        .animation(.smooth(duration: 0.3), value: sketch.shown)
    }

    private func card(_ title: String, _ tint: Color, _ value: String, detail: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 6) {
            FigureTitle(title, color: tint)
            Text(value)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            FigureNote(detail)
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(tint.opacity(0.08), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.4)))
        .accessibilityElement(children: .combine)
    }

    private func input(_ sketch: InstantSketch) -> String {
        let offset = InstantSketch.offset(sketch.written ?? writer.hours)
        guard absolute else { return sketch.written == nil ? lang.t("no offset to use", "sem fuso para usar") : lang.t("the `\(offset)` is **ignored**", "o `\(offset)` é **ignorado**") }
        return sketch.written == nil
            ? lang.t("no offset: uses the session's `\(offset)`", "sem fuso: usa o `\(offset)` da sessão")
            : lang.t("uses the `\(offset)` from the text, and discards it", "usa o `\(offset)` do texto, e o descarta")
    }

    private var notes: [String] {
        [true, false].flatMap { absolute in InstantSketch.Literal.allCases.map { note(InstantSketch($0, writer: writer, reader: reader, absolute: absolute)) } }
    }

    private func note(_ sketch: InstantSketch) -> String {
        guard sketch.absolute else {
            return lang.t("With `timestamp`, no time zone takes part: 10:00 comes in and 10:00 comes out, for everyone. **Nobody knows which instant it was.**", "Com `timestamp`, nenhum fuso participa: entram 10:00 e saem 10:00, para todo mundo. **Ninguém sabe que instante foi.**")
        }
        return sketch.written == nil
            ? lang.t("Without an offset, **the writer's session decides the instant**. Change its time zone: the same text becomes another stored value.", "Sem o fuso no texto, **quem decide o instante é a sessão que grava**. Troque o fuso dela: o mesmo texto vira outro valor gravado.")
            : lang.t("With the offset in the text, the writer's time zone changes nothing. The reader's only changes **how the instant is shown**, never what is stored.", "Com o fuso no texto, o fuso de quem grava não muda nada. O de quem lê só muda **como o instante aparece**, nunca o que está gravado.")
    }
}

/// One author, two posts and three comments: how far the author's DELETE reaches, and when the FK is checked.
private struct ReferentialFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var post = ReferentialSketch.Action.cascade
    @State private var comment = ReferentialSketch.Action.cascade
    @State private var deferred = false

    var body: some View {
        let sketch = ReferentialSketch(post: post, comment: comment, deferred: deferred), moments = sketch.moments
        VStack(spacing: 14) {
            FlowLayout(spacing: 14) {
                FigureMenu("post.author_id  ON DELETE", selection: $post, options: ReferentialSketch.Action.allCases.map { ($0, $0.rawValue) })
                FigureMenu("comment.post_id  ON DELETE", selection: $comment, options: [(.noAction, "NO ACTION"), (.cascade, "CASCADE")])
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            FigureCheck(lang.t("both FKs `DEFERRABLE INITIALLY DEFERRED`", "as duas FKs `DEFERRABLE INITIALLY DEFERRED`"), isOn: $deferred)
                .frame(maxWidth: .infinity, alignment: .leading)
            FigureSteps(notes: moments.indices.map { note(sketch, $0) }, pace: .milliseconds(2400)) { step in
                VStack(spacing: 16) {
                    LiveSQL("DELETE FROM author WHERE id = 1")
                    tables(moments[step])
                    ruler(moments[step])
                }
            }
            .id("\(post) \(comment) \(deferred)")
        }
    }

    // MARK: - The three tables

    private func tables(_ now: ReferentialSketch.Moment) -> some View {
        let s = scale.figureScale, height = 34 * s, head = 26 * s
        let posts = ReferentialSketch.posts.keys.sorted(), comments = ReferentialSketch.comments.keys.sorted()
        return GeometryReader { box in
            let gap = 30 * s, width = (box.size.width - 2 * gap) / 3
            let x = { (column: Int) in (CGFloat(column) + 0.5) * width + CGFloat(column) * gap }
            let y = { (slot: CGFloat) in head + (slot + 0.5) * (height + 8 * s) }
            // Each parent sits at the middle height of its children.
            let postY = [10: y(0.5), 11: y(2)]
            ZStack(alignment: .topLeading) {
                ForEach(posts, id: \.self) { id in
                    Segment(from: CGPoint(x: x(1) - width / 2, y: postY[id]!), to: CGPoint(x: x(0) + width / 2, y: y(1)))
                        .stroke(RowInk.key.opacity(now.nulled || !now.posts ? 0.15 : !now.author ? 0.9 : 0.5), style: StrokeStyle(lineWidth: 1.5, dash: now.author ? [] : [4, 3]))
                }
                ForEach(Array(comments.enumerated()), id: \.element) { i, id in
                    Segment(from: CGPoint(x: x(2) - width / 2, y: y(CGFloat(i))), to: CGPoint(x: x(1) + width / 2, y: postY[ReferentialSketch.comments[id]!]!))
                        .stroke(RowInk.key.opacity(!now.comments ? 0.15 : !now.posts ? 0.9 : 0.5), style: StrokeStyle(lineWidth: 1.5, dash: now.posts ? [] : [4, 3]))
                }
                ForEach(0..<3, id: \.self) { i in
                    FigureTitle(["author", "post", "comment"][i], color: [RowInk.left, RowInk.right, RowInk.work][i], mono: true).fixedSize().position(x: x(i), y: head / 2)
                }
                cell("1 Ana", nil, RowInk.left, now.author, width, height).position(x: x(0), y: y(1))
                ForEach(posts, id: \.self) { id in
                    cell("\(id) \(ReferentialSketch.posts[id]!)", now.nulled ? "author_id NULL" : "author_id 1", RowInk.right, now.posts, width, height).position(x: x(1), y: postY[id]!)
                }
                ForEach(Array(comments.enumerated()), id: \.element) { i, id in
                    cell("\(id)", "post_id \(ReferentialSketch.comments[id]!)", RowInk.work, now.comments, width, height).position(x: x(2), y: y(CGFloat(i)))
                }
            }
        }
        .frame(height: head + 3 * (height + 8 * s))
        .frame(maxWidth: 500 * s)
        .accessibilityElement(children: .contain)
    }

    private func cell(_ text: String, _ key: String?, _ tint: Color, _ there: Bool, _ width: CGFloat, _ height: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return VStack(spacing: 0) {
            Text(text)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .strikethrough(!there)
            if let key {
                Text(key)
                    .font(Theme.scaled(10, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .foregroundStyle(key.hasSuffix("NULL") ? RowInk.null : Theme.secondary)
            }
        }
        .foregroundStyle(there ? Theme.text : RowInk.dropped)
        .lineLimit(1)
        .minimumScaleFactor(0.85)
        .frame(width: width, height: height)
        .background((there ? tint : RowInk.dropped).opacity(there ? 0.12 : 0.05), in: shape)
        .overlay(shape.strokeBorder((there ? tint : RowInk.dropped).opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: there ? [] : [3, 3])))
        .opacity(there ? 1 : 0.7)
        .accessibilityElement(children: .combine)
        .accessibilityValue(there ? "" : lang.t("deleted", "apagada"))
    }

    // MARK: - When the check happens

    private func ruler(_ now: ReferentialSketch.Moment) -> some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(ReferentialSketch.Mark.allCases, id: \.self) { mark in
                let here = now.mark == mark, failed = here && now.code != nil, passed = (now.mark?.rawValue ?? -1) > mark.rawValue
                let tint = failed ? RowInk.dropped : RowInk.kept
                VStack(spacing: 4) {
                    Capsule().fill(here || passed ? tint.opacity(here ? 0.9 : 0.4) : Theme.hairline).frame(height: 5)
                    FigureNote(name(mark), color: here ? Theme.text : Theme.secondary, lines: .center)
                    Text(failed ? now.code! : " ")
                        .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                        .foregroundStyle(RowInk.dropped)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: 500 * scale.figureScale)
    }

    private func name(_ mark: ReferentialSketch.Mark) -> String {
        switch mark {
        case .row: lang.t("at the row", "na linha")
        case .statement: lang.t("end of the command", "fim do comando")
        case .commit: "`COMMIT`"
        }
    }

    private func note(_ sketch: ReferentialSketch, _ step: Int) -> String {
        let moments = sketch.moments, now = moments[step], before = moments[max(step - 1, 0)], last = step == moments.count - 1
        if step == 0 { return lang.t("One author, two posts and three comments. The command asks for **one** row.", "Um autor, dois posts e três comentários. O comando pede **uma** linha.") }
        if let code = now.code {
            if code == "23001" { return lang.t("`RESTRICT` checks right there, at the row, deferrable or not. Error **23001**, and nothing changes.", "O `RESTRICT` confere ali mesmo, na linha, adiável ou não. Erro **23001**, e nada muda.") }
            let who = sketch.post == .cascade ? lang.t("The comments are left without a post: the error comes from **the level below**", "Os comentários ficaram sem post: o erro vem **do nível de baixo**") : lang.t("The posts are left without an author", "Os posts ficaram sem autor")
            return now.mark == .commit
                ? who + lang.t(", and only the `COMMIT` finds out. Error **23503**, and the whole transaction is undone.", ", e só o `COMMIT` descobre. Erro **23503**, e a transação inteira é desfeita.")
                : who + lang.t(". Error **23503**, and everything goes back.", ". Erro **23503**, e tudo volta.")
        }
        if now.mark == .row {
            if now.nulled { return lang.t("`SET NULL` erases the reference and keeps the posts. The comments don't notice.", "O `SET NULL` apaga a referência e fica com os posts. Os comentários nem percebem.") }
            if !now.posts { return now.comments ? lang.t("`CASCADE` deletes the two posts. The comments have `NO ACTION`: nobody touches them.", "O `CASCADE` apaga os dois posts. Os comentários têm `NO ACTION`: ninguém mexe neles.") : lang.t("`CASCADE` deletes the two posts, and the second `CASCADE` deletes the three comments.", "O `CASCADE` apaga os dois posts, e o segundo `CASCADE` apaga os três comentários.") }
            return lang.t("The author's row is marked as deleted.", "A linha do autor é marcada como apagada.")
        }
        if last { return lang.t("The command answered `DELETE 1`. Rows really deleted: **\(sketch.removed)**.", "O comando respondeu `DELETE 1`. Linhas apagadas de verdade: **\(sketch.removed)**.") }
        return sketch.failure?.mark == .commit && before.mark == .row
            ? lang.t("The command ends with no error: the check was **deferred** to the `COMMIT`.", "O comando termina sem erro: a verificação foi **adiada** para o `COMMIT`.")
            : lang.t("End of the command: no row points to a parent that is gone.", "Fim do comando: nenhuma linha aponta para um pai que sumiu.")
    }
}

/// The catalog, the table file and the index, and how much of each the command touches.
private struct AlterCostFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var command = AlterSketch.Command.addConstant

    var body: some View {
        let sketch = AlterSketch(command), moments = sketch.moments
        VStack(spacing: 14) {
            FigureMenu("ALTER TABLE events", selection: $command, options: AlterSketch.Command.allCases.map { ($0, title($0)) })
                .frame(maxWidth: .infinity, alignment: .leading)
            FigureSteps(notes: moments.indices.map { note(sketch, $0) }, pace: .milliseconds(2600)) { step in
                let now = moments[step], act = now.begun == 0 ? nil : sketch.acts[now.begun - 1]
                VStack(spacing: 12) {
                    band(lang.t("catalog", "catálogo"), "pg_attribute, pg_constraint", RowInk.work) { catalog(now) }
                    band(lang.t("table file", "arquivo da tabela"), rewriting ? lang.t("a new file", "um arquivo novo") : lang.t("8 pages", "8 páginas"), RowInk.left) { files(now, act) }
                    band(lang.t("a row from before", "uma linha de antes"), lang.t("as it is on disk", "como está no disco"), RowInk.left) { row(sketch, now) }
                    band(lang.t("index", "índice"), "events_pkey", RowInk.right) { strip(4, lit: 0, tint: RowInk.right, filled: 4, new: rewriting && now.done && now.begun > 0) }
                    HStack(alignment: .top, spacing: 10) {
                        price(lang.t("lock", "lock"), act.map { $0.strong ? "ACCESS EXCLUSIVE" : "SHARE UPDATE EXCLUSIVE" } ?? " ", act?.strong == false ? RowInk.kept : RowInk.dropped, on: act != nil)
                        price(lang.t("lasts", "dura"), act.map(duration) ?? " ", act?.cost == .catalog ? RowInk.kept : act?.cost == .scan ? RowInk.key : RowInk.dropped, on: act != nil)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: 560 * scale.figureScale)
            }
            .id(command)
        }
    }

    private var rewriting: Bool { command == .addRandom || command == .toBigint }

    private func title(_ command: AlterSketch.Command) -> String {
        command == .twoSteps ? "ADD CHECK … NOT VALID; VALIDATE" : AlterSketch(command).acts[0].sql
    }

    private func duration(_ act: AlterSketch.Act) -> String {
        switch act.cost {
        case .catalog: lang.t("an instant", "um instante")
        case .scan: lang.t("reading the whole table", "ler a tabela inteira")
        case .rewrite: lang.t("writing everything again", "gravar tudo de novo")
        }
    }

    private func band(_ title: String, _ detail: String, _ tint: Color, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                FigureTitle(title, color: tint)
                FigureNote(detail)
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: - As faixas

    private func catalog(_ now: AlterSketch.Moment) -> some View {
        let touched = now.begun > 0
        return FlowLayout(spacing: 5) {
            ForEach(["id bigint", "type text", "created_at timestamptz"], id: \.self) { RowChip(text: $0, tint: RowInk.work) }
            switch command {
            case .widen: RowChip(text: touched ? "channel varchar(200)" : "channel varchar(100)", tint: RowInk.work, look: touched ? .lit : .idle)
            case .toBigint: RowChip(text: touched && now.done ? "rating bigint" : "rating int", tint: RowInk.work, look: touched ? .lit : .idle)
            case .check, .twoSteps: RowChip(text: check(now), tint: RowInk.work, look: .lit).opacity(touched ? 1 : 0)
            default: RowChip(text: fresh, tint: RowInk.work, look: .lit).opacity(touched ? 1 : 0)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var fresh: String {
        switch command {
        case .addColumn: "origin text"
        case .addConstant: "priority int, attmissingval {0}"
        case .addNow: lang.t("visto timestamptz, attmissingval {the instant}", "visto timestamptz, attmissingval {o instante}")
        default: "noise float8"
        }
    }

    private func check(_ now: AlterSketch.Moment) -> String {
        command == .check || now.begun == 2 && now.done ? "kind_ok, convalidated true" : "kind_ok, convalidated false"
    }

    private func files(_ now: AlterSketch.Moment, _ act: AlterSketch.Act?) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            strip(AlterSketch.pages, lit: act?.cost == .scan ? now.read : rewriting ? now.read : 0, tint: rewriting && now.written == AlterSketch.pages ? RowInk.dropped : RowInk.left, filled: AlterSketch.pages, old: rewriting && now.written == AlterSketch.pages)
            if rewriting { strip(AlterSketch.pages, lit: 0, tint: RowInk.kept, filled: now.written, new: true) }
        }
    }

    /// A row of pages. The highlighted ones are being read; the empty ones haven't been written yet.
    private func strip(_ count: Int, lit: Int, tint: Color, filled: Int, old: Bool = false, new: Bool = false) -> some View {
        let s = scale.figureScale
        return HStack(spacing: 4) {
            ForEach(0..<count, id: \.self) { i in
                let shape = RoundedRectangle(cornerRadius: 3, style: .continuous), ink = new ? RowInk.kept : tint
                shape.fill(ink.opacity(i >= filled ? 0 : old ? 0.05 : i < lit ? 0.45 : new ? 0.3 : 0.14))
                    .overlay(shape.strokeBorder(ink.opacity(i >= filled ? 0.25 : old ? 0.3 : 0.6), style: StrokeStyle(lineWidth: 1, dash: i >= filled || old ? [3, 3] : [])))
                    .frame(width: 26 * s, height: 22 * s)
            }
        }
        .accessibilityHidden(true)
    }

    private func row(_ sketch: AlterSketch, _ now: AlterSketch.Moment) -> some View {
        let touched = now.begun > 0
        return FlowLayout(spacing: 4) {
            ValueBox(text: "1", tint: RowInk.left, height: 26, size: 12.5)
            ValueBox(text: "login", tint: RowInk.left, height: 26, size: 12.5)
            ValueBox(text: "2025-01-01 …", tint: RowInk.left, height: 26, size: 12.5)
            switch command {
            case .addColumn: virtual("NULL", touched)
            case .addConstant: virtual("0", touched)
            case .addNow: virtual(lang.t("the instant", "o instante"), touched)
            case .addRandom: ValueBox(text: "0.7364", tint: RowInk.kept, look: .lit, height: 26, size: 12.5).opacity(touched ? 1 : 0)
            case .widen: ValueBox(text: "app", tint: RowInk.left, height: 26, size: 12.5)
            case .toBigint: ValueBox(text: touched ? "7 · 8 bytes" : "7 · 4 bytes", tint: touched ? RowInk.kept : RowInk.left, look: touched ? .lit : .idle, height: 26, size: 12.5)
            case .check, .twoSteps: EmptyView()
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The value the row doesn't have: whoever reads it gets it from the catalog.
    private func virtual(_ text: String, _ shown: Bool) -> some View {
        HStack(spacing: 5) {
            ValueBox(text: text, tint: text == "NULL" ? nil : RowInk.work, look: .faded, height: 26, size: 12.5)
            FigureNote(text == "NULL" ? lang.t("the row ends before it", "a linha acaba antes dela") : lang.t("comes from the catalog", "vem do catálogo"))
        }
        .fixedSize()
        .opacity(shown ? 1 : 0)
    }

    private func price(_ title: String, _ value: String, _ tint: Color, on: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 2) {
            FigureNote(title)
            Text(value)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .bold))
                .foregroundStyle(on ? tint : Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(tint.opacity(on ? 0.1 : 0), in: shape)
        .overlay(shape.strokeBorder(on ? tint.opacity(0.45) : Theme.hairline))
        .accessibilityElement(children: .combine)
    }

    // MARK: - As notas

    private func note(_ sketch: AlterSketch, _ step: Int) -> String {
        let now = sketch.moments[step]
        if step == 0 { return lang.t("Before the command. The table is 8 pages here; think of 8 million.", "Antes do comando. Aqui a tabela tem 8 páginas; pense em 8 milhões.") }
        switch command {
        case .addColumn: return lang.t("Only the catalog changes. The old rows don't have the column, and whoever reads them gets `NULL`.", "Só o catálogo muda. As linhas antigas não têm a coluna, e quem as lê recebe `NULL`.")
        case .addConstant: return lang.t("Only the catalog changes, and it **keeps the 0**. The old rows get it when read; the new ones already have it written.", "Só o catálogo muda, e ele **guarda o 0**. As linhas antigas o recebem na leitura; as novas já o trazem gravado.")
        case .addNow: return lang.t("`now()` is `STABLE`: it is computed **once**, during the `ALTER`, and kept in the catalog. All the old rows show the instant of the migration.", "`now()` é `STABLE`: é calculado **uma vez**, durante o `ALTER`, e fica no catálogo. Todas as linhas antigas mostram o instante da migração.")
        case .widen: return lang.t("The text on disk doesn't change when the limit grows. Only the catalog does.", "O texto no disco não muda quando o limite aumenta. Só o catálogo muda.")
        case .addRandom where !now.done: return lang.t("`random()` gives a different value per row: there is nothing to keep in the catalog. Every row is **written again**, in another file.", "`random()` dá um valor por linha: não há o que guardar no catálogo. Cada linha é **gravada de novo**, em outro arquivo.")
        case .toBigint where !now.done: return lang.t("A `bigint` takes 8 bytes, and the `int` on disk has 4. Every row is **written again**, in another file.", "Um `bigint` ocupa 8 bytes, e o `int` do disco tem 4. Cada linha é **gravada de novo**, em outro arquivo.")
        case .addRandom, .toBigint: return lang.t("The table points to the new file, and **every index was rebuilt**, even those on other columns.", "A tabela aponta para o arquivo novo, e **todos os índices foram refeitos**, mesmo os de outras colunas.")
        case .check: return now.done
            ? lang.t("No row breaks the rule. Nothing was written, but nobody used the table while it was being read.", "Nenhuma linha quebra a regra. Nada foi gravado, mas ninguém usou a tabela enquanto ela era lida.")
            : lang.t("The rule has to be true for the old rows too: the command **reads the whole table**, holding the strongest lock.", "A regra precisa valer também para as linhas antigas: o comando **lê a tabela inteira**, com o lock mais forte na mão.")
        case .twoSteps:
            if now.begun == 1 { return lang.t("`NOT VALID` only writes the rule in the catalog. It already applies to **new rows**; the old ones are left to check.", "O `NOT VALID` só escreve a regra no catálogo. Ela já vale para as **linhas novas**; as antigas ficam por conferir.") }
            return now.done
                ? lang.t("`convalidated` becomes true. The strong lock lasted an instant; the long part let the application work.", "O `convalidated` vira verdadeiro. O lock forte durou um instante; a parte demorada deixou a aplicação trabalhar.")
                : lang.t("In another transaction, `VALIDATE` reads the table with a lock that **lets others read and write**.", "Em outra transação, o `VALIDATE` lê a tabela com um lock que **deixa os outros ler e gravar**.")
        }
    }
}
