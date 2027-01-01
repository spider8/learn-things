import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

struct TestResultsView: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale
    let session: ExerciseSession
    let onReveal: (Int) -> Void
    let onTry: (String) -> Void
    @State private var onlyFailures = false
    @State private var expanded: Set<Int> = []
    @State private var availableWidth: CGFloat = 0
    private static let errorRow = "compile-error"

    var body: some View {
        VStack(spacing: 0) {
            summary
            // The error scrolls along with the list: its explanation can be taller than the panel.
            ScrollViewReader { proxy in
                ScrollView {
                    if let e = session.compileError {
                        CompileErrorRow(error: e, onReveal: onReveal, explainKey: session.explainScope + "/compile") { session.compileReport(e) }
                            .id(Self.errorRow)
                    }
                    LazyVStack(spacing: 0) {
                        ForEach(visibleIndices, id: \.self) { i in
                            TestRow(
                                index: i,
                                test: session.exercise.tests[i],
                                outcome: session.results[i],
                                running: session.running,
                                expanded: expanded.contains(i),
                                columns: columns,
                                ruleLine: session.ruleLine,
                                onToggle: { toggle(i) },
                                onReveal: onReveal,
                                onTry: onTry,
                                explainKey: session.explainScope + "/test\(i)",
                                report: { session.results[i].map(session.testReport) }
                            )
                            Divider().overlay(Theme.hairline)
                        }
                        if onlyFailures, visibleIndices.isEmpty, !session.running {
                            Text(app.t("No failures.", "Nenhuma falha."))
                                .font(Theme.scaled(12, scale: scale))
                                .foregroundStyle(Theme.secondary)
                                .padding(20)
                        }
                    }
                }
                .onChange(of: session.compileError != nil) { _, failed in
                    if failed { proxy.scrollTo(Self.errorRow, anchor: .top) }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
    }

    /// The input and the expected value at the width this exercise's tests call for, not a fixed
    /// one that cuts the text with the empty row beside it. Nil when three columns don't fit.
    private var columns: TestColumns? {
        let width = availableWidth == 0 ? 840 : availableWidth
        guard width >= 700 * scale else { return nil }
        let tests = session.exercise.tests
        func text(_ longest: Int?, upTo limit: CGFloat) -> CGFloat {
            min(CGFloat(longest ?? 0) * 7.3 + 8, limit) * scale
        }
        let naturals = [
            text(tests.map(\.input.count).max(), upTo: 460),
            text(tests.compactMap { $0.expectedShort?.count }.max(), upTo: 420),
            560 * scale,
        ]
        let widths = FlexColumns.widths(
            minimums: [160 * scale, 130 * scale, 190 * scale], naturals: naturals,
            available: min(width - 110, naturals.reduce(0, +))
        )
        return TestColumns(input: widths[0], expected: widths[1], got: widths[2])
    }

    private var summary: some View {
        let total = session.exercise.tests.count
        let neutral = !session.finishedOnce && !session.running && session.compileError == nil
        let next = session.allPassed && session.reviewing == nil ? app.book.next(after: session.exercise.id) : nil
        let count = Text(neutral
                ? app.t("\(total) tests · ready to test", "\(total) testes · pronto para testar")
                : app.t("\(session.passedCount) of \(total) passed", "\(session.passedCount) de \(total) passaram"))
            .font(Theme.scaled(12, scale: scale, design: .monospaced))
            .monospacedDigit()
            .foregroundStyle(Theme.secondary)
            .lineLimit(1)
        return HStack(spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    ZeroSafeProgressBar(
                        value: Double(session.passedCount),
                        total: Double(max(total, 1)),
                        tint: session.allPassed ? Theme.pass : Theme.warn
                    )
                    .frame(width: 140)
                    .accessibilityHidden(true)
                    count
                }
                count
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let next {
                Button { nav.go(.exercise(next.id)) } label: {
                    Label(app.t("Next Exercise", "Próximo exercício"), systemImage: "arrow.right")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .fixedSize()
                .help(app.t("Open \(next.title) (⌘])", "Abrir \(next.title) (⌘])"))
            }
            Toggle(app.t("Failures only", "Só as falhas"), isOn: $onlyFailures)
                .toggleStyle(.checkbox)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.3))
                .fixedSize()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private var visibleIndices: [Int] {
        session.exercise.tests.indices.filter { i in
            !onlyFailures || session.results[i].map { !$0.passed } ?? false
        }
    }

    private func toggle(_ i: Int) {
        if expanded.contains(i) { expanded.remove(i) } else { expanded.insert(i) }
    }
}

private struct CompileErrorRow: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let error: CompileError
    let onReveal: (Int) -> Void
    let explainKey: String
    let report: () -> ErrorReport

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: "exclamationmark.octagon.fill").foregroundStyle(Theme.fail).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(app.t("Code doesn't compile", "O código não compila")).fontWeight(.semibold)
                    Text(error.message).font(Theme.mono(scale)).foregroundStyle(Theme.prose).textSelection(.enabled)
                }
                Spacer()
                ExplainButton(key: explainKey, report: report)
                if let line = error.line {
                    Button(app.t("Go to line \(line)", "Ir para a linha \(line)")) { onReveal(line) }
                }
            }
            ExplanationCard(key: explainKey)
                .padding(.leading, 26)
        }
        .padding(14)
        .background(Theme.fail.opacity(0.1))
    }
}

/// Short failure reason text, matching the playground.
func whyText(_ test: ExerciseTest, _ r: TestOutcome, language: AppLanguage) -> String {
    let e = r.error
    switch r.why {
    case "value": return r.gotShort ?? ""
    case "accepted": return language.t("accepted → ", "aceitou → ") + (r.gotShort ?? "")
    case "rejected":
        let pos = e?.pos.map(String.init) ?? "?"
        return language.t("rejected at pos. \(pos): \(e?.message ?? "")", "rejeitou na pos. \(pos): \(e?.message ?? "")")
    case "pos":
        let pos = e?.pos.map(String.init) ?? "?"
        let exp = test.pos.map(String.init) ?? "?"
        return language.t("rejected at pos. \(pos) (expected: \(exp))", "rejeitou na pos. \(pos) (esperado: \(exp))")
    case "runtime": return "\(e?.name ?? language.t("Error", "Erro")): \(e?.message ?? "")"
    case "fatal":
        switch e?.fatal {
        case "leftrec": return language.t("left recursion", "recursão à esquerda")
        case "timeout": return language.t("timed out: infinite loop?", "tempo esgotado: laço infinito?")
        case "skipped": return language.t("skipped", "não rodou")
        case "noparse": return language.t("missing parse()", "falta parse()")
        case "depth": return language.t("infinite recursion", "recursão sem fim")
        case "calls": return language.t("too many calls: infinite loop?", "chamadas demais: laço infinito?")
        default: return e?.message ?? ""
        }
    default: return ""
    }
}

private struct TestColumns: Equatable {
    let input: CGFloat, expected: CGFloat, got: CGFloat
}

/// At narrow widths or with magnified text, shows the whole input on the first line and
/// Expected/Got right below so the input never turns into an ellipsis. In wide windows, three close
/// columns, and the detail's expected and got side by side.
private struct TestRow: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let index: Int
    let test: ExerciseTest
    let outcome: TestOutcome?
    let running: Bool
    let expanded: Bool
    let columns: TestColumns?
    let ruleLine: (String?) -> Int?
    let onToggle: () -> Void
    let onReveal: (Int) -> Void
    let onTry: (String) -> Void
    let explainKey: String
    let report: () -> ErrorReport?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onToggle) {
                Group {
                    if let columns {
                        wideRow(columns)
                    } else {
                        compactRow
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(app.language.testRowHint(expanded: expanded))
            .accessibilityRemoveTraits(.isSelected)
            if expanded {
                detail
                    .frame(maxWidth: 1200 * scale, alignment: .leading)
                    .padding(.horizontal, 40)
                    .padding(.bottom, 12)
            }
        }
        .background(outcome.map { $0.passed ? Color.clear : Theme.fail.opacity(0.05) } ?? .clear)
    }

    private var compactRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                statusIcon.frame(width: 16)
                Text(visibleInput(test.input, language: app.language))
                    .font(Theme.mono(scale))
                    .foregroundStyle(Theme.text)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                disclosureChevron
            }
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    LabelText(app.t("Expected", "Esperado"), color: Theme.secondary, tracking: Theme.columnTracking)
                    expected
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if outcome != nil || running {
                    VStack(alignment: .leading, spacing: 2) {
                        LabelText(app.t("Got", "Obtido"), color: Theme.secondary, tracking: Theme.columnTracking)
                        Text(gotText)
                            .font(Theme.mono(scale))
                            .foregroundStyle(gotColor)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.leading, 26)
        }
    }

    private func wideRow(_ columns: TestColumns) -> some View {
        HStack(spacing: 12) {
            statusIcon.frame(width: 16)
            Text(visibleInput(test.input, language: app.language))
                .font(Theme.mono(scale))
                .foregroundStyle(Theme.text)
                .lineLimit(2)
                .frame(width: columns.input, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                LabelText(app.t("Expected", "Esperado"), color: Theme.secondary, tracking: Theme.columnTracking)
                expected.lineLimit(2)
            }
            .frame(width: columns.expected, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                LabelText(app.t("Got", "Obtido"), color: Theme.secondary, tracking: Theme.columnTracking)
                Text(gotText).font(Theme.mono(scale)).foregroundStyle(gotColor).lineLimit(2)
            }
            .frame(width: columns.got, alignment: .leading)
            disclosureChevron
        }
    }

    private var disclosureChevron: some View {
        Image(systemName: "chevron.right")
            .font(Theme.scaled(10, scale: scale, maxFactor: 1.3, weight: .semibold))
            .foregroundStyle(Theme.secondary)
            .rotationEffect(.degrees(expanded ? 90 : 0))
    }

    @ViewBuilder private var statusIcon: some View {
        if let r = outcome {
            if r.passed { Image(systemName: "checkmark.circle.fill").accessibilityRemoveTraits(.isSelected).foregroundStyle(Theme.pass).accessibilityLabel(app.t("passed", "passou")) }
            else if r.error?.fatal == "timeout" { Image(systemName: "clock.fill").foregroundStyle(Theme.fail).accessibilityLabel(app.t("timed out", "passou do tempo")) }
            else { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.fail).accessibilityLabel(app.t("failed", "falhou")) }
        } else if running {
            Image(systemName: "circle.dotted").foregroundStyle(Theme.secondary).accessibilityLabel(app.t("running", "rodando"))
        } else {
            Image(systemName: "circle").foregroundStyle(Theme.secondary).accessibilityLabel(app.t("not tested", "não testado"))
        }
    }

    @ViewBuilder private var expected: some View {
        switch test.kind {
        case .reject:
            Text(app.t("rejects", "rejeita") + (test.pos.map { " · pos. \($0)" } ?? "")).font(Theme.mono(scale)).foregroundStyle(TokenPalette.op)
        case .accept:
            Text(app.t("accepts", "aceita")).font(Theme.mono(scale)).foregroundStyle(TokenPalette.string)
        case .value:
            let short = test.expectedShort ?? ""
            Text(CodePalette.attributed(short, spans: Highlighter.value(short), size: max(12 * scale, Theme.minimumSize)))
        }
    }

    private var gotText: String {
        guard let r = outcome else { return running ? "…" : "—" }
        if r.passed {
            if test.reject {
                return app.t("rejected", "rejeitou") + (r.error?.pos.map { app.t(" at pos. \($0)", " na pos. \($0)") } ?? "")
            }
            return r.gotShort ?? app.t("accepted", "aceitou")
        }
        return whyText(test, r, language: app.language)
    }

    private var gotColor: Color {
        guard let r = outcome else { return Theme.secondary }
        return r.passed ? Theme.secondary : Theme.fail
    }

    @ViewBuilder private var detail: some View {
        VStack(alignment: .leading, spacing: 10) {
            DetailField(title: app.t("Input", "Entrada")) {
                let parseError = outcome?.error?.kind == "parse"
                MarkedInput(input: test.input, stopped: parseError ? outcome?.error?.pos : nil,
                            expected: ["pos", "accepted"].contains(outcome?.why) ? test.pos : nil, passed: outcome?.passed == true)
            }
            if let outcome, let columns, columns.input + columns.expected + columns.got > 700 * scale {
                HStack(alignment: .top, spacing: 24) {
                    DetailField(title: app.t("Expected", "Esperado"), stacked: true) { expectedDetail }
                    DetailField(title: app.t("Got", "Obtido"), stacked: true) { gotDetail(outcome) }
                }
            } else {
                DetailField(title: app.t("Expected", "Esperado")) { expectedDetail }
                if let outcome { DetailField(title: app.t("Got", "Obtido")) { gotDetail(outcome) } }
            }
            if let r = outcome {
                if !r.logs.isEmpty {
                    DetailField(title: "Console") {
                        Text(r.logs.joined(separator: "\n")).font(Theme.mono(scale)).foregroundStyle(Theme.secondary)
                    }
                }
            }
            HStack {
                Button { onTry(test.input) } label: { Label(app.t("Open in Try it", "Abrir no Experimentar"), systemImage: "play") }
                if let e = outcome?.error, e.kind != "parse", let line = e.line ?? (e.fatal == "leftrec" ? ruleLine(e.rule) : nil) {
                    Button(app.t("Go to line \(line)", "Ir para a linha \(line)")) { onReveal(line) }
                }
                if let outcome, !outcome.passed, outcome.error?.fatal != "skipped", let report = report() {
                    ExplainButton(key: explainKey) { report }
                }
            }
            .controlSize(.small)
            // An automatic run may have fixed the test: the error's explanation goes away with it.
            if outcome?.passed == false {
                ExplanationCard(key: explainKey)
            }
        }
        .textSelection(.enabled)
    }

    @ViewBuilder private var expectedDetail: some View {
        switch test.kind {
        case .reject:
            Text(app.t("reject with ParseError", "rejeitar com ParseError") + (test.pos.map { app.t(" at position \($0)", " na posição \($0)") } ?? "")).font(.system(size: 12 * scale))
        case .accept:
            Text(app.t("accept (any value)", "aceitar (qualquer valor)")).font(.system(size: 12 * scale))
        case .value:
            ValueText(text: test.expectedPretty ?? "")
        }
    }

    @ViewBuilder private func gotDetail(_ r: TestOutcome) -> some View {
        if let e = r.error {
            switch e.kind {
            case "parse":
                let pos = e.pos.map(String.init) ?? "?"
                Text(app.t("ParseError at position \(pos): \(e.message)", "ParseError na posição \(pos): \(e.message)")).font(.system(size: 12 * scale))
            case "runtime":
                let errName = e.name ?? app.t("Error", "Erro")
                Text("\(errName): \(e.message)" + (e.line.map { app.t(" (line \($0))", " (linha \($0))") } ?? ""))
                    .font(.system(size: 12 * scale)).foregroundStyle(Theme.fail)
            default: Text(e.message).font(.system(size: 12 * scale)).foregroundStyle(Theme.fail)
            }
        } else if let got = r.got {
            ValueText(text: got, highlightAgainst: test.expectedPretty)
        }
    }
}

private struct DetailField<Content: View>: View {
    @Environment(\.textScale) private var scale
    let title: String
    /// The title on top, for two fields side by side.
    var stacked = false
    @ViewBuilder let content: Content

    var body: some View {
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        layout {
            LabelText(title, color: Theme.secondary).frame(width: 84 * min(scale, 1.4), alignment: .leading)
            content.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct ValueText: View {
    @Environment(\.textScale) private var scale
    let text: String
    var highlightAgainst: String?

    var body: some View {
        if let other = highlightAgainst, other != text {
            // Lines that don't exist in the expected output are marked.
            let expected = Set(other.split(separator: "\n").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ", ")) })
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(text.split(separator: "\n", omittingEmptySubsequences: false).enumerated()), id: \.offset) { _, line in
                    let s = String(line)
                    Text(CodePalette.attributed(s, spans: Highlighter.value(s), size: max(12 * scale, Theme.minimumSize)))
                        .background(expected.contains(s.trimmingCharacters(in: CharacterSet(charactersIn: ", "))) ? Color.clear : Theme.fail.opacity(0.18))
                }
            }
        } else {
            Text(CodePalette.attributed(text, spans: Highlighter.value(text), size: max(12 * scale, Theme.minimumSize)))
        }
    }
}
