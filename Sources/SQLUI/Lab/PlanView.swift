import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// "Execution plan": a query measured with EXPLAIN (ANALYZE, BUFFERS), the plan tree and its
/// reading. The side panel's controls measure again on their own.
struct PlanView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane

    private var lab: PlanLab { app.planLab }

    private var query: Binding<String> {
        let fallback = PlanLab.defaultQuery
        return Binding(
            get: { app.progress.planQuery ?? fallback },
            set: { app.progress.planQuery = $0 == fallback ? nil : $0 }
        )
    }

    var body: some View {
        let lang = app.language
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScreenHeader(
                    title: lang.t("Execution plan", "Plano de execução"),
                    subtitle: lang.t(
                        "The query's EXPLAIN ANALYZE, node by node. Toggle indexes and planner settings in the inspector: everything runs in a rolled-back transaction.",
                        "O EXPLAIN ANALYZE da consulta, nó a nó. Desligue índices e mude o planner no painel: tudo roda numa transação desfeita ao final."
                    )
                )
                // In a wide window the query and the reading sit beside the tree, not above and
                // below it: you can edit the SQL while looking at the plan.
                LabColumns(leading: 0.36, splitsAt: 1180) {
                    queryCard
                    planCard.inTrailingColumn()
                    if let result = lab.run?.last, let st = lab.run?.statements.last(where: { $0.result?.hasRows == true }) {
                        resultCard(result, total: st.total)
                    }
                    if let plan = lab.run?.plan {
                        reading(plan)
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 24)
            .frame(maxWidth: Theme.labMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { actions }
        .motionSafeAnimation(.smooth, value: lab.run)
        .task(id: Trigger(controls: lab.controls, ready: app.db.isReady, generation: app.db.generation, language: app.language)) {
            guard app.db.isReady else { return }
            await lab.loadDefaults(db: app.db)
            guard !Task.isCancelled, lab.needsRun(generation: app.db.generation) else { return }
            if lab.run != nil {
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled else { return }
            }
            await lab.execute(query.wrappedValue, db: app.db, language: app.language)
        }
    }

    private struct Trigger: Hashable {
        let controls: PlanLab.Controls
        let ready: Bool
        let generation: Int
        let language: AppLanguage
    }

    private var marks: [LineMark] {
        guard let run = lab.run, lab.source == query.wrappedValue, let mark = run.errorLine(in: query.wrappedValue) else { return [] }
        return [mark]
    }

    private var queryCard: some View {
        let lang = app.language
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    LabelText(lang.t("Query", "Consulta"))
                    Pill(text: "EXPLAIN (ANALYZE, BUFFERS)", color: Theme.link)
                    Spacer()
                    Pill(text: lang.t("rolled back", "desfeito ao final"), color: Theme.secondary, symbol: "arrow.uturn.backward")
                }
                CodeEditor(text: query, language: .sql, palette: CodePalette.editor, marks: marks, onRun: run)
                    .frame(height: pane.height(0.26, atLeast: 176 * scale, upTo: 360 * scale))
                    .editorFrame()
            }
        }
    }

    private var planCard: some View {
        let lang = app.language
        return Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    LabelText(lang.t("Execution plan", "Plano de execução"))
                    Spacer()
                    if lab.running {
                        if lab.ticket?.waiting == true { WaitingTurn() }
                        ProgressView().controlSize(.small)
                    }
                    LabelText(StoreDatabase.name)
                }
                Text(lang.t("Read inside out: each node passes rows up to the node above it.", "Leia de dentro para fora: cada nó entrega linhas ao nó acima dele."))
                    .font(Theme.scaled(12, scale: scale))
                    .foregroundStyle(Theme.secondary)
                planContent
            }
        }
    }

    @ViewBuilder private var planContent: some View {
        let lang = app.language
        if let run = lab.run {
            if let failure = run.internalError {
                ErrorBox(title: lang.t("Query did not run", "A consulta não chegou a rodar"), message: failure)
            }
            if let e = run.error {
                ErrorBox(error: e, statement: run.errorStatement)
            } else if let plan = run.plan {
                PlanTreeView(plan: plan)
            } else if let planError = run.planError {
                ErrorBox(title: lang.t("Could not measure plan", "Não deu para medir o plano"), message: planError)
            } else if run.internalError == nil {
                note(lang.t("A plan appears when the script ends with a query: SELECT, or INSERT, UPDATE, and DELETE (with or without RETURNING).", "O plano aparece quando o script termina numa consulta: SELECT, ou INSERT, UPDATE e DELETE (com ou sem RETURNING)."))
            }
        } else if !app.db.isReady {
            DatabaseWaitingState(db: app.db)
        } else {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(lang.t("Measuring query…", "Medindo a consulta…")).font(Theme.scaled(12, scale: scale)).foregroundStyle(Theme.secondary)
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(Theme.scaled(12, scale: scale))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func resultCard(_ result: PGResult, total: Int) -> some View {
        let lang = app.language
        return Card(padding: 14) {
            DisclosureGroup {
                ResultGrid(result: result, total: total, maxHeight: pane.height(0.4, atLeast: 240))
                    .padding(.top, 8)
            } label: {
                let count = Numbers.integer(total, language: lang)
                HStack(spacing: 8) {
                    LabelText(total == 1 ? lang.t("Result · 1 row", "Resultado · 1 linha") : lang.t("Result · \(count) rows", "Resultado · \(count) linhas"))
                    Spacer()
                    Text(lang.t("Click to expand", "Clique para abrir"))
                        .font(Theme.scaled(11, scale: scale))
                        .foregroundStyle(Theme.secondary)
                }
            }
        }
    }

    private func reading(_ plan: Plan) -> some View {
        let lang = app.language
        return VStack(alignment: .leading, spacing: 12) {
            LabelText(lang.t("What the plan says", "O que o plano diz"))
            GuideText(html: PlanReading.html(plan, language: lang), size: 15)
                .textSelection(.enabled)
        }
        .frame(maxWidth: Theme.measure * scale, alignment: .leading)
        .padding(.horizontal, 4)
        .padding(.top, 6)
    }

    private var actions: some View {
        let lang = app.language
        return VStack(spacing: 0) {
            Divider().overlay(Theme.hairline)
            HStack(spacing: 8) {
                Spacer()
                if query.wrappedValue != PlanLab.defaultQuery {
                    Button { app.progress.planQuery = nil } label: {
                        Label(lang.t("Original query", "Consulta original"), systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(.bordered)
                    .help(lang.t("Restore the sample query", "Volta à consulta de exemplo"))
                }
                if lab.running {
                    Button { app.db.cancel(lab.ticket) } label: { Label(lang.t("Stop", "Interromper"), systemImage: "stop.fill") }
                        .buttonStyle(.bordered)
                }
                Button(action: run) {
                    HStack(spacing: 8) {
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
            .figureControls()
            .padding(.horizontal, 28)
            .padding(.vertical, 10)
            .frame(maxWidth: Theme.labMaxWidth)
            .frame(maxWidth: .infinity)
            .background(.bar)
        }
    }

    private func run() {
        Task { await lab.execute(query.wrappedValue, db: app.db, language: app.language) }
    }
}

/// The plan's side panel: indexes of the tables read and the planner settings.
struct PlanInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale

    var body: some View {
        let lang = app.language
        @Bindable var lab = app.planLab
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    LabelText(lang.t("Lab", "Laboratório"), color: Catalog.lab)
                    Text(lang.t("Execution plan", "Plano de execução"))
                        .font(Theme.panelTitle(scale))
                        .accessibilityAddTraits(.isHeader)
                        .foregroundStyle(Theme.text)
                }
                section(lang.t("Indexes", "Índices")) {
                    indexList(lab)
                    explanation(lang.t(
                        "Toggling an index off drops it inside the measurement transaction, which is rolled back at the end: nothing is actually lost. Without it, an Index Scan becomes a Seq Scan, and the planner may even change join order. Primary keys and UNIQUE indexes drop along with their constraint.",
                        "Desligar um índice o apaga dentro da transação da medição, que é desfeita ao final: nada some de verdade. Sem ele, um Index Scan vira Seq Scan, e o planner pode até trocar a ordem dos joins. Chaves primárias e UNIQUE saem com a constraint."
                    ))
                }
                section("Planner") {
                    VStack(spacing: 0) {
                        setting("work_mem", lang.t("Memory per sort or hash operation", "Memória por operação de sort ou hash")) {
                            Stepper {
                                Text(PlannerSettings.memory(lab.settings.workMemKB, language: lang))
                                    .font(.system(size: 12 * scale, weight: .semibold, design: .monospaced))
                                    .frame(minWidth: 52 * scale, alignment: .trailing)
                            } onIncrement: {
                                lab.settings.workMemKB = PlannerSettings.workMemSteps.first { $0 > lab.settings.workMemKB } ?? lab.settings.workMemKB
                            } onDecrement: {
                                lab.settings.workMemKB = PlannerSettings.workMemSteps.last { $0 < lab.settings.workMemKB } ?? lab.settings.workMemKB
                            }
                        }
                        Divider().overlay(Theme.hairline)
                        setting("random_page_cost", lang.t("Cost of a non-sequential page fetch", "Custo de uma leitura fora de ordem")) {
                            HStack(spacing: 8) {
                                Slider(value: Binding(
                                    get: { lab.settings.randomPageCost },
                                    set: { lab.settings.randomPageCost = ($0 * 10).rounded() / 10 }
                                ), in: 1...8)
                                .accessibilityLabel("random_page_cost")
                                .accessibilityValue(String(format: "%.1f", lab.settings.randomPageCost))
                                .figureControls()
                                .frame(width: 96)
                                Text(String(format: "%.1f", lab.settings.randomPageCost))
                                    .font(.system(size: 12 * scale, weight: .semibold, design: .monospaced))
                                    .frame(width: 28 * scale, alignment: .trailing)
                            }
                        }
                        toggle("enable_hashjoin", lang.t("Let planner choose Hash Join", "Deixa o planner escolher Hash Join"), $lab.settings.hashJoin)
                        toggle("enable_mergejoin", lang.t("Let planner choose Merge Join", "Deixa o planner escolher Merge Join"), $lab.settings.mergeJoin)
                        toggle("enable_nestloop", lang.t("Let planner choose Nested Loop", "Deixa o planner escolher Nested Loop"), $lab.settings.nestLoop)
                        toggle("enable_seqscan", lang.t("Let planner scan the whole table", "Deixa o planner ler a tabela inteira"), $lab.settings.seqScan)
                        toggle("enable_indexscan", lang.t("Let planner use Index Scan", "Deixa o planner usar Index Scan"), $lab.settings.indexScan)
                    }
                    explanation(lang.t(
                        "Applies only to this measurement (SET LOCAL). Disabling an enable_* flag does not forbid the node: since PostgreSQL 18, the planner picks the plan with the fewest disabled nodes, so it still uses one if there is no alternative. The store tables are small, and with few pages a Seq Scan often wins even when an index exists.",
                        "Valem só para a medição (SET LOCAL). Desligar um enable_* não proíbe o nó: desde o PostgreSQL 18, o planner fica com o plano que tem menos nós desligados, e ainda usa um deles se não houver outro caminho. As tabelas da loja são pequenas, e com poucas páginas o Seq Scan costuma ganhar mesmo havendo índice."
                    ))
                }
                Button { lab.restoreDefaults() } label: { Label(lang.t("Restore defaults", "Restaurar padrões"), systemImage: "arrow.counterclockwise") }
                    .buttonStyle(.bordered)
                    .figureControls()
                    .disabled(lab.isDefault)
                if !lab.prep.isEmpty {
                    section(lang.t("Before the query", "Antes da consulta")) {
                        Text(lab.prep)
                            .font(Theme.scaled(11, scale: scale, design: .monospaced))
                            .foregroundStyle(Theme.text)
                            .textSelection(.enabled)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
        .motionSafeAnimation(.smooth, value: lab.indexes)
    }

    @ViewBuilder private func indexList(_ lab: PlanLab) -> some View {
        let lang = app.language
        if lab.indexes.isEmpty {
            Text(lab.run == nil
                 ? lang.t("Run the query to see indexes on the tables it reads.", "Execute a consulta para ver os índices das tabelas que ela lê.")
                 : lab.run?.plan == nil
                 ? lang.t("There is no plan for this query, so there are no tables to list indexes for.", "Não há plano para esta consulta, então não há tabelas de que listar os índices.")
                 : lang.t("The tables in this plan have no indexes.", "As tabelas deste plano não têm índices."))
                .font(.system(size: 12 * scale))
                .foregroundStyle(Theme.secondary)
        } else {
            let tables = Array(Dictionary(grouping: lab.indexes, by: \.table)).sorted { $0.key < $1.key }
            VStack(alignment: .leading, spacing: 12) {
                ForEach(tables, id: \.key) { table, indexes in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(table)
                            .font(Theme.scaled(11, scale: scale, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Theme.secondary)
                        ForEach(indexes) { index in
                            indexRow(index, lab: lab)
                        }
                    }
                }
            }
        }
    }

    private func indexRow(_ index: PlanIndex, lab: PlanLab) -> some View {
        let on = Binding(get: { !lab.disabledIndexes.contains(index.name) }, set: { lab.setIndex(index, enabled: $0) })
        let used = lab.run?.plan?.root.flattened.contains { $0.node.indexName == index.name } == true
        return HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(index.name)
                        .font(.system(size: 12 * scale, weight: .semibold, design: .monospaced))
                        .foregroundStyle(on.wrappedValue ? Theme.text : Theme.secondary)
                        .strikethrough(!on.wrappedValue)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if used {
                        Image(systemName: "checkmark.circle.fill").accessibilityRemoveTraits(.isSelected)
                            .font(Theme.scaled(10, scale: scale))
                            .foregroundStyle(Theme.pass)
                            .help(app.language.t("The current plan uses this index", "O plano atual usa este índice"))
                            .accessibilityLabel(app.language.t("used by the current plan", "usado pelo plano atual"))
                    }
                }
                Text((index.primary ? "PK · " : index.constraint != nil ? "UNIQUE · " : "") + index.definition)
                    .font(Theme.scaled(11, scale: scale))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 4)
            Toggle(index.name, isOn: on)
                .labelsHidden()
                .toggleStyle(.namedSwitch)
                .figureControls(from: .mini)
        }
        .padding(.vertical, 5)
    }

    private func setting<Control: View>(_ name: String, _ detail: String, @ViewBuilder control: () -> Control) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                    .font(.system(size: 12 * scale, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.text)
                Text(detail)
                    .font(Theme.scaled(11, scale: scale))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            control()
        }
        .padding(.vertical, 9)
    }

    private func toggle(_ name: String, _ detail: String, _ value: Binding<Bool>) -> some View {
        VStack(spacing: 0) {
            Divider().overlay(Theme.hairline)
            setting(name, detail) {
                Toggle(name, isOn: value)
                    .labelsHidden()
                    .toggleStyle(.namedSwitch)
                    .figureControls(from: .mini)
            }
        }
    }

    private func explanation(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12 * scale))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LabelText(title)
            content()
        }
    }
}
