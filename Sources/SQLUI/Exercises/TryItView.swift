import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// Roda o código do editor num cenário (o banco original ou o de um teste), dentro de uma
/// transação desfeita no final, e mostra a saída de cada comando e o plano da última consulta.
struct TryItView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Bindable var session: ExerciseSession

    var body: some View {
        VStack(spacing: 0) {
            controls
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            Divider().overlay(Theme.hairline)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(note)
                        .font(.system(size: 12 * scale))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    output
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .measuresPane()
        }
    }

    private var controls: some View {
        let lang = app.language
        return HStack(spacing: 12) {
            Picker(lang.t("Scenario", "Cenário"), selection: $session.tryScenario) {
                Text(lang.t("Original database", "Banco original")).tag(0)
                ForEach(Array(session.exercise.tests.enumerated()), id: \.offset) { i, t in
                    if !t.setup.isEmpty { Text(t.name).tag(i + 1) }
                }
            }
            .pickerStyle(.menu)
            .fixedSize()
            .help(lang.t("A test scenario runs its setup before your code", "O cenário de um teste roda o setup dele antes do seu código"))
            Toggle(lang.t("Plan", "Plano"), isOn: $session.tryPlan)
                .toggleStyle(.namedSwitch)
                .controlSize(.mini)
                .font(Theme.scaled(12, scale: scale))
                .help(lang.t("Shows EXPLAIN (ANALYZE, BUFFERS) for the last query", "Mostra o EXPLAIN (ANALYZE, BUFFERS) da última consulta"))
            Spacer()
            HStack(spacing: 8) {
                if session.trying {
                    ProgressView().controlSize(.small)
                    if session.tryTicket?.waiting == true { WaitingTurn() }
                    Button { session.stopTry() } label: { Label(lang.t("Stop", "Parar"), systemImage: "stop.fill") }
                        .buttonStyle(.bordered)
                }
                Button { session.runTry() } label: { Label(lang.t("Try it", "Experimentar"), systemImage: "play") }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .disabled(!app.db.isReady || session.trying)
            }
            .controlSize(.small)
        }
    }

    private var note: String {
        let lang = app.language
        let tests = session.exercise.tests
        if tests.indices.contains(session.tryScenario - 1) {
            let t = tests[session.tryScenario - 1]
            return t.detail ?? lang.t("Runs the setup for test \"\(t.name)\" and then your code.", "Roda o setup do teste \"\(t.name)\" e depois o seu código.")
        }
        return lang.t(
            "Runs the editor code inside a rolled-back transaction and shows the output of each statement"
                + (session.tryPlan ? ", along with EXPLAIN ANALYZE for the last query." : "."),
            "Roda o código do editor dentro de uma transação desfeita no final e mostra a saída de cada comando"
                + (session.tryPlan ? ", com o EXPLAIN ANALYZE da última consulta." : ".")
        )
    }

    @ViewBuilder private var output: some View {
        let lang = app.language
        if let failure = session.tryFailure {
            ErrorBox(title: lang.t("Could not execute", "Não deu para executar"), message: failure)
        } else if let run = session.tryResult {
            if run.statements.isEmpty, run.internalError == nil {
                Text(lang.t("The editor is empty.", "O editor está vazio.")).font(.system(size: 12 * scale)).foregroundStyle(Theme.secondary)
            } else {
                RunOutputView(run: run)
                if let plan = run.plan {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            LabelText(lang.t("Last query plan", "Plano da última consulta"))
                            Spacer()
                            if let t = plan.executionTime {
                                Text(lang.t("execution \(Numbers.ms(t, language: lang))", "execução \(Numbers.ms(t, language: lang))")).font(Theme.scaled(11, scale: scale, design: .monospaced)).foregroundStyle(Theme.secondary)
                            }
                        }
                        PlanTreeView(plan: plan)
                    }
                } else if let error = run.planError, session.tryPlan {
                    Text(lang.t("No plan: \(error)", "Sem plano: \(error)")).font(.system(size: 12 * scale)).foregroundStyle(Theme.secondary)
                }
            }
        } else {
            Text(app.db.isReady ? lang.t("Click Try it to see your code's output.", "Aperte Experimentar para ver a saída do seu código.") : app.db.notReadyText)
                .font(.system(size: 12 * scale))
                .foregroundStyle(Theme.secondary)
        }
    }
}
