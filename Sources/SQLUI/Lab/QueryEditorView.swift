import AppKit
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// Editor livre contra o banco loja: executa desfazendo ao final ou gravando, mede o plano e
/// mostra resultado e plano lado a lado.
struct QueryEditorView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    @State private var revealLine: LineReveal?
    @State private var outputHeight: CGFloat = 0
    /// O `VSplitView` abre sempre ao meio. Até o primeiro layout o editor tem um teto do tamanho do
    /// texto, e depois o divisor fica livre.
    @State private var opened = false
    @State private var laidOut = false

    private var model: QueryEditorModel { app.queryEditor }

    private var text: Binding<String> {
        let lang = app.language
        return Binding(get: { app.progress.editor ?? QueryEditorModel.defaultText(for: lang) }, set: { app.progress.editor = $0 })
    }

    var body: some View {
        VSplitView {
            CodeEditor(text: text, language: .sql, palette: CodePalette.editor, marks: marks, revealLine: revealLine, onRun: execute)
                .frame(minHeight: 140, maxHeight: opened ? .infinity : openingHeight)
                .onGeometryChange(for: Bool.self) { $0.size.height > 0 } action: { if $0 { laidOut = true } }
            VStack(spacing: 0) {
                controls
                Divider().overlay(Theme.hairline)
                output
            }
            .frame(minHeight: 200, maxHeight: .infinity)
        }
        .task(id: laidOut) {
            // Conta do primeiro layout, e não da abertura: numa máquina lenta ele pode demorar mais que a espera.
            guard laidOut, (try? await Task.sleep(for: .milliseconds(400))) != nil else { return }
            opened = true
        }
    }

    private var openingHeight: CGFloat {
        let lines = text.wrappedValue.split(separator: "\n", omittingEmptySubsequences: false).count
        return min(max(CGFloat(lines) * 17 * scale + 40, 180), max(pane.size.height * 0.4, 180))
    }

    /// A altura para uma tabela na área de resultado, sem o rótulo, o respiro e a faixa de números.
    /// Com mais de um resultado, o começo do seguinte aparece embaixo. O `ResultGrid` multiplica
    /// pela escala do texto.
    private func gridHeight(_ run: ScriptRun) -> CGFloat {
        let several = run.statements.count { $0.result?.hasRows == true } > 1
        return max((outputHeight - 150 * scale) * (several ? 0.7 : 1), 160) / scale
    }

    private var marks: [LineMark] {
        guard let run = model.run, model.source == text.wrappedValue, let mark = run.errorLine(in: text.wrappedValue) else { return [] }
        return [mark]
    }

    private var controls: some View {
        let editor = model
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                outputPicker(editor)
                Spacer(minLength: 8)
                transactionPicker(editor).pickerStyle(.segmented).fixedSize()
                actions(editor)
            }
            HStack(spacing: 10) {
                outputPicker(editor)
                Spacer(minLength: 8)
                transactionPicker(editor).pickerStyle(.menu).fixedSize()
                actions(editor)
            }
            // Com letra grande na janela mínima nem o menu cabe ao lado dos botões.
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    outputPicker(editor)
                    Spacer(minLength: 8)
                    transactionPicker(editor).pickerStyle(.menu).fixedSize()
                }
                actions(editor).frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .figureControls()
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    @ViewBuilder private func outputPicker(_ editor: QueryEditorModel) -> some View {
        let lang = app.language
        @Bindable var editor = editor
        if editor.run?.plan != nil || editor.run?.planError != nil {
            Picker(lang.t("Output", "Saída"), selection: $editor.output) {
                Text(lang.t("Result", "Resultado")).tag(QueryEditorModel.Output.result)
                Text(lang.t("Plan", "Plano")).tag(QueryEditorModel.Output.plan)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
        } else {
            LabelText(lang.t("Result", "Resultado")).fixedSize()
        }
        if editor.running { ProgressView().controlSize(.small) }
    }

    private func transactionPicker(_ editor: QueryEditorModel) -> some View {
        let lang = app.language
        @Bindable var editor = editor
        return Picker(lang.t("Transaction", "Transação"), selection: $editor.mode) {
            Text(lang.t("Roll back", "Desfazer ao final")).tag(RunMode.rollback)
            Text(lang.t("Commit (COMMIT)", "Gravar (COMMIT)")).tag(RunMode.commit)
        }
        .labelsHidden()
        .help(transactionHelp(editor.mode, lang: lang))
    }

    private func actions(_ editor: QueryEditorModel) -> some View {
        let lang = app.language
        return HStack(spacing: 8) {
            Button(action: explain) {
                Label(lang.t("Explain", "Explicar"), systemImage: "chart.bar.doc.horizontal")
                    .fixedSize()
            }
            .buttonStyle(.bordered)
            .disabled(!app.db.isReady || editor.running)
            .help(lang.t("Runs without saving and measures the last query's plan (EXPLAIN ANALYZE)", "Roda sem gravar e mede o plano da última consulta (EXPLAIN ANALYZE)"))
            if editor.running {
                Button { app.db.cancel(editor.ticket) } label: {
                    Label(lang.t("Stop", "Interromper"), systemImage: "stop.fill")
                        .fixedSize()
                }
                .buttonStyle(.bordered)
            } else {
                Button(action: execute) {
                    HStack(spacing: 6) {
                        Label(lang.t("Run", "Executar"), systemImage: "play.fill")
                        KeyHint(keys: "⌘↩")
                    }
                    .fixedSize()
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!app.db.isReady)
            }
        }
    }

    private func transactionHelp(_ mode: RunMode, lang: AppLanguage) -> String {
        mode == .commit
            ? lang.t("Changes are committed to the loja database (you can reset it from the Database menu)", "O que o script mudar fica gravado no banco loja (dá para restaurar o banco pelo menu do PostgreSQL)")
            : lang.t("The script runs inside BEGIN … ROLLBACK: nothing is persisted, even if it has a COMMIT", "O script roda dentro de BEGIN … ROLLBACK: nada fica gravado, mesmo que tenha COMMIT")
    }

    @ViewBuilder private var output: some View {
        let lang = app.language
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if model.running, model.ticket?.waiting == true { WaitingTurn() }
                if let failure = model.failure {
                    if failure.interrupted {
                        ErrorBox(error: failure)
                    } else {
                        ErrorBox(title: lang.t("Could not execute", "Não deu para executar"), message: failure.message)
                    }
                } else if let run = model.run {
                    if model.output == .plan {
                        planOutput(run)
                    } else {
                        RunOutputView(run: run, maxHeight: gridHeight(run))
                        if run.mode == .rollback, ["25001", "2D000"].contains(run.error?.code) {
                            Text(model.history.first?.explained == true ? lang.t(
                                "Explain runs the script inside a transaction that it rolls back, and this command doesn't run inside one. Take it out to see the plan of the query.",
                                "O Explicar roda o script dentro de uma transação que ele desfaz, e este comando não roda dentro de uma. Tire-o para ver o plano da consulta."
                            ) : lang.t(
                                "This command can't be undone, so it doesn't run with \"Roll back\" selected. To run it, select \"Commit (COMMIT)\".",
                                "Este comando não pode ser desfeito, então não roda em \"Desfazer ao final\". Para rodar, escolha \"Gravar (COMMIT)\"."
                            ))
                                .font(Theme.scaled(12, scale: scale))
                                .foregroundStyle(Theme.secondary)
                        }
                        if run.plan == nil, run.planError == nil, !run.statements.isEmpty, model.history.first?.explained == true, run.error == nil {
                            Text(lang.t(
                                "A plan is only shown when the script ends with a query: SELECT, or INSERT, UPDATE, and DELETE.",
                                "O plano só aparece quando o script termina numa consulta: SELECT, ou INSERT, UPDATE e DELETE."
                            ))
                                .font(Theme.scaled(12, scale: scale))
                                .foregroundStyle(Theme.secondary)
                        }
                    }
                } else if !app.db.isReady {
                    DatabaseWaitingState(db: app.db)
                } else {
                    placeholder
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { outputHeight = $0 }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .motionSafeAnimation(.smooth, value: model.output)
    }

    @ViewBuilder private func planOutput(_ run: ScriptRun) -> some View {
        let lang = app.language
        if let plan = run.plan {
            if let sql = run.planSQL, run.statements.count > 1 {
                HStack(spacing: 6) {
                    LabelText(lang.t("Plan for", "Plano de"))
                    Text(SQLText.excerpt(sql, limit: 60))
                        .font(Theme.scaled(11, scale: scale, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(1)
                }
            }
            PlanTreeView(plan: plan)
                .well(padding: 12)
        } else if let e = run.planError {
            ErrorBox(title: lang.t("Could not measure plan", "Não deu para medir o plano"), message: e)
        }
    }

    private var placeholder: some View {
        let lang = app.language
        return EmptyState(
            symbol: "terminal",
            title: lang.t("Write SQL and press ⌘↩", "Escreva SQL e aperte ⌘↩"),
            message: lang.t(
                "Everything runs inside a rolled-back transaction unless \"Commit (COMMIT)\" is selected. \"Explain\" measures the last query's plan.",
                "Tudo roda numa transação desfeita ao final, salvo em \"Gravar (COMMIT)\". \"Explicar\" mede o plano da última consulta."
            )
        )
        .padding(.top, 24)
    }

    private func execute() {
        guard !model.running else { return }
        let sql = text.wrappedValue
        Task {
            await model.execute(sql, db: app.db)
            revealError(in: sql)
        }
    }

    private func explain() {
        guard !model.running else { return }
        let sql = text.wrappedValue
        Task {
            await model.explain(sql, db: app.db)
            revealError(in: sql)
        }
    }

    private func revealError(in sql: String) {
        if let line = model.run?.errorLine(in: sql)?.line { revealLine = LineReveal(line: line) }
    }
}

/// O painel lateral do editor: tabelas e colunas da loja para inserir no texto, e o histórico.
struct QueryEditorInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @State private var openTables: Set<String> = []

    var body: some View {
        let lang = app.language
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    LabelText(lang.t("Lab", "Laboratório"), color: Catalog.lab)
                    Text(lang.t("Query editor", "Editor de consultas"))
                        .font(Theme.panelTitle(scale))
                        .foregroundStyle(Theme.text)
                }
                section(lang.t("Tables in loja", "Tabelas da loja")) {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(tables) { table in
                            tableRow(table)
                        }
                    }
                    Text(lang.t("Click a name to append it to the editor; right-click to copy.", "Clique num nome para colocá-lo no fim do editor; o menu de contexto copia."))
                        .font(Theme.scaled(12, scale: scale))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                section(lang.t("History", "Histórico")) {
                    history
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
        .task(id: "\(app.db.generation)-\(app.db.isReady)-\(app.queryEditor.writes)") {
            await app.queryEditor.loadTables(app.db)
        }
    }

    /// As do banco agora; até a primeira leitura, as da loja original.
    private var tables: [EditorTable] {
        app.queryEditor.tables ?? app.info.storeTables.map { table in
            EditorTable(name: table.name, rows: table.rows, columns: table.columns.map { .init(name: $0.name, type: $0.type, key: $0.key) })
        }
    }

    private func tableRow(_ table: EditorTable) -> some View {
        let open = Binding(
            get: { openTables.contains(table.name) },
            set: { if $0 { openTables.insert(table.name) } else { openTables.remove(table.name) } }
        )
        let count = Numbers.integer(table.rows, language: app.language)
        let rowsLabel = table.rows == 1 ? app.language.t("1 row", "1 linha") : app.language.t("\(count) rows", "\(count) linhas")
        return DisclosureGroup(isExpanded: open) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(table.columns, id: \.name) { column in
                    NameButton(name: column.name, insert: insert) {
                        HStack(spacing: 6) {
                            Text(column.name)
                                .font(Theme.scaled(12, scale: scale, design: .monospaced))
                                .foregroundStyle(Theme.text)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            if !column.key.isEmpty {
                                Text(column.key)
                                    .font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(column.key.hasPrefix("PK") ? Theme.warn : Theme.link)
                                    .lineLimit(1)
                                    .fixedSize()
                            }
                            Spacer(minLength: 6)
                            Text(column.type)
                                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                                .foregroundStyle(Theme.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .padding(.leading, 4)
        } label: {
            NameButton(name: table.name, insert: insert) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        Image(systemName: "tablecells")
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(Theme.secondary)
                        Text(table.name)
                            .font(Theme.scaled(13, scale: scale, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Theme.text)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 6)
                        Text(rowsLabel)
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                            .monospacedDigit()
                            .foregroundStyle(Theme.secondary)
                            .fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Image(systemName: "tablecells")
                                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                                .foregroundStyle(Theme.secondary)
                            Text(table.name)
                                .font(Theme.scaled(13, scale: scale, weight: .semibold, design: .monospaced))
                                .foregroundStyle(Theme.text)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Text(rowsLabel)
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                            .monospacedDigit()
                            .foregroundStyle(Theme.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder private var history: some View {
        let lang = app.language
        let entries = app.queryEditor.history
        if entries.isEmpty {
            Text(lang.t(
                "Your last \(QueryEditorModel.historyLimit) runs appear here. Click one to restore it to the editor.",
                "As últimas \(QueryEditorModel.historyLimit) execuções aparecem aqui. Clique numa para trazer o texto de volta ao editor."
            ))
                .font(Theme.scaled(12, scale: scale))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(entries) { entry in
                    HistoryRow(entry: entry) { app.progress.editor = entry.sql }
                }
            }
            Button(lang.t("Clear history", "Limpar histórico")) { app.queryEditor.clearHistory() }
                .buttonStyle(.borderless)
                .font(Theme.scaled(12, scale: scale))
        }
    }

    /// Acrescenta o nome no fim do texto, com um espaço quando ele não terminaria colado.
    private func insert(_ name: String) {
        let current = app.progress.editor ?? QueryEditorModel.defaultText(for: app.language)
        let joiner = current.last.map { $0.isWhitespace || "(,.".contains($0) } ?? true ? "" : " "
        app.progress.editor = current + joiner + name
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LabelText(title)
            content()
        }
    }
}

/// Um nome clicável do painel: insere no editor; o menu de contexto também copia.
private struct NameButton<Label: View>: View {
    @Environment(\.appLanguage) private var lang
    let name: String
    let insert: (String) -> Void
    @ViewBuilder let label: Label
    @State private var hovered = false

    var body: some View {
        Button { insert(name) } label: {
            label
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
                .background(hovered ? Theme.hover : .clear, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(lang.t("Insert \(name) into editor", "Inserir \(name) no editor"))
        .contextMenu {
            Button(lang.t("Insert into editor", "Inserir no editor")) { insert(name) }
            Button(lang.t("Copy", "Copiar")) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(name, forType: .string)
            }
        }
    }
}

private struct HistoryRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let entry: QueryHistoryEntry
    let restore: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: restore) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: entry.ok ? "checkmark.circle.fill" : "xmark.octagon.fill")
                    .font(Theme.scaled(10, scale: scale))
                    .foregroundStyle(entry.ok ? Theme.pass : Theme.fail)
                    .accessibilityLabel(entry.ok ? lang.t("ran", "rodou") : lang.t("failed", "falhou"))
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.firstLine)
                        .font(Theme.scaled(12, scale: scale, design: .monospaced))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    HStack(spacing: 6) {
                        Text(entry.date.formatted(.dateTime.hour().minute().second().locale(lang.locale)))
                        Text(entry.summary).lineLimit(1)
                        if entry.explained { Text(lang.t("· plan", "· plano")) }
                    }
                    .font(Theme.scaled(11, scale: scale))
                    .foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
            .background(hovered ? Theme.hover : .clear, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(entry.sql)
    }
}
