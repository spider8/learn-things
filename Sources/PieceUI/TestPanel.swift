import LearnCore
import LearnUI
import PieceCore
import SwiftUI

/// Checkpoint test panel: summary strip on top, test list on the left, and step-by-step detail
/// for the selected test on the right. In a narrow panel the list becomes a one-line menu above it.
struct TestPanel: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let session: CheckpointSession
    let onReveal: (Int) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Theme.tertiary.opacity(0.45))
                .frame(width: 36, height: 4)
                .padding(.top, 5)
                .padding(.bottom, 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            RunSummary(session: session)
            Divider().overlay(Theme.hairline)
            GeometryReader { geo in
                if CompactTestPicker<Int>.isNeeded(width: geo.size.width, scale: scale) {
                    VStack(spacing: 0) {
                        if !session.names.isEmpty {
                            CompactTestPicker(items: tests, selection: Bindable(session).selectedTest)
                            Divider().overlay(Theme.hairline)
                        }
                        detail(CGSize(width: geo.size.width, height: geo.size.height - 36))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else {
                    let listWidth = min(max(geo.size.width * 0.34, 210), 340)
                    HStack(spacing: 0) {
                        TestList(session: session)
                            .frame(width: listWidth)
                        Divider().overlay(Theme.hairline)
                        detail(CGSize(width: geo.size.width - listWidth - 1, height: geo.size.height))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
    }

    private var tests: [CompactTestPicker<Int>.Item] {
        session.names.enumerated().map { i, name in
            let outcome = session.result(i)?.outcome
            return .init(id: i, title: name, symbol: TestRow.symbolName(outcome), state: TestRow.state(outcome, lang))
        }
    }

    @ViewBuilder private func detail(_ size: CGSize) -> some View {
        if let error = session.compileError {
            // Scrolls: the explanation can be taller than the panel.
            ScrollView {
                Notice(
                    symbol: "exclamationmark.triangle",
                    color: Theme.fail,
                    title: lang.t("The file does not compile; tests did not run.", "O arquivo não compila; os testes não rodaram.")
                ) {
                    Text(error.message)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.5, design: .monospaced))
                        .textSelection(.enabled)
                    let key = session.explainScope + "/compile"
                    HStack(spacing: 14) {
                        if let line = error.line {
                            Button(lang.t("Go to Line \(line)", "Ir para a linha \(line)")) { onReveal(line) }
                        }
                        ExplainButton(key: key) { session.compileReport(error) }
                    }
                    .buttonStyle(.link)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    ExplanationCard(key: key)
                }
            }
        } else if let failure = session.failure {
            Notice(
                symbol: "bolt.horizontal.circle",
                color: Theme.fail,
                title: lang.t("The app could not run the tests.", "O app não conseguiu rodar os testes.")
            ) {
                Text(failure)
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .textSelection(.enabled)
            }
        } else if let index = session.selectedTest, let run = session.result(index) {
            TestDetail(session: session, run: run, size: size, onReveal: onReveal)
                .id(run.index)
        } else if let index = session.selectedTest, session.names.indices.contains(index) {
            EmptyState(
                symbol: "circle.dashed",
                title: session.names[index],
                text: lang.t("This test hasn't run yet. Use Run Tests (⌘↩).", "Este teste ainda não rodou. Use Testar (⌘↩).")
            )
        } else {
            EmptyState(
                symbol: "play.circle",
                title: lang.t("Write the piece and run the tests", "Escreva a peça e rode os testes"),
                text: lang.t(
                    "Use Run Tests (⌘↩). Each test shows, step by step, what your piece did and what was expected.",
                    "Use Testar (⌘↩). Cada teste mostra, passo a passo, o que a sua peça fez e o que se esperava dela."
                )
            )
        }
    }
}

/// Summary strip for the last run.
private struct RunSummary: View {
    let session: CheckpointSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        // The sentence wraps and the button labels are never cut; without room for one line of it
        // beside the buttons, they go below.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                status
                Spacer(minLength: 8)
                actions
            }
            VStack(alignment: .leading, spacing: 6) {
                status
                actions
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4).monospacedDigit())
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .frame(minHeight: 40)
        .fixedSize(horizontal: false, vertical: true)
        .background(session.allPassed ? Theme.pass.opacity(0.1) : .clear)
        .motionSafeAnimation(.smooth(duration: 0.25), value: session.allPassed)
    }

    @ViewBuilder private var actions: some View {
        if session.allPassed {
            HStack(spacing: 8) {
                Button { session.requestSolution() } label: { Label(lang.t("See the Solution", "Ver a solução"), systemImage: "eye") }
                    .help(lang.t("Show the reference piece", "Mostrar a peça de referência"))
                if let next = session.nextStep?.button {
                    Button(action: next.perform) { Label(next.title, systemImage: next.symbol) }
                        .buttonStyle(.borderedProminent)
                        .help(next.help ?? next.title)
                }
            }
            .fixedSize()
            .transition(.opacity)
        }
    }

    /// The lab runs an earlier version than the one in the editor, until this one passes.
    @ViewBuilder private var labNote: some View {
        if let passing = session.progress.passingCode, passing != session.code {
            Text(lang.t("The lab keeps your last version that passed.",
                        "O laboratório segue com a sua última versão que passou."))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
        }
    }

    private var notRunYet: String {
        guard let saved = session.savedRun else {
            return lang.t("\(session.total) tests, not run yet.", "\(session.total) testes, ainda sem rodar.")
        }
        return lang.t("Last time, \(saved.passed) of \(saved.total) tests passed.",
                      "Na última vez, \(saved.passed) de \(saved.total) testes passaram.")
    }

    @ViewBuilder private var status: some View {
        if session.running {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(lang.t("Testing…", "Testando…")).foregroundStyle(Theme.secondary)
            }
        } else if session.allPassed, let text = session.resultText {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.title3)
                    .foregroundStyle(Theme.pass)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(text).fontWeight(.semibold).foregroundStyle(Theme.text)
                    Text(session.nextStep?.text ?? "")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        } else if let text = session.resultText {
            HStack(spacing: 8) {
                if session.compileError != nil || session.failure != nil {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.fail).accessibilityHidden(true)
                } else {
                    ZeroSafeProgressBar(value: Double(session.passedCount), total: Double(max(session.total, 1)), tint: Theme.warn, height: 6)
                        .frame(width: 84)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(text).foregroundStyle(Theme.text).contentTransition(.numericText())
                    labNote
                }
            }
            .accessibilityElement(children: .combine)
        } else if session.total > 0 {
            VStack(alignment: .leading, spacing: 1) {
                Text(notRunYet)
                    .foregroundStyle(Theme.secondary)
                labNote
            }
            .accessibilityElement(children: .combine)
        }
    }
}

private struct TestList: View {
    @Bindable var session: CheckpointSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appLanguage) private var lang

    var body: some View {
        ScrollViewReader { proxy in
            List(selection: $session.selectedTest) {
                ForEach(Array(session.names.enumerated()), id: \.offset) { i, name in
                    TestRow(name: name, outcome: session.result(i)?.outcome, dimmed: session.running)
                        .tag(i)
                        .id(i)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .accessibilityLabel(lang.t("Tests", "Testes"))
            .onChange(of: session.selectedTest) { _, i in
                guard let i else { return }
                withAnimation(reduceMotion ? nil : .smooth) { proxy.scrollTo(i) }
            }
        }
    }
}

private struct TestRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    /// Increased on the selected row while the list has the focus: its background is the accent color.
    @Environment(\.backgroundProminence) private var prominence
    let name: String
    let outcome: TestResult.Outcome?
    let dimmed: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            symbol.frame(width: 14)
            Text(name)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.45))
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .opacity(dimmed ? 0.55 : 1)
        .padding(.vertical, 2)
        .help(name)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name), \(Self.state(outcome, lang))")
    }

    static func state(_ outcome: TestResult.Outcome?, _ lang: AppLanguage) -> String {
        switch outcome {
        case .passed: lang.t("passed", "passou")
        case .failed: lang.t("failed", "falhou")
        case .timedOut: lang.t("timed out", "passou do tempo")
        case nil: lang.t("not run", "não rodou")
        }
    }

    static func symbolName(_ outcome: TestResult.Outcome?) -> String {
        switch outcome {
        case .passed: "checkmark.circle.fill"
        case .failed: "xmark.circle.fill"
        case .timedOut: "hourglass.circle.fill"
        case nil: "circle.dashed"
        }
    }

    private var symbol: some View {
        let color = switch outcome {
        case .passed: Theme.pass
        case .failed: Theme.fail
        case .timedOut: Theme.warn
        case nil: Theme.tertiary
        }
        return Image(systemName: Self.symbolName(outcome)).foregroundStyle(prominence == .increased ? .white : color)
    }
}

/// Selected test: the course's picture of the piece (the Reassembler tape in TCP), steps, and
/// console.log output.
private struct TestDetail: View {
    let session: CheckpointSession
    let run: TestResult
    let size: CGSize
    let onReveal: (Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @FocusState private var stepsFocused: Bool

    var body: some View {
        if let step = pictureStep, let picture = session.app.picture(for: session.checkpoint, run: run, step: step, scale: scale) {
            let natural = picture.natural + 2 * Self.pictureMargin
            if size.width >= natural + 380 {
                let width = min(size.width / 2, picture.wide + 2 * Self.pictureMargin)
                HStack(spacing: 0) {
                    ScrollView { draw(picture, width: max(width, natural)).padding(.vertical, 12) }
                        .scrollBounceBehavior(.basedOnSize)
                        .frame(width: max(width, natural))
                    Divider().overlay(Theme.hairline)
                    steps {}
                }
            } else if size.height >= 320 {
                VStack(spacing: 0) {
                    draw(picture, width: size.width).padding(.vertical, 12)
                    Divider().overlay(Theme.hairline)
                    steps {}
                }
            } else {
                // Too low for both: the picture scrolls with the steps instead of hiding them.
                steps {
                    draw(picture, width: size.width - 24).padding(.bottom, 10)
                }
            }
        } else {
            steps {}
        }
    }

    private static let pictureMargin: CGFloat = 16

    private func draw(_ picture: StepPicture, width: CGFloat) -> some View {
        picture.draw(width - 2 * Self.pictureMargin)
            .padding(.horizontal, Self.pictureMargin)
    }

    private func steps(@ViewBuilder above: () -> some View) -> some View {
        let above = above()
        return ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    above
                    if run.outcome == .timedOut {
                        Notice(
                            symbol: "hourglass",
                            color: Theme.warn,
                            title: lang.t(
                                "Exceeded \(Int(PieceRunner.testTimeLimit)) s and was interrupted.",
                                "Passou de \(Int(PieceRunner.testTimeLimit)) s e foi interrompido."
                            )
                        ) {
                            MarkdownText(text: lang.t(
                                "Probable infinite loop: check the exit conditions of your `while` and `for` loops.",
                                "Provável laço sem fim: confira as condições de parada dos seus `while` e `for`."
                            ), size: 12, color: Theme.secondary)
                        }
                    }
                    ForEach(Array(run.steps.enumerated()), id: \.offset) { i, step in
                        StepRow(step: step, selected: session.selectedStep == i, onReveal: onReveal)
                            .id(i)
                            .contentShape(Rectangle())
                            .onTapGesture { select(i) }
                            .accessibilityAction { select(i) }
                    }
                    // Below the failing step, which is the last one: the panel opens scrolled to it,
                    // and above the list the button would start out of view.
                    if !run.passed {
                        let key = session.explainScope + "/test\(run.index)"
                        ExplainButton(key: key) { session.testReport(run) }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .padding(.vertical, 4)
                        ExplanationCard(key: key)
                            .padding(.bottom, 8)
                    }
                    if !run.logs.isEmpty { logs }
                }
                .frame(maxWidth: 720 * min(scale, 1.4), alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .focusable()
            .focused($stepsFocused)
            .onMoveCommand { direction in
                switch direction {
                case .up: move(by: -1)
                case .down: move(by: 1)
                default: break
                }
            }
            .accessibilityLabel(lang.t("Test steps", "Passos do teste"))
            // A task, not onAppear: the panel only has its height after the first layout.
            .task { scroll(proxy) }
            .onChange(of: session.selectedStep) { _, _ in scroll(proxy) }
            // The first layout can be narrower, with taller rows: the offset it asked for ends up past
            // the end of the final content, and the panel shows nothing.
            .onChange(of: size) { _, _ in
                if let i = session.selectedStep { proxy.scrollTo(i, anchor: .center) }
            }
        }
    }

    /// Step the picture shows: the selected step, or the latest one with a snapshot before it.
    private var pictureStep: Int? {
        let upTo = min(session.selectedStep ?? run.steps.count - 1, run.steps.count - 1)
        guard upTo >= 0 else { return nil }
        return run.steps[...upTo].lastIndex { $0.ref != nil || $0.snap != nil }
    }

    private func select(_ step: Int) {
        session.selectedStep = step
        stepsFocused = true
    }

    private func move(by delta: Int) {
        guard !run.steps.isEmpty else { return }
        let current = session.selectedStep ?? (delta > 0 ? -1 : run.steps.count)
        session.selectedStep = min(max(current + delta, 0), run.steps.count - 1)
    }

    private func scroll(_ proxy: ScrollViewProxy) {
        guard let i = session.selectedStep else { return }
        withAnimation(reduceMotion ? nil : .smooth) { proxy.scrollTo(i, anchor: .center) }
    }

    private var logs: some View {
        VStack(alignment: .leading, spacing: 4) {
            LabelText("console.log")
            ForEach(Array(run.logs.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.5, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                    .textSelection(.enabled)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: Theme.innerRadius)
        .padding(.top, 10)
    }
}

private struct StepRow: View {
    let step: TestStep
    let selected: Bool
    let onReveal: (Int) -> Void
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang

    private var size: CGFloat { 12 * scale }
    /// As linhas de uma árvore certa: o bastante para reconhecê-la sem empurrar os outros passos.
    private static let shownLines = 16

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                icon.frame(width: 14)
                if step.ok, let lines = step.actualLines {
                    VStack(alignment: .leading, spacing: 4) {
                        label
                        value((lines.prefix(Self.shownLines) + (lines.count > Self.shownLines ? ["…"] : [])).joined(separator: "\n"), color: Theme.secondary)
                    }
                } else if step.kind == .check, step.ok, let actual = step.actual {
                    // Without room for both in one line, the value goes below: side by side, each
                    // one lost half of its text.
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            label.fixedSize()
                            Spacer(minLength: 8)
                            value(actual, color: Theme.secondary).fixedSize()
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            label
                            value(actual, color: Theme.secondary)
                        }
                    }
                } else {
                    label
                }
                Spacer(minLength: 0)
            }
            if !step.ok { failure.padding(.leading, 22) }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(selected ? Theme.selection : .clear, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(step.label)
        .accessibilityValue(spokenState)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityActions {
            if let at = step.at {
                Button(lang.t("Go to Line \(at.line)", "Ir para a linha \(at.line)")) { onReveal(at.line) }
            }
        }
    }

    private var label: some View {
        Text(step.label)
            .font(.system(size: size, design: .monospaced))
            .foregroundStyle(step.kind == .action ? Theme.text : Theme.prose)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var spokenState: String {
        if let error = step.error { return lang.t("exception: \(error)", "exceção: \(error)") }
        if let difference = step.difference {
            let expected = line(difference.first, of: difference.expected), actual = line(difference.first, of: difference.actual)
            return lang.t(
                "failed. At the first difference, expected \(expected), got \(actual)",
                "falhou. Na primeira diferença, esperado \(expected), obtido \(actual)"
            )
        }
        if !step.ok {
            return lang.t(
                "failed. Expected \(step.expected ?? ""), got \(step.actual ?? "")",
                "falhou. Esperado \(step.expected ?? ""), obtido \(step.actual ?? "")"
            )
        }
        if step.kind == .action { return lang.t("action", "ação") }
        return step.actual.map { lang.t("passed, \($0)", "passou, \($0)") } ?? lang.t("passed", "passou")
    }

    @ViewBuilder private var icon: some View {
        if !step.ok {
            Image(systemName: "xmark").foregroundStyle(Theme.fail).font(.caption.bold())
        } else if step.kind == .check {
            Image(systemName: "checkmark").foregroundStyle(Theme.pass).font(.caption.bold())
        } else {
            Image(systemName: "arrow.forward").foregroundStyle(Theme.tertiary).font(.caption.weight(.semibold))
        }
    }

    @ViewBuilder private var failure: some View {
        if let error = step.error {
            VStack(alignment: .leading, spacing: 4) {
                Text(error).font(.system(size: size, design: .monospaced)).foregroundStyle(Theme.fail).textSelection(.enabled)
                if let at = step.at {
                    Button(lang.t("Go to Line \(at.line) of \(at.file).ts", "Ir para a linha \(at.line) de \(at.file).ts")) { onReveal(at.line) }
                        .buttonStyle(.link)
                        .font(.callout)
                }
            }
        } else if let difference = step.difference {
            VStack(alignment: .leading, spacing: 4) {
                Text(lang.t("The first difference is marked.", "A primeira diferença está marcada."))
                    .font(.callout)
                    .foregroundStyle(Theme.secondary)
                LabelText(lang.t("expected", "esperado"))
                lines(difference.expected, of: difference, color: Theme.pass)
                LabelText(lang.t("actual", "obtido"))
                lines(difference.actual, of: difference, color: Theme.fail)
            }
        } else {
            let expected = value(step.expected ?? "", color: Theme.pass)
            let actual = value(step.actual ?? "", color: Theme.fail)
            ViewThatFits(in: .horizontal) {
                Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 4) {
                    GridRow { LabelText(lang.t("expected", "esperado")); expected }
                    GridRow { LabelText(lang.t("actual", "obtido")); actual }
                }
                VStack(alignment: .leading, spacing: 4) {
                    LabelText(lang.t("expected", "esperado"))
                    expected
                    LabelText(lang.t("actual", "obtido"))
                    actual
                }
            }
        }
    }

    private func line(_ index: Int, of lines: [String]) -> String {
        lines.indices.contains(index) ? lines[index] : lang.t("(the list ends here)", "(a lista acaba aqui)")
    }

    /// Um texto só, para a seleção passar de uma linha à outra.
    private func lines(_ all: [String], of difference: LineDifference, color: Color) -> some View {
        let shown = difference.shown(of: all)
        var text = AttributedString()
        func add(_ line: String, color: Color, marked: Bool = false) {
            var part = AttributedString(line)
            part.foregroundColor = color
            if marked { part.backgroundColor = color.opacity(0.2) }
            text += (text.characters.isEmpty ? "" : "\n") + part
        }
        if shown.lowerBound > 0 { add("…", color: Theme.tertiary) }
        for index in shown { add(all[index], color: color, marked: index == difference.first) }
        if difference.first >= all.count { add(line(difference.first, of: all), color: Theme.tertiary) }
        if shown.upperBound < all.count { add("…", color: Theme.tertiary) }
        return Text(text)
            .font(.system(size: size, design: .monospaced))
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func value(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: size, design: .monospaced))
            .foregroundStyle(color)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Banner with symbol and title when there is no step list to display.
private struct Notice<Content: View>: View {
    @Environment(\.textScale) private var scale
    let symbol: String
    let color: Color
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
                    .foregroundStyle(Theme.text)
                content
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .card(radius: Theme.innerRadius, fill: color.opacity(0.08))
        .padding(12)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}
