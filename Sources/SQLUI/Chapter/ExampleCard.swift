import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// Exemplo executável do capítulo: o SQL num editor, Executar e o resultado logo abaixo. O código
/// editado fica salvo; Restaurar volta ao original.
struct ExampleCard: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let example: GuideExample
    let chapter: Chapter

    @State private var output: Output?
    @State private var running = false
    @State private var ticket: QueryTicket?

    private enum Output {
        case run(ScriptRun, source: String)
        case plan(ScriptRun, source: String)
        case failure(PGError)
    }

    var body: some View {
        let code = app.progress.exampleCode(example.id) ?? example.sql
        let statements = SQLText.split(code)
        TitledCard {
            header(mode: effectiveMode(statements))
        } content: {
            VStack(alignment: .leading, spacing: 12) {
                CardEditor(text: codeBinding, original: example.sql, marks: marks(for: code), fontSize: 12.5) {
                    execute(explain: false)
                }
                actions(edited: code != example.sql, explainable: statements.contains { SQLText.isExplainable($0.text) })
                    .asksNoWidth()
                if let output {
                    outputView(output)
                        .transition(.opacity)
                }
            }
        }
        .motionSafeAnimation(.smooth(duration: 0.2), value: running)
        .task(id: app.db.isReady) {
            if example.autorun, app.db.isReady, output == nil { execute(explain: false) }
        }
        .onChange(of: app.db.generation) { output = nil }
    }

    private var codeBinding: Binding<String> {
        Binding(
            get: { app.progress.exampleCode(example.id) ?? example.sql },
            set: { app.progress.setExampleCode(example.id, $0, original: example.sql) }
        )
    }

    private func header(mode: RunMode) -> some View {
        let lang = app.language
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(example.title)
                .font(Theme.cardTitle(scale))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 10)
            Spacer(minLength: 8)
            if let code = example.expectError {
                Pill(text: lang.t("expected error", "erro esperado"), color: Theme.warn, symbol: "exclamationmark.triangle")
                    .help(lang.t("This example intentionally fails with error \(code).", "Este exemplo termina de propósito com o erro \(code)."))
            }
            modePill(mode)
        }
    }

    @ViewBuilder private func modePill(_ mode: RunMode) -> some View {
        let lang = app.language
        switch mode {
        case .rollback:
            Pill(text: lang.t("rolled back", "desfeito ao final"), color: Theme.pass, symbol: "arrow.uturn.backward")
                .help(lang.t("Runs inside BEGIN and ROLLBACK: edit and run freely, nothing is persisted.", "Roda entre BEGIN e ROLLBACK: edite e rode à vontade, nada fica gravado."))
        case .commit:
            Pill(text: lang.t("writes to DB", "grava no banco"), color: Theme.warn, symbol: "externaldrive")
                .help(lang.t("Ends with COMMIT: changes stay in the loja database. To restore, use Reset the loja Database in the Database menu.", "Termina em COMMIT: as alterações ficam no banco loja. Para voltar ao original, use Restaurar o banco, no menu do banco."))
        case .raw:
            Pill(text: lang.t("script manages tx", "o script controla a transação"), color: Theme.warn, symbol: "arrow.left.arrow.right")
                .help(lang.t("This script includes its own BEGIN/COMMIT or a command that cannot run inside a transaction, so it runs as-is and committed changes stay.", "O script tem BEGIN/COMMIT próprios ou um comando que não roda em transação, então roda como está e o que ele gravar fica no banco."))
        }
    }

    private func actions(edited: Bool, explainable: Bool) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                runButtons(explainable: explainable)
                cancelButton
                Spacer(minLength: 0)
                if edited { resetButton }
            }
            VStack(alignment: .leading, spacing: 8) {
                runButtons(explainable: explainable)
                HStack(spacing: 10) {
                    if edited { resetButton }
                    cancelButton
                }
            }
        }
        .controlSize(.small)
    }

    private func runButtons(explainable: Bool) -> some View {
        let lang = app.language
        return HStack(spacing: 8) {
            Button { execute(explain: false) } label: {
                HStack(spacing: 6) {
                    Label(lang.t("Run", "Executar"), systemImage: "play.fill")
                    KeyHint(keys: "⌘↩")
                }
                .fixedSize()
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            if explainable {
                Button { execute(explain: true) } label: {
                    Label(lang.t("Explain plan", "Explicar plano"), systemImage: "point.3.connected.trianglepath.dotted")
                }
                .buttonStyle(.bordered)
                .help(lang.t("Runs the example rolled back at the end and shows EXPLAIN ANALYZE for the last query.", "Roda o exemplo desfeito ao final e mostra o EXPLAIN ANALYZE da última consulta."))
            }
        }
        .disabled(!app.db.isReady || running)
    }

    @ViewBuilder private var cancelButton: some View {
        if running {
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                if ticket?.waiting == true { WaitingTurn() }
                Button(app.language.t("Cancel", "Interromper")) { app.db.cancel(ticket) }
                    .buttonStyle(.borderless)
            }
        }
    }

    private var resetButton: some View {
        let lang = app.language
        return Button { app.progress.setExampleCode(example.id, example.sql, original: example.sql) } label: {
            Label(lang.t("Reset", "Restaurar"), systemImage: "arrow.counterclockwise")
        }
        .buttonStyle(.bordered)
        .help(lang.t("Restores the original example code.", "Volta ao código original do exemplo."))
        .disabled(running)
    }

    @ViewBuilder private func outputView(_ output: Output) -> some View {
        let lang = app.language
        switch output {
        case .run(let run, let source):
            RunOutputView(run: run, expectError: example.expectError, expectsErrors: example.continueOnError && source == example.sql)
        case .plan(let run, _):
            if let plan = run.plan {
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(lang.t("Plan", "Plano"))
                    PlanTreeView(plan: plan)
                }
                .well(padding: 12)
                .asksNoWidth()
            } else if run.error != nil || run.internalError != nil {
                RunOutputView(run: run, expectError: example.expectError)
            } else {
                Text(run.planError ?? lang.t("There is no query to explain in this example.", "Não há consulta para explicar neste exemplo."))
                    .font(Theme.scaled(12, scale: scale))
                    .foregroundStyle(Theme.secondary)
                    .asksNoWidth()
            }
        case .failure(let error):
            ErrorBox(error: error)
                .asksNoWidth()
        }
    }

    /// Linha do erro no editor, enquanto o código ainda é o que rodou.
    private func marks(for code: String) -> [LineMark] {
        switch output {
        case .run(let run, let source), .plan(let run, let source):
            guard source == code, run.error?.code != example.expectError, !(example.continueOnError && source == example.sql), let mark = run.errorLine(in: source) else { return [] }
            return [mark]
        case .failure, nil:
            return []
        }
    }

    /// O modo que o ScriptRunner vai usar para o código atual.
    private func effectiveMode(_ statements: [Statement]) -> RunMode {
        !example.alwaysUndo && SQLText.runsAsWritten(statements) ? .raw : example.mode
    }

    private func execute(explain: Bool) {
        guard app.db.isReady, !running else { return }
        let sql = app.progress.exampleCode(example.id) ?? example.sql
        let searchPath = app.searchPath(forChapter: chapter.id)
        let mode = example.mode
        let alwaysUndo = example.alwaysUndo
        let continueOnError = example.continueOnError
        let timeout = ScriptRunner.exampleTimeout(sql)
        let ticket = QueryTicket()
        self.ticket = ticket
        running = true
        Task {
            do {
                if explain {
                    let lang = app.language
                    let run = try await app.db.run(ticket) { c in
                        try ScriptRunner.tryRun(c, sql, searchPath: searchPath, explain: true, timeoutMs: timeout, language: lang)
                    }
                    output = .plan(run, source: sql)
                } else {
                    let run = try await app.db.run(ticket) { c in
                        try ScriptRunner.run(c, sql, searchPath: searchPath, mode: mode, alwaysUndo: alwaysUndo, continueOnError: continueOnError, timeoutMs: timeout)
                    }
                    output = .run(run, source: sql)
                }
            } catch let error as PGError {
                output = .failure(error)
            } catch {
                output = .failure(PGError(message: error.localizedDescription))
            }
            running = false
        }
    }
}
