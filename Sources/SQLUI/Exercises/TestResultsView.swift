import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// The list of tests: summary, notices (error, traps, time) and one row per test that opens with
/// the reason for the failure, the actual result beside the expected one and the plan.
struct TestResultsView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let session: ExerciseSession
    /// It lives with the exercise: the panel is remade when it moves from below to beside the editor.
    @Binding var expanded: Set<Int>
    let onReveal: (Int) -> Void
    let onTry: (Int) -> Void
    @State private var onlyFailures = false

    var body: some View {
        ScrollViewReader { proxy in
            results
                .onChange(of: session.running) { _, running in
                    if !running { openFirstFailure(proxy) }
                }
        }
    }

    /// With any failure, the rows that passed close and the first that failed opens and comes into
    /// view: a hidden case fails after the original database, below its table.
    private func openFirstFailure(_ proxy: ScrollViewProxy) {
        let failed = session.exercise.tests.indices.filter { session.results[$0]?.passed == false }
        guard let first = failed.first else { return }
        let open = expanded.intersection(failed)
        expanded = open.isEmpty ? [first] : open
        guard let shown = expanded.min() else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(50)) // the rows haven't changed height yet
            withAnimation(reduceMotion ? nil : .smooth) { proxy.scrollTo(TestRow.titleID(shown)) }
        }
    }

    private var results: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                summary
                    .frame(maxWidth: Self.maxWidth, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                let notices = TestNotices(session: session, onReveal: onReveal)
                if notices.hasContent {
                    notices
                        .frame(maxWidth: Self.maxWidth, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)
                }
                Divider().overlay(Theme.hairline)
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(visible, id: \.self) { i in
                        TestRow(
                            index: i,
                            test: session.exercise.tests[i],
                            outcome: session.results[i],
                            running: session.running,
                            testedCode: session.testedCode ?? "",
                            expanded: expanded.contains(i),
                            onToggle: { toggle(i) },
                            onReveal: onReveal,
                            onTry: { onTry(i) },
                            explainKey: session.explainScope + "/test\(i)",
                            report: { session.results[i].map(session.testReport) }
                        )
                        Divider().overlay(Theme.hairline)
                    }
                    if onlyFailures, visible.isEmpty, !session.running {
                        Text(app.language.t("No failures.", "Nenhuma falha."))
                            .font(Theme.scaled(12, scale: scale))
                            .foregroundStyle(Theme.secondary)
                            .padding(20)
                    }
                }
            }
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .measuresPane()
    }

    static let maxWidth: CGFloat = 1200

    private var summary: some View {
        let lang = app.language
        let total = session.total
        return HStack(spacing: 12) {
            ZeroSafeProgressBar(value: Double(session.passedCount), total: Double(max(total, 1)), tint: session.allPassed ? Theme.pass : Theme.warn)
                .frame(width: 140)
                .accessibilityHidden(true)
            Text(session.finishedOnce || session.running
                 ? lang.t("\(session.passedCount) of \(total) tests passed", "\(session.passedCount) de \(total) testes passaram")
                 : lang.t("\(total) tests", "\(total) testes"))
                .font(Theme.scaled(12, scale: scale, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(Theme.secondary)
                .contentTransition(.numericText())
            if session.running { ProgressView().controlSize(.small) }
            Spacer()
            Toggle(lang.t("Failures only", "Só as falhas"), isOn: $onlyFailures)
                .toggleStyle(.checkbox)
                .font(Theme.scaled(12, scale: scale))
                .disabled(!session.finishedOnce)
        }
    }

    private var visible: [Int] {
        session.exercise.tests.indices.filter { i in
            !onlyFailures || session.results[i].map { !$0.passed } ?? false
        }
    }

    private func toggle(_ i: Int) {
        let update = {
            if expanded.contains(i) { expanded.remove(i) } else { expanded.insert(i) }
        }
        if reduceMotion { update() } else { withAnimation(.smooth(duration: 0.2), update) }
    }
}

/// Notices above the list, as in the playground: forbidden rule, syntax error, traps, time out and
/// BEGIN/COMMIT in the code.
private struct TestNotices: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let session: ExerciseSession
    let onReveal: (Int) -> Void

    var hasContent: Bool {
        !session.finishedOnce || session.forbidMessage != nil || session.failure != nil || errorNotice != nil
            || !session.trapsHit.isEmpty || timedOut || controlsTx
    }

    var body: some View {
        let lang = app.language
        VStack(alignment: .leading, spacing: 8) {
            if let failure = session.failure {
                Notice(symbol: "bolt.horizontal.circle", color: Theme.fail) {
                    Text(failure).font(.system(size: 12 * scale))
                }
            }
            if !session.finishedOnce, session.failure == nil {
                Notice(symbol: "info.circle", color: Theme.link) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(lang.t("Write your answer and run the tests.", "Escreva sua resposta e rode os testes.")).fontWeight(.semibold)
                        Text(app.db.isReady
                             ? lang.t("Use Test or ⌘↩ in the editor. The Try it tab shows full output and the execution plan.", "Use Testar ou ⌘↩ no editor. A aba Experimentar mostra a saída completa e o plano de execução.")
                             : app.db.hasFailed ? app.db.notReadyText : lang.t("PostgreSQL is still starting up; tests will be ready shortly.", "O PostgreSQL ainda está iniciando; os testes ficam disponíveis em seguida."))
                            .foregroundStyle(Theme.secondary)
                    }
                    .font(.system(size: 12 * scale))
                }
            }
            if let message = session.forbidMessage {
                Notice(symbol: "hand.raised", color: Theme.fail) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(lang.t("Tests did not run.", "Os testes não rodaram.")).fontWeight(.semibold)
                        Text(message).foregroundStyle(Theme.prose)
                    }
                    .font(.system(size: 12 * scale))
                }
            }
            if let notice = errorNotice {
                Notice(symbol: "exclamationmark.triangle", color: Theme.fail) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(notice.syntax
                                 ? lang.t("Syntax error on line \(notice.line)", "Erro de sintaxe na linha \(notice.line)")
                                 : lang.t("Your code raised an error on line \(notice.line)", "Seu código gerou um erro na linha \(notice.line)"))
                                .font(.system(size: 12 * scale, weight: .semibold))
                            Text([notice.error.code, notice.error.message].compactMap { $0 }.joined(separator: ": "))
                                .font(.system(size: 12 * scale, design: .monospaced))
                                .textSelection(.enabled)
                        }
                        Spacer()
                        HStack(spacing: 14) {
                            ExplainButton(key: errorKey) { session.errorReport(notice.error, line: notice.line) }
                            Button(lang.t("Go to line", "Ir para a linha")) { onReveal(notice.line) }
                        }
                        .buttonStyle(.link)
                        .font(.system(size: 12 * scale))
                        .fixedSize()
                    }
                }
                ExplanationCard(key: errorKey)
            }
            ForEach(Array(session.trapsHit.enumerated()), id: \.offset) { _, trap in
                Notice(symbol: trap.on == "timeout" ? "clock" : "exclamationmark.bubble", color: Theme.warn) {
                    GuideText(html: trap.message, size: 13)
                }
            }
            if timedOut, !session.exercise.traps.contains(where: { $0.on == "timeout" }) {
                Notice(symbol: "clock", color: Theme.warn) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(lang.t("A test timed out.", "Um teste não terminou a tempo.")).fontWeight(.semibold)
                        Text(lang.t("Look for a Cartesian product (a join without a condition) or a recursion that never terminates.", "Procure um produto cartesiano (join sem condição) ou uma recursão que nunca para."))
                            .foregroundStyle(Theme.secondary)
                    }
                    .font(.system(size: 12 * scale))
                }
            }
            if controlsTx {
                Notice(symbol: "info.circle", color: undoesTx ? Theme.warn : Theme.link) {
                    Text(undoesTx ? lang.t(
                        "The ROLLBACK in your code undid what came before it, and the test looks at what is left. Each test is already rolled back at the end, so you don't need it.",
                        "O ROLLBACK do seu código desfez o que veio antes dele, e o teste olha o que sobrou. Cada teste já é desfeito no final: você não precisa dele."
                    ) : lang.t(
                        "BEGIN and COMMIT in your code only count inside the test: each one runs in a transaction that is rolled back at the end.",
                        "O BEGIN e o COMMIT do seu código valem só dentro do teste: cada um roda numa transação desfeita no final."
                    ))
                        .font(.system(size: 12 * scale))
                }
            }
        }
    }

    /// The error becomes a notice at the top when it's a syntax one or when all tests errored. It
    /// doesn't read the environment: `hasContent` is called on a copy that isn't in the view
    /// hierarchy.
    private var errorNotice: (syntax: Bool, error: PGError, line: Int)? {
        guard !session.running, let hit = session.firstError, let e = hit.outcome.error else { return nil }
        let done = session.results.compactMap { $0 }
        let syntax = e.code == "42601"
        guard syntax || done.allSatisfy({ $0.why == .error }) else { return nil }
        return (syntax, e, hit.line)
    }

    private var errorKey: String { session.explainScope + "/error" }

    private var timedOut: Bool { session.results.contains { $0?.why == .timeout } }
    private var controlsTx: Bool { session.results.contains { $0?.controlsTx == true } }
    private var undoesTx: Bool { session.results.contains { $0?.undoesTx == true } }
}

/// Notice box inside the panel: content, not a control, hence opaque and discreet.
private struct Notice<Content: View>: View {
    let symbol: String
    let color: Color
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).accessibilityRemoveTraits(.isSelected).foregroundStyle(color)
            content.frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(color.opacity(0.25)))
    }
}

private struct TestRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    let index: Int
    let test: ExerciseTest
    let outcome: TestOutcome?
    let running: Bool
    let testedCode: String
    let expanded: Bool
    let onToggle: () -> Void
    let onReveal: (Int) -> Void
    let onTry: () -> Void
    let explainKey: String
    let report: () -> ErrorReport?

    /// The scroll target: the title and the start of the detail.
    static func titleID(_ index: Int) -> String { "test-\(index)" }

    private var hasRun: Bool { outcome != nil || running }
    private var colFactor: CGFloat { min(scale, 1.35) }

    /// The columns grow with the panel: "ERRO 42703: column…" doesn't turn into an ellipsis next to
    /// empty space.
    private func columnWidth(_ share: CGFloat, atLeast minimum: CGFloat) -> CGFloat {
        max(minimum * colFactor, pane.width(upTo: TestResultsView.maxWidth, margins: 32) * share)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onToggle) {
                // Before running, shows only Esperado (without the empty "OBTIDO" label). After
                // running, it adapts to the width so the test name never turns into an ellipsis.
                Group {
                    if hasRun {
                        ViewThatFits(in: .horizontal) {
                            summary(expected: true)
                            summary(expected: false)
                            stacked
                        }
                    } else {
                        ViewThatFits(in: .horizontal) {
                            summary(expected: true)
                            stacked
                        }
                    }
                }
                .frame(maxWidth: TestResultsView.maxWidth, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(test.name): \(statusWord)")
            .accessibilityValue(spokenColumns)
            .accessibilityHint(lang.testRowHint(expanded: expanded))
            .accessibilityRemoveTraits(.isSelected)
            .background {
                Color.clear
                    .id(Self.titleID(index))
                    .padding(.bottom, expanded ? -160 : 0)
                    .accessibilityHidden(true)
            }
            if expanded {
                TestDetail(index: index, test: test, outcome: outcome, testedCode: testedCode, onReveal: onReveal, onTry: onTry,
                           explainKey: explainKey, report: report)
                    .frame(maxWidth: TestResultsView.maxWidth, alignment: .leading)
                    .padding(.leading, 42)
                    .padding(.trailing, 16)
                    .padding(.bottom, 14)
            }
        }
        .background(outcome.map { $0.passed ? Color.clear : Theme.fail.opacity(0.045) } ?? .clear)
    }

    private func summary(expected: Bool) -> some View {
        HStack(spacing: 10) {
            statusIcon.frame(width: 16)
            Text(test.name)
                .font(Theme.scaled(13, scale: scale))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .frame(minWidth: 160 * colFactor, idealWidth: 180 * colFactor, maxWidth: .infinity, alignment: .leading)
                .layoutPriority(1)
            if expected {
                column(lang.t("Expected", "Esperado"), TestText.expected(test, outcome, language: lang), color: Theme.secondary)
                    .frame(width: columnWidth(hasRun ? 0.2 : 0.35, atLeast: hasRun ? 160 : 180), alignment: .leading)
            }
            if hasRun {
                column(lang.t("Actual", "Obtido"), gotText, color: gotColor)
                    .frame(width: columnWidth(0.32, atLeast: 175), alignment: .leading)
                Text(outcome.map { Numbers.ms($0.ms, language: lang) } ?? "")
                    .font(Theme.scaled(11, scale: scale, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondary)
                    .fixedSize()
                    .frame(minWidth: 54 * colFactor, alignment: .trailing)
            }
            chevron
        }
    }

    private var stacked: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            statusIcon.frame(width: 16)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(test.name)
                        .font(Theme.scaled(13, scale: scale))
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    if let r = outcome {
                        Text(Numbers.ms(r.ms, language: lang))
                            .font(Theme.scaled(11, scale: scale, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(Theme.secondary)
                            .fixedSize()
                    }
                }
                if hasRun {
                    column(lang.t("Actual", "Obtido"), gotText, color: gotColor, lines: 2)
                } else {
                    column(lang.t("Expected", "Esperado"), TestText.expected(test, outcome, language: lang), color: Theme.secondary, lines: 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            chevron
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Theme.secondary)
            .rotationEffect(.degrees(expanded ? 90 : 0))
    }

    private func column(_ title: String, _ value: String, color: Color, lines: Int = 1) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title.uppercased())
                .font(Theme.label(10, scale: scale))
                .tracking(Theme.columnTracking)
                .foregroundStyle(Theme.secondary)
            Text(value)
                .font(Theme.scaled(12, scale: scale, design: .monospaced))
                .foregroundStyle(color)
                .lineLimit(lines)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: lines > 1)
        }
        .help(value)
        // The hint goes into what VoiceOver reads once for each text in the column: the row says the values.
        .accessibilityHidden(true)
    }

    private var spokenColumns: String {
        let expected = lang.t("Expected: ", "Esperado: ") + TestText.expected(test, outcome, language: lang)
        return hasRun ? expected + ". " + lang.t("Actual: ", "Obtido: ") + gotText : expected
    }

    @ViewBuilder private var statusIcon: some View {
        if let r = outcome {
            if r.passed { Image(systemName: "checkmark.circle.fill").accessibilityRemoveTraits(.isSelected).foregroundStyle(Theme.pass) }
            else if r.why == .timeout { Image(systemName: "clock.fill").foregroundStyle(Theme.fail) }
            else { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.fail) }
        } else if running {
            Image(systemName: "circle.dotted").foregroundStyle(Theme.secondary)
        } else {
            Image(systemName: "circle").foregroundStyle(Theme.secondary)
        }
    }

    private var statusWord: String {
        guard let r = outcome else { return running ? lang.t("running", "rodando") : lang.t("not tested", "não testado") }
        return r.passed ? lang.t("passed", "passou") : lang.t("failed", "falhou")
    }

    private var gotText: String {
        guard let r = outcome else { return running ? "…" : "—" }
        return TestText.got(test, r, language: lang)
    }

    private var gotColor: Color {
        guard let r = outcome else { return Theme.secondary }
        return r.passed ? Theme.secondary : Theme.fail
    }
}

/// The short "expected" and "actual" texts, like the playground's.
private enum TestText {
    static let sqlstate = [
        "23505": "unique_violation", "23514": "check_violation", "23503": "foreign_key_violation", "23502": "not_null_violation",
        "21000": "cardinality_violation", "42703": "undefined_column", "42P01": "undefined_table", "42601": "syntax_error",
        "42803": "grouping_error", "22P02": "invalid_text_representation", "42883": "undefined_function", "42804": "datatype_mismatch",
        "22012": "division_by_zero", "42P07": "duplicate_table", "42710": "duplicate_object", "42702": "ambiguous_column",
        "23P01": "exclusion_violation", "22007": "invalid_datetime_format", "22008": "datetime_field_overflow",
    ]

    static func stateName(_ code: String) -> String {
        sqlstate[code].map { "\(code) (\($0))" } ?? code
    }

    static func expected(_ t: ExerciseTest, _ r: TestOutcome?, language lang: AppLanguage) -> String {
        switch t.check {
        case .rows, .state:
            guard let r, r.expected != nil else {
                return t.check == .rows
                    ? lang.t("solution result", "resultado da solução")
                    : lang.t("solution state", "estado da solução")
            }
            return lang.many(r.expectedTotal, "row", "rows", "linha", "linhas")
                + (t.ordered && r.expectedTotal > 1 ? lang.t(", ordered", ", em ordem") : "")
        case .probe:
            return t.expect == "ok" ? lang.t("accept", "aceitar") : lang.t("reject · ", "recusar · ") + (t.expect ?? "")
        case .plan:
            return t.hasText ?? t.has.joined(separator: ", ")
        case .stmts:
            let max = t.max ?? 1
            return max == 1 ? lang.t("1 statement", "1 comando") : lang.t("up to \(max) statements", "até \(max) comandos")
        }
    }

    static func got(_ t: ExerciseTest, _ r: TestOutcome, language lang: AppLanguage) -> String {
        switch r.why {
        case .timeout: return lang.t("timed out", "tempo esgotado")
        case .error: return lang.t("ERROR ", "ERRO ") + [r.error?.code, r.error?.message].compactMap { $0 }.joined(separator: ": ")
        case .setup, .empty, .verify: return r.reason
        default: break
        }
        switch t.check {
        case .rows, .state:
            if r.passed { return lang.many(r.gotTotal, "row", "rows", "linha", "linhas") }
            guard let c = r.comparison else { return r.reason }
            switch c.kind {
            case .none: return lang.t("no result", "nenhum resultado")
            case .cols:
                return lang.many(r.got?.fields.count ?? 0, "column", "columns", "coluna", "colunas")
                    + lang.t(", expected \(r.expected?.fields.count ?? 0)", ", esperado \(r.expected?.fields.count ?? 0)")
            case .names: return lang.t("different column name", "nome de coluna diferente")
            case .order: return lang.t("different order (row \((c.firstBadRow ?? 0) + 1))", "ordem diferente (linha \((c.firstBadRow ?? 0) + 1))")
            case .content, .ok:
                var s = lang.many(r.gotTotal, "row", "rows", "linha", "linhas")
                if !c.missing.isEmpty { s += lang.t(", \(c.missing.count) missing", ", \(c.missing.count) faltando") }
                if !c.extra.isEmpty { s += lang.t(", \(c.extra.count) extra", ", \(c.extra.count) sobrando") }
                return s
            }
        case .probe:
            guard let code = r.probeCode else { return r.reason }
            return code == "ok" ? lang.t("accepted", "aceitou") : lang.t("rejected · ", "recusou · ") + code
        case .plan:
            if r.passed { return "ok" }
            return r.plan.map { $0.nodeNames.prefix(4).joined(separator: " › ") } ?? r.reason
        case .stmts:
            return lang.many(r.statementCount, "statement", "statements", "comando", "comandos")
        }
    }
}

private struct TestDetail: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    let index: Int
    let test: ExerciseTest
    let outcome: TestOutcome?
    let testedCode: String
    let onReveal: (Int) -> Void
    let onTry: () -> Void
    let explainKey: String
    let report: () -> ErrorReport?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let d = test.detail {
                Text(d).font(.system(size: 13 * scale)).foregroundStyle(Theme.prose).fixedSize(horizontal: false, vertical: true)
            }
            if !test.setup.isEmpty {
                field(lang.t("Scenario setup", "Preparação do cenário")) {
                    CodeBlock(code: test.setup.replacingOccurrences(of: "; ", with: ";\n"))
                }
            }
            if let r = outcome, !r.passed, !r.reason.isEmpty, r.why != .error {
                Text(r.reason)
                    .font(.system(size: 13 * scale))
                    .foregroundStyle(Theme.fail)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let r = outcome, r.why == .error, let e = r.error {
                ErrorBox(error: e)
            }
            switch test.check {
            case .rows, .state: rowsDetail
            case .probe: probeDetail
            case .plan: planDetail
            case .stmts:
                let max = test.max ?? 1
                Text(lang.t(
                    "The prompt asks for \(max == 1 ? "a single statement" : "at most \(max) statements"). Comments and blank lines do not count.",
                    "O enunciado pede \(max == 1 ? "um único comando" : "no máximo \(max) comandos"). Comentários e linhas vazias não contam."
                ))
                    .font(.system(size: 13 * scale))
                    .foregroundStyle(Theme.secondary)
            }
            HStack(spacing: 8) {
                if test.check != .stmts {
                    Button { onTry() } label: { Label(lang.t("Open in Try it", "Abrir no Experimentar"), systemImage: "play") }
                        .help(lang.t("Runs your code in this test's scenario and shows the full output", "Roda o seu código no cenário deste teste e mostra a saída completa"))
                }
                if let line = errorLine {
                    Button { onReveal(line) } label: { Label(lang.t("Go to line \(line)", "Ir para a linha \(line)"), systemImage: "arrow.right.to.line") }
                }
                if let outcome, !outcome.passed, let report = report() {
                    ExplainButton(key: explainKey) { report }
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            // An automatic run may have fixed the test: the error's explanation goes away with it.
            if outcome?.passed == false {
                ExplanationCard(key: explainKey)
            }
        }
        .textSelection(.enabled)
    }

    private var errorLine: Int? {
        guard let r = outcome, r.why == .error, let e = r.error, let start = r.errorStart, !testedCode.isEmpty else { return nil }
        return SQLText.lineColumn(testedCode, offset: start + max(0, (e.position ?? 1) - 1)).line
    }

    @ViewBuilder private var rowsDetail: some View {
        if test.check == .state, let verify = test.verify {
            field(lang.t("Verification query, run after your code", "Consulta de verificação, rodada depois do seu código")) { CodeBlock(code: verify) }
        }
        if let r = outcome, r.expected != nil || r.got != nil {
            let c = r.comparison
            pair(sideBySide: gridsFitSideBySide([r.expected, r.got])) {
                if let e = r.expected {
                    well(lang.t("Expected", "Esperado")) {
                        ResultGrid(result: e, total: r.expectedTotal, maxRows: Self.maxRows, rowTint: expectedTint(c))
                    }
                }
                if let g = r.got {
                    well(lang.t("Actual", "Obtido")) {
                        ResultGrid(result: g, total: r.gotTotal, maxRows: Self.maxRows, rowTint: gotTint(c))
                    }
                } else if r.why == .rows {
                    well(lang.t("Actual", "Obtido")) {
                        Text(lang.t("no result", "nenhum resultado")).font(.system(size: 12 * scale, design: .monospaced)).foregroundStyle(Theme.secondary)
                    }
                }
            }
            if let c, !c.ok, c.kind == .content || c.kind == .order {
                HStack(spacing: 14) {
                    legend(Theme.fail, c.kind == .order
                           ? lang.t("first out-of-order row", "primeira linha fora de ordem")
                           : lang.t("extra or different row", "linha sobrando ou diferente"))
                    if c.kind == .content, !c.missing.isEmpty {
                        legend(Theme.warn, lang.t("expected row missing", "linha esperada que não aparece"))
                    }
                }
            }
        }
    }

    private static let maxRows = 120

    /// Expected and actual side by side make comparing easier, as long as no row wraps, or half is
    /// already wide. Otherwise one goes below the other, at full width.
    private func gridsFitSideBySide(_ results: [PGResult?]) -> Bool {
        let half = (pane.width(upTo: TestResultsView.maxWidth, margins: 58) - 10) / 2 - 20
        let widest = results.compactMap { $0 }
            .map { ResultGrid.naturalWidth($0, maxRows: Self.maxRows, scale: scale) }.max() ?? 0
        return half >= min(widest, 480 * scale)
    }

    private func pair<C: View>(sideBySide: Bool, @ViewBuilder _ content: () -> C) -> some View {
        let layout = sideBySide
            ? AnyLayout(HStackLayout(alignment: .top, spacing: 10))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
        return layout { content() }
    }

    private func gotTint(_ c: RowComparison?) -> [Int: Color] {
        guard let c else { return [:] }
        var tint: [Int: Color] = [:]
        for i in c.extra { tint[i] = Theme.fail.opacity(0.16) }
        if let bad = c.firstBadRow { tint[bad] = Theme.fail.opacity(0.22) }
        return tint
    }

    private func expectedTint(_ c: RowComparison?) -> [Int: Color] {
        guard let c else { return [:] }
        var tint: [Int: Color] = [:]
        for i in c.missing { tint[i] = Theme.warn.opacity(0.16) }
        if let bad = c.firstBadRow { tint[bad] = Theme.warn.opacity(0.2) }
        return tint
    }

    @ViewBuilder private var probeDetail: some View {
        if let sql = test.sql {
            field(lang.t("Statement tested after your code", "Comando testado depois do seu código")) { CodeBlock(code: sql) }
        }
        pair(sideBySide: pane.size.width >= 560 * scale) {
            well(lang.t("Expected", "Esperado")) {
                Text(test.expect == "ok"
                     ? lang.t("database accepts it", "o banco aceita")
                     : lang.t("database rejects with \(TestText.stateName(test.expect ?? ""))", "o banco recusa com \(TestText.stateName(test.expect ?? ""))"))
                    .font(.system(size: 13 * scale))
            }
            if let code = outcome?.probeCode {
                well(lang.t("Actual", "Obtido")) {
                    Text(code == "ok"
                         ? lang.t("accepted", "aceitou")
                         : lang.t("rejected with \(TestText.stateName(code)): \(outcome?.probeMessage ?? "")", "recusou com \(TestText.stateName(code)): \(outcome?.probeMessage ?? "")"))
                        .font(.system(size: 13 * scale))
                        .foregroundStyle(outcome?.passed == true ? Theme.text : Theme.fail)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder private var planDetail: some View {
        field(lang.t("Query analyzed with EXPLAIN", "Consulta analisada com EXPLAIN")) {
            if test.target == "$last" {
                Text(lang.t("the last query in your code", "a última consulta do seu código")).font(.system(size: 13 * scale)).foregroundStyle(Theme.secondary)
            } else if let target = test.target {
                CodeBlock(code: target)
            }
        }
        field(lang.t("Expected", "Esperado")) {
            Text((test.hasText ?? test.has.joined(separator: ", ")) + (test.notText.map { lang.t("; without \($0)", "; sem \($0)") } ?? ""))
                .font(.system(size: 13 * scale))
        }
        if let plan = outcome?.plan {
            well(lang.t("Actual plan", "Plano obtido")) {
                PlanLines(plan: plan, has: test.has, not: test.not)
            }
        }
    }

    private func field<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            LabelText(title)
            content()
        }
    }

    private func well<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(title)
            content()
        }
        .well()
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2).fill(color.opacity(0.5)).frame(width: 10, height: 10)
            Text(text).font(Theme.scaled(11, scale: scale)).foregroundStyle(Theme.secondary)
        }
    }
}

/// The plan nodes with what the test looks for: green what it wants to see, red what must not
/// appear.
private struct PlanLines: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let plan: Plan
    var has: [String] = []
    var not: [String] = []

    var body: some View {
        let lines = plan.testLines
        let nodes = plan.root.flattened
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(nodes.enumerated()), id: \.offset) { i, item in
                let line = i < lines.count ? lines[i] : ""
                let bad = not.contains { line.range(of: $0, options: .regularExpression) != nil }
                let good = !bad && has.contains { line.range(of: $0, options: .regularExpression) != nil }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: bad ? "xmark" : good ? "checkmark" : "arrow.turn.down.right")
                        .font(Theme.scaled(10, scale: scale, weight: .bold))
                        .foregroundStyle(bad ? Theme.fail : good ? Theme.pass : Theme.secondary)
                        .frame(width: 12 * min(scale, 1.4))
                        .accessibilityLabel(bad ? lang.t("not allowed", "não pode ter") : lang.t("expected", "esperado"))
                        .accessibilityHidden(!bad && !good)
                    Text(item.node.displayName)
                        .font(Theme.scaled(12, scale: scale, weight: .medium, design: .monospaced))
                        .foregroundStyle(bad ? Theme.fail : good ? Theme.pass : Theme.text)
                    if !item.node.subtitle.isEmpty, item.node.relation != nil || item.node.indexName != nil {
                        Text(item.node.subtitle).font(Theme.scaled(12, scale: scale, design: .monospaced)).foregroundStyle(Theme.secondary)
                    }
                    ForEach(conditions(item.node), id: \.self) { tag in
                        Text(tag)
                            .font(Theme.scaled(10, scale: scale, weight: .medium, design: .monospaced))
                            .foregroundStyle(Theme.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Theme.inlineCode, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
                    }
                }
                .padding(.leading, CGFloat(item.depth) * 16 * scale)
                .lineLimit(1)
            }
        }
    }

    private func conditions(_ node: PlanNode) -> [String] {
        ["Index Cond", "Filter", "Join Filter"].filter { node.raw[$0] != nil }
    }
}
