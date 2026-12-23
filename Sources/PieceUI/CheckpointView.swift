import AppKit
import LearnCore
import LearnUI
import PieceCore
import SwiftUI

/// A checkpoint: the editor on top and, below, the tests with step-by-step traces.
/// The reading, specification, and hints live in the right inspector.
package struct CheckpointView: View {
    @Environment(\.appLanguage) private var lang
    @AppStorage(SettingsKey.showInspector) private var showInspector = true
    @Bindable var session: CheckpointSession
    @State private var revealLine: LineReveal?
    @State private var headerHeight: CGFloat = 0

    private static let editorMinimum: CGFloat = 200
    private static let testsMinimum: CGFloat = 160

    package init(session: CheckpointSession) {
        self.session = session
    }

    package var body: some View {
        VStack(spacing: 0) {
            CheckpointHeader(session: session)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
            if !showInspector {
                Divider().overlay(Theme.hairline)
                InlineSpecBanner(checkpoint: session.checkpoint, reserved: headerHeight + Self.editorMinimum + Self.testsMinimum) {
                    showInspector = true
                }
            }
            Divider().overlay(Theme.hairline)
            VSplitView {
                CodeEditor(text: $session.code, language: .typeScript(session.completer), palette: CodePalette.editor, marks: session.marks,
                           revealLine: revealLine, name: session.checkpoint.fileName) { session.runTests() }
                    .frame(minHeight: Self.editorMinimum)
                    .background(Theme.panel)
                TestPanel(session: session) { revealLine = LineReveal(line: $0) }
                    .explainScope(session.explainScope)
                    .frame(minHeight: Self.testsMinimum)
            }
        }
        .toolbar { actions }
        .focusedSceneValue(\.exerciseMenu, session.menu)
        .task { await session.loadNames() }
        .task { await session.completer.warmUp() }
        .onChange(of: session.resultText) { _, text in
            if let text { AccessibilityNotification.Announcement(text).post() }
        }
        .confirmationDialog(lang.t("View solution before finishing?", "Ver a solução antes de terminar?"), isPresented: $session.confirmingSolution) {
            Button(lang.t("View solution", "Ver a solução")) { session.openSolution() }
            Button(lang.t("Keep trying", "Continuar tentando"), role: .cancel) {}
        } message: {
            Text(lang.t(
                "It will still be here later. A single hint is usually enough to get unstuck.",
                "Ela continua aqui depois. Uma dica costuma bastar para destravar."
            ))
        }
        .confirmationDialog(lang.t("Reset to starter code?", "Restaurar o código inicial?"), isPresented: $session.confirmingReset) {
            Button(lang.t("Reset", "Restaurar"), role: .destructive) { session.resetToStarter() }
            Button(lang.t("Cancel", "Cancelar"), role: .cancel) {}
        } message: {
            Text(lang.t(
                "Your code will be replaced by the checkpoint's starter template.",
                "O seu código dá lugar ao esqueleto do checkpoint."
            ))
        }
        .sheet(isPresented: $session.showingSolution) {
            SolutionSheet(session: session)
        }
    }

    // Keyboard shortcuts live in CheckpointCommands, which invokes the same actions.
    // Previous/next navigation sits in ContentView's leading navigation group, keeping the right
    // toolbar within the 3-group Liquid Glass limit.
    //
    // Where not everything fits, the bar moves to the overflow menu (») whatever has the lowest
    // priority: these actions, which the Checkpoint menu also has, and never Test.
    @ToolbarContentBuilder
    private var actions: some ToolbarContent {
        ToolbarSpacer(.flexible, placement: .primaryAction)
        if #available(macOS 26.1, *) {
            codeActions.visibilityPriority(.low)
            ToolbarSpacer(.fixed, placement: .primaryAction)
            testAction.visibilityPriority(.high)
        } else {
            codeActions
            ToolbarSpacer(.fixed, placement: .primaryAction)
            testAction
        }
    }

    private var codeActions: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button { session.requestReset() } label: {
                Label(lang.t("Reset starter code", "Restaurar o código inicial"), systemImage: "arrow.counterclockwise")
            }
            .disabled(!session.canReset)
            .accessibilityLabel(lang.t("Reset starter code", "Restaurar o código inicial"))
            .help(lang.t("Reset starter code", "Restaurar o código inicial"))
            Button { session.requestSolution() } label: {
                Label(lang.t("Show solution", "Mostrar a solução"), systemImage: "eye")
            }
            .accessibilityLabel(lang.t("Show solution", "Mostrar a solução"))
            .help(lang.t("Show reference implementation", "Mostrar a peça de referência"))
            if let action = session.extraAction {
                Button(action: action.perform) {
                    Label(action.title, systemImage: action.symbol)
                }
                .accessibilityLabel(action.title)
                .help(action.help ?? action.title)
            }
        }
    }

    private var testAction: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button { session.runTests() } label: {
                HStack(spacing: 6) {
                    Label(lang.t("Test", "Testar"), systemImage: "play.fill").labelStyle(.titleAndIcon)
                    KeyHint(keys: "⌘↩")
                }
            }
            .buttonStyle(.glassProminent)
            .tint(Theme.accent)
            .accessibilityLabel(lang.t("Run Tests", "Testar"))
            .help(lang.t("Run all tests (⌘↩)", "Rodar todos os testes (⌘↩)"))
        }
    }
}

/// Compact specification banner shown above the editor whenever the right inspector is closed,
/// so no checkpoint is ever left without instructions.
private struct InlineSpecBanner: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    @State private var textHeight: CGFloat = 112
    let checkpoint: Checkpoint
    /// What the header, the editor, and the tests need of the pane's height.
    let reserved: CGFloat
    let onOpenInspector: () -> Void

    /// The text scrolls, so it is what gives way in a short window: otherwise the header is cut.
    private var room: CGFloat { pane.size.height - reserved - 28 - 18 * min(scale, 1.35) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                LabelText(lang.t("Specification", "Enunciado"), color: Theme.link)
                Spacer()
                Button(action: onOpenInspector) {
                    Label(lang.t("Reading & hints", "Leitura e dicas"), systemImage: "sidebar.right")
                }
                .buttonStyle(.link)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                .help(lang.t(
                    "Open the right inspector for full reading and hints",
                    "Abrir o painel da direita para ver a leitura completa e as dicas"
                ))
            }
            ScrollView {
                MarkdownText(text: checkpoint.summary, size: 13)
                    .frame(maxWidth: Theme.wideWidth * scale, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { textHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .verticalScrollFade()
            .frame(maxHeight: min(textHeight, pane.height(0.22, atLeast: 112), max(room, 40)))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Theme.fill)
    }
}

private struct CheckpointHeader: View {
    @Environment(\.textScale) private var scale
    @State private var width: CGFloat = 0
    /// What the title, the concept in one line, and the status need side by side.
    @State private var needed: CGFloat = .infinity
    let session: CheckpointSession

    private static let spacing: CGFloat = 12

    var body: some View {
        let checkpoint = session.checkpoint
        let inline = needed <= width
        VStack(alignment: .leading, spacing: 4) {
            LabelText(eyebrow, color: Theme.link)
            HStack(alignment: .firstTextBaseline, spacing: Self.spacing) {
                // A word never breaks in the middle: the title stays in one line and shrinks.
                title(checkpoint).lineLimit(1).minimumScaleFactor(0.6)
                if inline { concept(checkpoint).lineLimit(1) }
                Spacer(minLength: 0)
                status.fixedSize()
            }
            if !inline {
                concept(checkpoint)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .help(checkpoint.concept)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background(alignment: .leading) {
            HStack(spacing: Self.spacing) {
                title(checkpoint)
                concept(checkpoint)
                Spacer(minLength: 0)
                status
            }
            .fixedSize()
            .hidden()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { needed = $0 }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private func title(_ checkpoint: Checkpoint) -> some View {
        Text(checkpoint.title)
            .font(Theme.screenTitle(scale))
            .foregroundStyle(Theme.text)
    }

    private func concept(_ checkpoint: Checkpoint) -> some View {
        Text(checkpoint.concept)
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.35))
            .foregroundStyle(Theme.secondary)
    }

    private var app: any PieceCourse { session.app }

    private var eyebrow: String {
        let checkpoint = session.checkpoint
        let all = app.book(of: checkpoint).checkpoints
        let n = (all.firstIndex { $0.id == checkpoint.id } ?? 0) + 1
        return app.t(
            "\(checkpoint.badge) · \(checkpoint.fileName) · \(n) of \(all.count)",
            "\(checkpoint.badge) · \(checkpoint.fileName) · \(n) de \(all.count)"
        )
    }

    @ViewBuilder private var status: some View {
        let saved = session.progress
        if session.running {
            Pill(text: app.t("Testing", "Testando"), color: Theme.secondary, symbol: "circle.dotted")
        } else if session.compileError != nil {
            Pill(text: app.t("Compile error", "Não compila"), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
        } else if session.codeState == .solved {
            Pill(text: app.t("Solved", "Resolvido"), color: Theme.pass, symbol: "checkmark")
        } else if session.codeState == .solvedBefore {
            Pill(text: app.t("Solved before", "Já resolvido"), color: Theme.secondary, symbol: "checkmark")
                .help(app.t("You have solved this checkpoint. The code in the editor has not been tested yet.",
                            "Você já resolveu este checkpoint. O código que está no editor ainda não foi testado."))
        } else if session.codeState == .tested, session.total > 0 {
            Pill(text: app.t("\(session.passedCount) of \(session.total) tests", "\(session.passedCount) de \(session.total) testes"), color: Theme.warn)
        } else if saved.total > 0, session.canReset {
            Pill(text: app.t("\(saved.passed) of \(saved.total) tests", "\(saved.passed) de \(saved.total) testes"), color: Theme.warn)
        } else if session.total > 0 {
            Pill(text: app.t("\(session.total) tests", "\(session.total) testes"), color: Theme.secondary)
        }
    }
}

private struct SolutionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.textScale) private var scale
    /// The window behind the sheet.
    @Environment(\.pane) private var pane
    @Environment(\.appLanguage) private var lang
    let session: CheckpointSession

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                LabelText(lang.t("Reference piece", "Peça de referência"))
                Text(session.checkpoint.title).font(.title2.weight(.semibold)).foregroundStyle(Theme.text)
            }
            ScrollView {
                Text(CodePalette.attributed(session.checkpoint.solution, size: 12.5 * scale))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
            }
            .card(radius: Theme.innerRadius, fill: Theme.panel)
            .frame(minHeight: 280)
            HStack {
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(session.checkpoint.solution, forType: .string)
                } label: { Label(lang.t("Copy", "Copiar"), systemImage: "doc.on.doc") }
                Spacer()
                Button(lang.t("Close", "Fechar")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                LoadSolutionButton(code: session.code, starter: session.checkpoint.starter, solution: session.checkpoint.solution) {
                    session.loadSolution()
                    dismiss()
                }
            }
        }
        .padding(20)
        .frame(width: min(680 * scale, max(pane.size.width, 680)), height: pane.height(0.85, atLeast: 560, upTo: 900))
    }
}
