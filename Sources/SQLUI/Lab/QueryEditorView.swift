import AppKit
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// Editor livre contra o banco loja: executa desfazendo ao final ou gravando, mede o plano e
/// mostra resultado e plano lado a lado.
struct QueryEditorView: View {
    @Environment(CourseModel.self) private var app
    @State private var revealLine: LineReveal?

    private var model: QueryEditorModel { app.queryEditor }

    private var text: Binding<String> {
        let lang = app.language
        return Binding(get: { app.progress.editor ?? QueryEditorModel.defaultText(for: lang) }, set: { app.progress.editor = $0 })
    }

    var body: some View {
        VSplitView {
            CodeEditor(text: text, language: .sql, palette: CodePalette.editor, marks: marks, revealLine: revealLine, onRun: execute)
                .frame(minHeight: 140, idealHeight: 280)
            VStack(spacing: 0) {
                controls
                Divider().overlay(Theme.hairline)
                output
            }
            .frame(minHeight: 200)
        }
    }

    private var marks: [LineMark] {
        guard let run = model.run, model.source == text.wrappedValue, let mark = run.errorLine(in: text.wrappedValue) else { return [] }
        return [mark]
    }

    private var controls: some View {
        let lang = app.language
        @Bindable var editor = model
        return HStack(spacing: 12) {
            if editor.run?.plan != nil || editor.run?.planError != nil {
                Picker(lang.t("Output", "Saída"), selection: $editor.output) {
                    Text(lang.t("Result", "Resultado")).tag(QueryEditorModel.Output.result)
                    Text(lang.t("Plan", "Plano")).tag(QueryEditorModel.Output.plan)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            } else {
                LabelText(lang.t("Result", "Resultado"))
            }
            if editor.running { ProgressView().controlSize(.small) }
            Spacer(minLength: 8)
            Picker(lang.t("Transaction", "Transação"), selection: $editor.mode) {
                Text(lang.t("Roll back", "Desfazer ao final")).tag(RunMode.rollback)
                Text(lang.t("Commit (COMMIT)", "Gravar (COMMIT)")).tag(RunMode.commit)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .help(editor.mode == .commit
                ? lang.t("Changes are committed to the loja database (you can reset it from the Database menu)", "O que o script mudar fica gravado no banco loja (dá para restaurar o banco pelo menu do PostgreSQL)")
                : lang.t("The script runs inside BEGIN … ROLLBACK: nothing is persisted", "O script roda dentro de BEGIN … ROLLBACK: nada fica gravado"))
            ActionBar {
                Button(action: explain) { Label(lang.t("Explain", "Explicar"), systemImage: "chart.bar.doc.horizontal") }
                    .buttonStyle(.glass)
                    .disabled(!app.db.isReady || editor.running)
                    .help(lang.t("Runs without saving and measures the last query's plan (EXPLAIN ANALYZE)", "Roda sem gravar e mede o plano da última consulta (EXPLAIN ANALYZE)"))
                if editor.running {
                    Button { app.db.cancelRunning() } label: { Label(lang.t("Stop", "Interromper"), systemImage: "stop.fill") }
                        .buttonStyle(.glass)
                } else {
                    Button(action: execute) {
                        HStack(spacing: 8) {
                            Label(lang.t("Run", "Executar"), systemImage: "play.fill")
                            KeyHint(keys: "⌘↩")
                        }
                        .fixedSize()
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Theme.accent)
                    .disabled(!app.db.isReady)
                }
            }
        }
        .controlSize(.small)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    @ViewBuilder private var output: some View {
        let lang = app.language
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let failure = model.failure {
                    ErrorBox(title: lang.t("Could not execute", "Não deu para executar"), message: failure)
                } else if let run = model.run {
                    if model.output == .plan {
                        planOutput(run)
                    } else {
                        RunOutputView(run: run, maxHeight: 420)
                        if run.plan == nil, run.planError == nil, model.history.first?.explained == true, run.error == nil {
                            Text(lang.t(
                                "A plan is only shown when the script ends with a query: SELECT, or INSERT, UPDATE, and DELETE.",
                                "O plano só aparece quando o script termina numa consulta: SELECT, ou INSERT, UPDATE e DELETE."
                            ))
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.secondary)
                        }
                    }
                } else {
                    placeholder
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .animation(.smooth, value: model.output)
    }

    @ViewBuilder private func planOutput(_ run: ScriptRun) -> some View {
        let lang = app.language
        if let plan = run.plan {
            if let sql = run.planSQL, run.statements.count > 1 {
                HStack(spacing: 6) {
                    LabelText(lang.t("Plan for", "Plano de"))
                    Text(SQLText.leadingWords(sql, count: 6))
                        .font(.system(size: 11, design: .monospaced))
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
                section(lang.t("Tables in loja", "Tabelas da loja")) {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(app.info.storeTables) { table in
                            tableRow(table)
                        }
                    }
                    Text(lang.t("Click a name to append it to the editor; right-click to copy.", "Clique num nome para colocá-lo no fim do editor; o menu de contexto copia."))
                        .font(.system(size: 12 * scale))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                section(lang.t("History", "Histórico")) {
                    history
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
        }
    }

    private func tableRow(_ table: DatabaseInfo.Table) -> some View {
        let open = Binding(
            get: { openTables.contains(table.key) },
            set: { if $0 { openTables.insert(table.key) } else { openTables.remove(table.key) } }
        )
        return DisclosureGroup(isExpanded: open) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(table.columns, id: \.name) { column in
                    NameButton(name: column.name, insert: insert) {
                        HStack(spacing: 6) {
                            Text(column.name)
                                .font(.system(size: 12 * scale, design: .monospaced))
                                .foregroundStyle(Theme.text)
                            if !column.key.isEmpty {
                                Text(column.key)
                                    .font(.system(size: 10 * scale, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(column.key.hasPrefix("PK") ? Theme.warn : Theme.link)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 6)
                            Text(column.type)
                                .font(.system(size: 11 * scale, design: .monospaced))
                                .foregroundStyle(Theme.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .padding(.leading, 4)
        } label: {
            NameButton(name: table.name, insert: insert) {
                HStack(spacing: 6) {
                    Image(systemName: "tablecells")
                        .font(.system(size: 11 * scale))
                        .foregroundStyle(Theme.secondary)
                    Text(table.name)
                        .font(.system(size: 13 * scale, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.text)
                    Spacer(minLength: 6)
                    let count = Numbers.integer(table.rows, language: app.language)
                    Text(table.rows == 1 ? app.language.t("1 row", "1 linha") : app.language.t("\(count) rows", "\(count) linhas"))
                        .font(.system(size: 11 * scale))
                        .foregroundStyle(Theme.secondary)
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
                .font(.system(size: 12 * scale))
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
                .font(.system(size: 12 * scale))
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
                    .font(.system(size: 10 * scale))
                    .foregroundStyle(entry.ok ? Theme.pass : Theme.fail)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.firstLine)
                        .font(.system(size: 12 * scale, design: .monospaced))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    HStack(spacing: 6) {
                        Text(entry.date.formatted(.dateTime.hour().minute().second().locale(lang.locale)))
                        Text(entry.summary).lineLimit(1)
                        if entry.explained { Text(lang.t("· plan", "· plano")) }
                    }
                    .font(.system(size: 11 * scale))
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
