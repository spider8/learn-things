import DatabaseCore
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI

/// Banco de bolso: comandos à esquerda; à direita o arquivo, em páginas ou em árvore, com o que o
/// último comando tocou.
struct PocketView: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang

    var body: some View {
        GeometryReader { geo in
            let wide = min(geo.size.width, Theme.labMaxWidth) - 48 >= 980
            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(
                    title: lang.t("Pocket Database", "Banco de bolso"),
                    subtitle: lang.t(
                        "A file in SQLite's format. Every command goes through the pieces and lights up the pages it touched.",
                        "Um arquivo no formato do SQLite. Cada comando passa pelas peças e acende as páginas que tocou."
                    ),
                    stacksBelow: 700
                ) { PocketControls() }
                Notices()
                if wide {
                    HStack(alignment: .top, spacing: 14) {
                        Console().frame(width: min(max(geo.size.width * 0.4, 380), 560))
                        FilePanel()
                    }
                    .frame(maxHeight: .infinity)
                } else if geo.size.height >= 680 {
                    // Um sobre o outro, dividindo a altura: o mapa e o passo a passo ficam à vista
                    // sem rolar a tela.
                    VStack(spacing: 14) {
                        Console().frame(maxHeight: .infinity)
                        FilePanel().frame(maxHeight: .infinity)
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 14) {
                            Console().frame(height: max(geo.size.height * 0.55, 320))
                            FilePanel().frame(height: max(geo.size.height * 0.6, 340))
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 16)
            .frame(maxWidth: Theme.labMaxWidth, maxHeight: .infinity, alignment: .top)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .task { await lab.loadIfNeeded() }
    }
}

struct PocketControls: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.headerIsStacked) private var stacked

    var body: some View {
        @Bindable var lab = lab
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { content($lab.myPieces) }
            VStack(alignment: stacked ? .leading : .trailing, spacing: 6) { content($lab.myPieces) }
        }
        .controlSize(stacked ? .small : .regular)
    }

    @ViewBuilder private func content(_ mine: Binding<Bool>) -> some View {
        Picker(lang.t("Pieces", "Peças"), selection: mine) {
            Text(lang.t("Reference", "Referência")).tag(false)
            Text(lang.t("My pieces", "Minhas peças")).tag(true)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .help(lang.t("Run the commands with the reference pieces or with the ones you wrote",
                     "Rodar os comandos com as peças de referência ou com as que você escreveu"))
        HStack(spacing: 8) {
            Button {
                Task { await lab.checkWithSQLite() }
            } label: {
                Label(lang.t("Check with SQLite", "Conferir com o SQLite"), systemImage: "checkmark.seal")
            }
            .help(lang.t("Open this file with /usr/bin/sqlite3 and run PRAGMA integrity_check",
                         "Abrir este arquivo com o /usr/bin/sqlite3 e rodar PRAGMA integrity_check"))
            Menu {
                Button(lang.t("Export…", "Exportar…")) { Task { await lab.export() } }
                Divider()
                Button(lang.t("New Empty Database", "Novo banco vazio"), role: .destructive) { Task { await lab.newDatabase() } }
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(lang.t("More", "Mais"))
            .help(lang.t("Export the file or start an empty one", "Exportar o arquivo ou começar um vazio"))
        }
        .disabled(lab.running)
    }
}

/// O que o laboratório precisa dizer antes de tudo: uma peça do aluno que não carregou, o motor
/// que falhou, o resultado da conferência com o SQLite.
private struct Notices: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let failure = lab.failure {
                note(symbol: "exclamationmark.triangle.fill", color: Theme.fail, text: failure)
            }
            if let refused = lab.refused {
                note(symbol: "exclamationmark.triangle.fill", color: Theme.warn, text: lang.t(
                    "\(refused.file).ts did not load, so the lab is using the reference pieces. \(refused.message)",
                    "O \(refused.file).ts não carregou, e o laboratório está com as peças de referência. \(refused.message)"))
            } else if lab.myPieces {
                let mine = lab.minePieces.map(\.file.name)
                note(symbol: "person.fill.checkmark", color: Theme.pass, text: mine.isEmpty
                     ? lang.t("None of your pieces passes every test yet: all the commands run on the reference.",
                              "Nenhuma peça sua passa em todos os testes ainda: os comandos rodam na referência.")
                     : lang.t("Your pieces in use: \(mine.joined(separator: ", ")). The rest is the reference.",
                              "Suas peças em uso: \(mine.joined(separator: ", ")). O resto é a referência."))
            }
            if let check = lab.check { CheckNote(check: check) }
        }
    }

    private func note(symbol: String, color: Color, text: String) -> some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol).foregroundStyle(color)
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
        .foregroundStyle(Theme.text)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }
}

private struct CheckNote: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let check: PocketLab.Check

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            switch check {
            case .running:
                ProgressView().controlSize(.small)
                Text(lang.t("Opening the file with sqlite3…", "Abrindo o arquivo com o sqlite3…"))
            case .failed(let message):
                Image(systemName: "xmark.octagon.fill").foregroundStyle(Theme.fail)
                Text(message).textSelection(.enabled)
            case .done(let report, let ours):
                Image(systemName: report.isOK && countsAgree(report, ours) ? "checkmark.seal.fill" : "xmark.octagon.fill")
                    .foregroundStyle(report.isOK && countsAgree(report, ours) ? Theme.pass : Theme.fail)
                VStack(alignment: .leading, spacing: 4) {
                    Text(report.isOK
                         ? lang.t("SQLite \(report.version) read every page: integrity_check says ok.",
                                  "O SQLite \(report.version) leu todas as páginas: o integrity_check diz ok.")
                         : lang.t("SQLite \(report.version) says the file is malformed:", "O SQLite \(report.version) diz que o arquivo está malformado:"))
                        .fontWeight(.semibold)
                    if !report.isOK {
                        Text(report.integrity.prefix(6).joined(separator: "\n"))
                            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced())
                            .textSelection(.enabled)
                    }
                    ForEach(report.counts.keys.sorted(), id: \.self) { table in
                        let theirs = report.counts[table] ?? -1
                        let mine = ours[table] ?? -1
                        Text(theirs == mine
                             ? "\(table): " + lang.count(theirs, "row", "rows", "linha", "linhas") + lang.t(" in both", " nos dois")
                             : lang.t("\(table): SQLite counts \(theirs) rows, your database \(mine)", "\(table): o SQLite conta \(theirs) linhas, o seu banco \(mine)"))
                            .foregroundStyle(theirs == mine ? Theme.secondary : Theme.fail)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
        .foregroundStyle(Theme.text)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    private func countsAgree(_ report: SQLiteCheck.Report, _ ours: [String: Int]) -> Bool {
        report.counts.allSatisfy { ours[$0.key] == $0.value }
    }
}

// MARK: Console

private struct Console: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var lab = lab
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if lab.history.isEmpty { welcome }
                        ForEach(lab.history) { entry in
                            EntryView(entry: entry).id(entry.id)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onChange(of: lab.history.count) {
                    if let last = lab.history.last { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
            Divider().overlay(Theme.hairline)
            VStack(alignment: .leading, spacing: 8) {
                FlowLayout(spacing: 6) {
                    ForEach(lab.suggestions(), id: \.self) { sql in
                        Button(sql) { Task { await lab.run(sql) } }
                            .buttonStyle(.plain)
                            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced())
                            .foregroundStyle(Theme.link)
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
                            .help(lang.t("Run this command", "Rodar este comando"))
                    }
                }
                HStack(spacing: 8) {
                    TextField(lang.t("A command, like SELECT * FROM …", "Um comando, como SELECT * FROM …"), text: $lab.input, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4).monospaced())
                        .lineLimit(1...4)
                        .focused($focused)
                        .onSubmit { Task { await lab.run() } }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
                        .accessibilityLabel(lang.t("Command", "Comando"))
                    Button {
                        Task { await lab.run() }
                    } label: {
                        if lab.running {
                            ProgressView().controlSize(.small)
                        } else {
                            Label(lang.t("Run", "Rodar"), systemImage: "play.fill")
                        }
                    }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(lab.input.trimmingCharacters(in: .whitespaces).isEmpty || lab.running)
                    .help(lang.t("Run the command (⌘↩)", "Rodar o comando (⌘↩)"))
                }
            }
            .padding(12)
        }
        .card()
        .onAppear { focused = true }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(lang.t("An empty file: one page, the file header and an empty sqlite_schema.",
                        "Um arquivo vazio: uma página, o cabeçalho do arquivo e a sqlite_schema vazia."))
                .foregroundStyle(Theme.text)
            Text(lang.t(
                "Commands: CREATE TABLE (STRICT, with INTEGER, REAL and TEXT), CREATE INDEX on one column, INSERT, SELECT and DELETE with WHERE on equality or a range, joined by AND, LIMIT, EXPLAIN QUERY PLAN, and .fill <table> <n> for sample rows.",
                "Comandos: CREATE TABLE (STRICT, com INTEGER, REAL e TEXT), CREATE INDEX numa coluna, INSERT, SELECT e DELETE com WHERE de igualdade ou intervalo, ligados por AND, LIMIT, EXPLAIN QUERY PLAN, e .fill <tabela> <n> para linhas de exemplo."
            ))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
    }
}

private struct EntryView: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let entry: PocketLab.Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("›").foregroundStyle(Theme.tertiary)
                Text(entry.sql)
                    .foregroundStyle(Theme.text)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if entry.mine {
                    Spacer(minLength: 4)
                    Text(lang.t("my pieces", "minhas peças"))
                        .font(Theme.label(9.5, scale: scale))
                        .foregroundStyle(Theme.pass)
                }
            }
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold).monospaced())
            outcome
        }
    }

    @ViewBuilder private var outcome: some View {
        switch entry.outcome {
        case .timeout:
            problem(lang.t("The command took too long and was stopped: probably an infinite loop in a piece. Nothing changed in the file.",
                           "O comando passou do prazo e foi interrompido: provável laço infinito numa peça. Nada mudou no arquivo."))
        case .failed(let message):
            problem(message)
        case .result(let result):
            if let error = result.error {
                problem(error + (result.sqlError == true ? "" : lang.t(" Nothing changed in the file.", " Nada mudou no arquivo.")))
            } else {
                if let columns = result.columns, !columns.isEmpty, let rows = result.rows {
                    ResultTable(columns: columns, rows: rows, total: result.total ?? rows.count)
                }
                if let message = result.message {
                    Text(message).foregroundStyle(Theme.secondary)
                }
                if let plan = result.plan, !plan.isEmpty {
                    Text(Self.planText(plan))
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced())
                        .foregroundStyle(TokenPalette.type)
                        .textSelection(.enabled)
                }
                Text(stats(result))
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.35).monospacedDigit())
                    .foregroundStyle(Theme.tertiary)
            }
        }
    }

    /// As linhas do plano como o `sqlite3` desenha o EXPLAIN QUERY PLAN.
    static func planText(_ lines: [String]) -> String {
        (["QUERY PLAN"] + lines.enumerated().map { i, line in (i == lines.count - 1 ? "`--" : "|--") + line })
            .joined(separator: "\n")
    }

    private func stats(_ r: CommandResult) -> String {
        let splits = r.events.filter { $0.kind == "split" }.count
        let pages = Set(r.events.compactMap(\.page)).count
        var parts = [
            lang.count(pages, "page touched", "pages touched", "página tocada", "páginas tocadas"),
            lang.t("\(r.reads) read from disk", r.reads == 1 ? "1 lida do disco" : "\(r.reads) lidas do disco"),
            lang.t("\(r.writes) written", r.writes == 1 ? "1 gravada" : "\(r.writes) gravadas"),
        ]
        if splits > 0 { parts.append(lang.count(splits, "split", "splits", "divisão", "divisões")) }
        return parts.joined(separator: " · ")
    }

    private func problem(_ text: String) -> some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        } icon: {
            Image(systemName: "xmark.circle.fill")
        }
        .foregroundStyle(Theme.fail)
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
    }
}

private struct ResultTable: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let columns: [String]
    let rows: [[JSONValue]]
    let total: Int
    static let shown = 8

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ScrollView(.horizontal) {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 3) {
                    GridRow {
                        ForEach(columns, id: \.self) { Text($0).fontWeight(.semibold).foregroundStyle(Theme.secondary) }
                    }
                    Divider().overlay(Theme.hairline)
                    ForEach(Array(rows.prefix(Self.shown).enumerated()), id: \.offset) { _, row in
                        GridRow {
                            ForEach(Array(row.enumerated()), id: \.offset) { _, value in
                                Text(Self.text(value)).foregroundStyle(value == .null ? Theme.tertiary : Theme.text).lineLimit(1)
                            }
                        }
                    }
                }
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35).monospaced())
                .padding(.vertical, 2)
            }
            .scrollBounceBehavior(.basedOnSize)
            Text(total == 0 ? lang.t("no rows", "nenhuma linha")
                 : total > Self.shown ? lang.t("\(total) rows; showing \(Self.shown)", "\(total) linhas; mostrando \(Self.shown)")
                 : lang.count(total, "row", "rows", "linha", "linhas"))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.35).monospacedDigit())
                .foregroundStyle(Theme.tertiary)
        }
    }

    static func text(_ value: JSONValue) -> String {
        switch value {
        case .null: "NULL"
        case .string(let s): "'\(s)'"
        case .number(let n): n == n.rounded() && abs(n) < 1e15 ? String(Int(n)) : String(n)
        case .bool(let b): String(b)
        default: "…"
        }
    }
}

// MARK: O arquivo

private struct FilePanel: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        @Bindable var lab = lab
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Picker(lang.t("View", "Ver"), selection: $lab.view) {
                    Text(lang.t("Pages", "Páginas")).tag(PocketLab.View.map)
                    Text(lang.t("Tree", "Árvore")).tag(PocketLab.View.tree)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                if lab.view == .tree, !lab.overview.schema.isEmpty {
                    Picker(lang.t("Tree of", "Árvore de"), selection: $lab.treeRoot) {
                        ForEach(lab.overview.schema) { entry in
                            Text(entry.isIndex ? lang.t("index \(entry.name)", "índice \(entry.name)") : entry.name).tag(Optional(entry.name))
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                Spacer(minLength: 8)
                // O resumo inteiro, ou só o número de páginas, ou nada: nunca um pedaço cortado.
                ViewThatFits(in: .horizontal) {
                    Text(summary)
                    Text(lang.count(lab.overview.pageCount, "page", "pages", "página", "páginas"))
                    Color.clear.frame(width: 0, height: 0)
                }
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospacedDigit())
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
            }
            ScrollView {
                Group {
                    switch lab.view {
                    case .map: PageMap()
                    case .tree: TreeView()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 2)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(minHeight: 200, maxHeight: .infinity)
            StepBar()
        }
        .padding(14)
        .card()
    }

    private var summary: String {
        let o = lab.overview
        return lang.count(o.pageCount, "page", "pages", "página", "páginas")
            + lang.t(" · \(o.pageCount * 4) KB · \(o.freeCount) free · change \(o.changeCounter)",
                     " · \(o.pageCount * 4) KB · \(o.freeCount) \(o.freeCount == 1 ? "livre" : "livres") · mudança \(o.changeCounter)")
    }
}

/// Cada página do arquivo, em ordem, com o tipo, quanto está ocupado e se o último comando a tocou.
private struct PageMap: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let touched = lab.touched
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 76 * min(scale, 1.3), maximum: 116), spacing: 6)], spacing: 6) {
                ForEach(lab.overview.pages) { page in
                    PageTile(page: page, selected: lab.selectedPage == page.n,
                             touched: touched.all.contains(page.n), current: touched.current == page.n) {
                        lab.selectedPage = lab.selectedPage == page.n ? nil : page.n
                    }
                }
            }
            Legend()
            PagePreview()
        }
    }
}

/// A página escolhida no mapa, em áreas de bytes; os bytes um a um ficam no painel.
private struct PagePreview: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let page = lab.pageDetail ?? lab.stepPage {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(lang.t("Page \(page.n) · \(page.pageKind.name(lang)) · ", "Página \(page.n) · \(page.pageKind.name(lang)) · ")
                         + lang.count(page.cellCount, "cell", "cells", "célula", "células")
                         + lang.t(" · \(page.free) bytes free", " · \(page.free) bytes livres"))
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.text)
                    if lab.pageDetail == nil {
                        Text(lang.t("the step below; pick another on the map", "a do passo abaixo; escolha outra no mapa"))
                            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(Theme.tertiary)
                    }
                }
                PageLayoutBar(layout: PageLayout(page))
            } else {
                Text(lang.t("Pick a page to see how its 4,096 bytes are laid out.",
                            "Escolha uma página para ver como os 4.096 bytes dela se dividem."))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.tertiary)
            }
        }
        .padding(.top, 6)
    }
}

private struct PageTile: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let page: PageInfo
    let selected: Bool
    let touched: Bool
    let current: Bool
    let action: () -> Void

    var body: some View {
        let color = PagePalette.color(page.pageKind)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text("\(page.n)")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.3, weight: .bold).monospacedDigit())
                        .foregroundStyle(Theme.text)
                    Spacer(minLength: 0)
                    Circle().fill(color).frame(width: 7, height: 7)
                }
                Text(page.owner ?? lang.t("free", "livre"))
                    .font(Theme.scaled(10, scale: scale, maxFactor: 1.3))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.progressTrack.opacity(0.6))
                        Capsule().fill(color).frame(width: proxy.size.width * CGFloat(page.used) / 4096)
                    }
                }
                .frame(height: 4)
            }
            .padding(7)
            .background(current ? Theme.warn.opacity(0.28) : (touched ? Theme.warn.opacity(0.12) : Theme.fill),
                        in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                    .strokeBorder(selected ? Theme.link : (current ? Theme.warn : (touched ? Theme.warn.opacity(0.6) : Theme.hairline)),
                                  lineWidth: selected || current ? 2 : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(lang.t("Page \(page.n): \(page.pageKind.name(lang)), \(page.cells) cells, \(page.used) of 4096 bytes used",
                     "Página \(page.n): \(page.pageKind.name(lang)), \(page.cells) células, \(page.used) de 4096 bytes usados"))
        .accessibilityLabel(lang.t("Page \(page.n), \(page.pageKind.name(lang)), \(page.owner ?? "")", "Página \(page.n), \(page.pageKind.name(lang)), \(page.owner ?? "")"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct Legend: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        FlowLayout(spacing: 12) {
            ForEach([PageKind.tableLeaf, .tableInterior, .indexLeaf, .indexInterior, .free], id: \.self) { kind in
                HStack(spacing: 5) {
                    Circle().fill(PagePalette.color(kind)).frame(width: 7, height: 7)
                    Text(kind.name(lang))
                }
            }
            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 2).strokeBorder(Theme.warn, lineWidth: 2).frame(width: 10, height: 10)
                Text(lang.t("touched by the last command", "tocada pelo último comando"))
            }
        }
        .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
        .foregroundStyle(Theme.secondary)
    }
}

private struct TreeView: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        if let tree = lab.tree {
            let levels = tree.levels
            VStack(alignment: .leading, spacing: 12) {
                Text(lang.t("\(levels.count) levels · \(levels.last?.count ?? 0) leaves · root on page \(tree.page)",
                            "\(levels.count) níveis · \(levels.last?.count ?? 0) folhas · raiz na página \(tree.page)"))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospacedDigit())
                    .foregroundStyle(Theme.secondary)
                TreeLevels(levels: levels.map { $0.map(TreeBox.init) }, selected: lab.selectedPage,
                           highlighted: lab.touched.all) { page in
                    lab.selectedPage = lab.selectedPage == page ? nil : page
                }
            }
        } else {
            Text(lang.t("Create a table to see its tree.", "Crie uma tabela para ver a árvore dela."))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
        }
    }
}

/// O rastro do último comando, passo a passo: o mapa acende as páginas até o passo escolhido.
private struct StepBar: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let events = lab.lastEvents
        if !events.isEmpty {
            let index = min(lab.step ?? events.count - 1, events.count - 1)
            VStack(alignment: .leading, spacing: 6) {
                Divider().overlay(Theme.hairline)
                HStack(spacing: 8) {
                    Button { lab.step = max(index - 1, 0) } label: { Image(systemName: "chevron.left") }
                        .disabled(index == 0)
                        .help(lang.t("Previous step", "Passo anterior"))
                        .accessibilityLabel(lang.t("Previous step", "Passo anterior"))
                    Button { lab.step = min(index + 1, events.count - 1) } label: { Image(systemName: "chevron.right") }
                        .disabled(index >= events.count - 1)
                        .help(lang.t("Next step", "Passo seguinte"))
                        .accessibilityLabel(lang.t("Next step", "Passo seguinte"))
                    Text(lang.t("Step \(index + 1) of \(events.count)", "Passo \(index + 1) de \(events.count)"))
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                    Text(describe(events[index]))
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if lab.step != nil {
                        Button(lang.t("Whole command", "Comando inteiro")) { lab.step = nil }
                            .controlSize(.small)
                    } else {
                        Button(lang.t("From the start", "Do começo")) { lab.step = 0 }
                            .controlSize(.small)
                    }
                }
                .buttonStyle(.borderless)
            }
        }
    }

    private func describe(_ e: TraceEvent) -> String {
        let n = e.page.map(String.init) ?? "?"
        switch e.kind {
        case "hit": return lang.t("page \(n) was already in the cache", "a página \(n) já estava no cache")
        case "miss": return lang.t("page \(n) is not in the cache", "a página \(n) não está no cache")
        case "read": return lang.t("reads page \(n) from the disk", "lê a página \(n) do disco")
        case "write": return lang.t("writes page \(n) to the disk", "grava a página \(n) no disco")
        case "evict": return lang.t("drops page \(n) from the cache to make room", "tira a página \(n) do cache para abrir espaço")
        case "allocate": return lang.t("allocates page \(n)", "aloca a página \(n)")
        case "free": return lang.t("frees page \(n) to the free list", "libera a página \(n) para a lista de livres")
        case "split":
            let into = (e.into ?? []).map(String.init).joined(separator: lang.t(" and ", " e "))
            return e.root == true
                ? lang.t("splits the root \(n): its halves go to \(into)", "divide a raiz \(n): as metades vão para \(into)")
                : lang.t("splits page \(n) into \(into)", "divide a página \(n) em \(into)")
        default: return "\(e.kind) \(n)"
        }
    }
}
