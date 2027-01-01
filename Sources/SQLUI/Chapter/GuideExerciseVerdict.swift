import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// The result of Verificar: green or red banner with the reason, the plan obtained in plan
/// exercises and, when the result doesn't match, the expected table on demand.
struct GuideVerdictBanner: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let verdict: GuideVerdict
    let exercise: GuideExercise
    let explainKey: String
    let report: () -> ErrorReport
    @State private var showExpected = false

    var body: some View {
        let color = verdict.ok ? Theme.pass : Theme.fail
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: verdict.ok ? "checkmark.circle.fill" : "xmark.circle.fill").accessibilityRemoveTraits(.isSelected)
                    .foregroundStyle(color)
                    .accessibilityLabel(verdict.ok ? lang.t("Right", "Certo") : lang.t("Wrong", "Errado"))
                VStack(alignment: .leading, spacing: 6) {
                    if verdict.ok {
                        Text(lang.t("Correct.", "Correto.")).font(.system(size: 13 * scale, weight: .semibold)).foregroundStyle(color)
                    }
                    Text(verdict.message(for: exercise, lang))
                        .font(.system(size: 13 * scale))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                    if !verdict.ok, let error = verdict.user?.error { ErrorFacts(error: error, statement: verdict.user?.errorStatement) }
                    if let note = verdict.note {
                        Text(note)
                            .font(.system(size: 13 * scale))
                            .foregroundStyle(Theme.warn)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }
                    if let plan = verdict.plan {
                        LabelText(verdict.ok ? lang.t("Plan", "Plano") : lang.t("Actual plan", "Plano obtido"))
                            .padding(.top, 4)
                        OutlineTree(plan.root.flattened.map { node, depth in
                            OutlineNode(node.id, depth: depth, node.displayName, note: source(of: node), tint: PlanFormat.color(of: node))
                        })
                    }
                    if canShowExpected || canExplain {
                        HStack(spacing: 14) {
                            if canShowExpected {
                                Button(showExpected ? lang.t("Hide expected result", "Ocultar resultado esperado") : lang.t("Show expected result", "Ver resultado esperado")) {
                                    showExpected.toggle()
                                }
                            }
                            if canExplain {
                                ExplainButton(key: explainKey, report: report)
                            }
                        }
                        .buttonStyle(.link)
                        .font(.system(size: 13 * scale))
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .tinted(color)
            .asksNoWidth()

            ExplanationCard(key: explainKey)
                .asksNoWidth()

            if showExpected, canShowExpected, let expected = verdict.expected {
                VStack(alignment: .leading, spacing: 6) {
                    let count = Numbers.integer(expected.rows.count, language: lang)
                    let title = verdict.inCase ? lang.t("Expected in the test case", "Esperado no caso de teste") : lang.t("Expected result", "Resultado esperado")
                    LabelText(expected.rows.count == 1
                              ? lang.t("\(title) · 1 row", "\(title) · 1 linha")
                              : lang.t("\(title) · \(count) rows", "\(title) · \(count) linhas"))
                    ResultGrid(result: expected, maxRows: 50)
                }
                .well()
                .transition(.opacity)
            }
        }
        .motionSafeAnimation(.smooth, value: showExpected)
    }

    /// Only a wrong answer from the learner: "escreva sua resposta antes" has no error to explain.
    private var canExplain: Bool { !verdict.ok && verdict.user != nil }

    private var canShowExpected: Bool {
        !verdict.ok && exercise.check != .plan && verdict.expected != nil
    }

    /// Where the node reads from: the table and the index. In backticks, so a `_` in the name
    /// doesn't turn into italics, and with a zero-width space after it, so a long name can wrap
    /// there.
    private func source(of node: PlanNode) -> String? {
        guard node.relation != nil || node.indexName != nil else { return nil }
        return "`\(node.subtitle.replacingOccurrences(of: "_", with: "_\u{200B}"))`"
    }
}

extension GuideVerdict {
    func message(for exercise: GuideExercise, _ lang: AppLanguage) -> String {
        guard ok else { return reason.isEmpty ? lang.t("Not quite yet.", "Ainda não.") : reason }
        return switch exercise.check {
        case .error: lang.t("PostgreSQL rejected it with the expected error", "O PostgreSQL recusou com o erro esperado") + (exercise.expectError.map { " (\($0))." } ?? ".")
        case .plan: lang.t("The plan matches what the exercise requires.", "O plano tem o que o exercício pede.")
        case .script: lang.t("The database ended in the expected state.", "O banco ficou no estado esperado.")
        case .result: lang.t("The result matches the reference solution.", "O resultado é igual ao da solução.")
        case .none: reason
        }
    }
}

/// What the verdict's reason lacks to tell the whole error: the code, the command, the detail and the hint.
private struct ErrorFacts: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let error: PGError
    let statement: StatementRun?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            let place = [error.code, statement.map { lang.t("in \($0.words)", "em \($0.words)") }].compactMap { $0 }
            if !place.isEmpty { Text(place.joined(separator: " ")).font(Theme.scaled(11, scale: scale, design: .monospaced)) }
            if let detail = error.detail { Text(detail).font(Theme.scaled(12, scale: scale)) }
            if let hint = error.hint { Text(lang.t("Hint: ", "Dica: ") + hint).font(Theme.scaled(12, scale: scale)) }
        }
        .foregroundStyle(Theme.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .textSelection(.enabled)
    }
}
