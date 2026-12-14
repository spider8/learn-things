import AppKit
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
                CodeEditor(text: codeBinding, language: .sql, palette: CodePalette.editor, marks: marks(for: code),
                           fontSize: Self.fontSize, onRun: { execute(explain: false) })
                    .frame(height: Self.editorHeight(code, scale: scale))
                    .editorFrame()
                actions(edited: code != example.sql, explainable: statements.contains { SQLText.isExplainable($0.text) })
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
        let lang = app.language
        return HStack(spacing: 10) {
            HStack(spacing: 8) {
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
            if running {
                ProgressView().controlSize(.small)
                Button(lang.t("Cancel", "Interromper")) { app.db.cancelRunning() }
                    .buttonStyle(.borderless)
            }
            Spacer(minLength: 0)
            if edited {
                Button { app.progress.setExampleCode(example.id, example.sql, original: example.sql) } label: {
                    Label(lang.t("Reset", "Restaurar"), systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.bordered)
                .help(lang.t("Restores the original example code.", "Volta ao código original do exemplo."))
                .disabled(running)
            }
        }
        .controlSize(.small)
    }

    @ViewBuilder private func outputView(_ output: Output) -> some View {
        let lang = app.language
        switch output {
        case .run(let run, _):
            RunOutputView(run: run, expectError: example.expectError)
        case .plan(let run, _):
            if let plan = run.plan {
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(lang.t("Plan", "Plano"))
                    PlanTreeView(plan: plan)
                }
                .well(padding: 12)
            } else if run.error != nil || run.internalError != nil {
                RunOutputView(run: run, expectError: example.expectError)
            } else {
                Text(run.planError ?? lang.t("There is no query to explain in this example.", "Não há consulta para explicar neste exemplo."))
                    .font(Theme.scaled(12, scale: scale))
                    .foregroundStyle(Theme.secondary)
            }
        case .failure(let error):
            ErrorBox(error: error)
        }
    }

    /// Linha do erro no editor, enquanto o código ainda é o que rodou.
    private func marks(for code: String) -> [LineMark] {
        switch output {
        case .run(let run, let source), .plan(let run, let source):
            guard source == code, run.error?.code != example.expectError, let mark = run.errorLine(in: source) else { return [] }
            return [mark]
        case .failure, nil:
            return []
        }
    }

    /// O modo que o ScriptRunner vai usar: BEGIN/COMMIT no código ou um comando que não roda em
    /// transação fazem o script rodar como está.
    private func effectiveMode(_ statements: [Statement]) -> RunMode {
        guard example.mode != .raw else { return .raw }
        let raw = statements.contains { SQLText.isTxControl($0.text) || SQLText.needsNoTx($0.text) }
        return raw ? .raw : example.mode
    }

    private func execute(explain: Bool) {
        guard app.db.isReady, !running else { return }
        let sql = app.progress.exampleCode(example.id) ?? example.sql
        let searchPath = app.searchPath(forChapter: chapter.id)
        let mode = example.mode
        let continueOnError = example.continueOnError
        running = true
        Task {
            do {
                if explain {
                    let lang = app.language
                    let run = try await app.db.run { c in
                        try ScriptRunner.tryRun(c, sql, searchPath: searchPath, explain: true, language: lang)
                    }
                    output = .plan(run, source: sql)
                } else {
                    let run = try await app.db.run { c in
                        try ScriptRunner.run(c, sql, searchPath: searchPath, mode: mode, continueOnError: continueOnError)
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

    private static let fontSize: CGFloat = 12.5
    /// A altura de uma linha do editor em cada escala do texto.
    private static var lineHeights: [CGFloat: CGFloat] = [:]

    private static func lineHeight(_ scale: CGFloat) -> CGFloat {
        if let hit = lineHeights[scale] { return hit }
        let height = NSLayoutManager().defaultLineHeight(for: EditorPalette.font(fontSize * scale))
        lineHeights[scale] = height
        return height
    }

    /// Altura do editor pelo número de linhas: de 3 a 18, depois disso ele rola.
    private static func editorHeight(_ code: String, scale: CGFloat) -> CGFloat {
        let lines = code.reduce(1) { $1 == "\n" ? $0 + 1 : $0 }
        return CGFloat(min(max(lines, 3), 18)) * lineHeight(scale) + 26
    }
}
