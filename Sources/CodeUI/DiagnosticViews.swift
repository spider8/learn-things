import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// A message from the compiler or the checker (`go vet`, ShellCheck): what it said, the snippet as
/// in the terminal, the short explanation when the message is known, and the way to the line.
struct DiagnosticCard: View {
    let diagnostic: Diagnostic
    /// The learner's file: only its lines lead to the editor.
    var file: String?
    var files: [String] = []
    var onReveal: ((Int) -> Void)?
    var onRevealFile: ((String, Int) -> Void)?
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    @Environment(\.codeLanguage) private var codeLanguage
    @Environment(\.pane) private var pane
    @State private var showingExplanation = false
    /// False when a card above already gave the same explanation.
    var explains = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
                // Next to the code, a message that doesn't fit on one line would become a narrow column.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) { heading; message }
                    VStack(alignment: .leading, spacing: 2) { heading; message }
                }
                Spacer(minLength: 0)
            }
            if explains, diagnostic.source != .tests, let entry = codeLanguage?.glossary(for: diagnostic, in: lang) {
                GlossaryNote(entry: entry).padding(.leading, 22)
            }
            if diagnostic.rendered != diagnostic.message {
                RenderedText(text: diagnostic.rendered)
            }
            HStack(spacing: 14) {
                if let target = revealTarget {
                    Button(target.label) { target.action() }
                }
                if diagnostic.explanation != nil, let code = diagnostic.code {
                    Button("rustc --explain \(code)") { showingExplanation = true }
                        .help(lang.t("The compiler's full explanation", "A explicação completa do compilador, em inglês"))
                }
                if let code = diagnostic.code, let url = codeLanguage?.documentation(for: diagnostic) {
                    Link(lang.t("What \(code) means", "O que é o \(code)"), destination: url)
                }
            }
            .buttonStyle(.link)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: Theme.innerRadius, fill: color.opacity(0.07))
        .sheet(isPresented: $showingExplanation) {
            ExplanationSheet(code: diagnostic.code ?? "", text: diagnostic.explanation ?? "",
                             title: codeLanguage?.glossary(for: diagnostic, in: lang)?.title, pane: pane)
        }
    }

    private var heading: some View {
        Text(codeLanguage?.heading(for: diagnostic, in: lang) ?? "")
            .font(.system(size: max(12 * scale, Theme.minimumSize), weight: .semibold, design: .monospaced))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var message: some View {
        Text(diagnostic.message)
            .font(.system(size: max(13 * scale, Theme.minimumSize), weight: .semibold))
            .foregroundStyle(Theme.text)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }

    private var color: Color { diagnostic.level == .error ? Theme.fail : Theme.warn }
    private var symbol: String { diagnostic.level == .error ? "xmark.octagon.fill" : "exclamationmark.triangle.fill" }

    private var revealTarget: (label: String, action: () -> Void)? {
        if let onRevealFile, !files.isEmpty,
           let matched = files.first(where: { diagnostic.line(in: $0) != nil }),
           let line = diagnostic.line(in: matched) {
            let label = files.count > 1
                ? lang.t("Go to \(matched):\(line)", "Ir para \(matched):\(line)")
                : lang.t("Go to Line \(line)", "Ir para a linha \(line)")
            return (label, { onRevealFile(matched, line) })
        }
        if let file, let line = diagnostic.line(in: file), let onReveal {
            return (lang.t("Go to Line \(line)", "Ir para a linha \(line)"), { onReveal(line) })
        }
        return nil
    }
}

/// The compiler's text as the terminal shows it: monospaced, scrolling sideways if needed.
struct RenderedText: View {
    let text: String
    @Environment(\.textScale) private var scale

    var body: some View {
        OverflowHorizontalScroll {
            Text(text)
                .font(.system(size: max(11.5 * scale, Theme.minimumSize), design: .monospaced))
                .foregroundStyle(Theme.prose)
                .lineSpacing(2)
                .fixedSize()
                .textSelection(.enabled)
                .padding(10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel.opacity(0.6), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
    }
}

/// The long explanation of an error code, the same as `rustc --explain`: only rustc sends one.
private struct ExplanationSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appLanguage) private var lang
    let code: String
    let text: String
    let title: String?
    /// The screen behind the sheet.
    let pane: Pane
    @State private var textHeight: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                LabelText("rustc --explain")
                Text(code).font(.title2.weight(.semibold).monospaced()).foregroundStyle(Theme.text)
                if let title {
                    Text(title).foregroundStyle(Theme.secondary)
                }
            }
            ScrollView {
                MarkdownText(text: Self.markdown(text), size: 14)
                    .environment(\.runsExamples, false)
                    .padding(.trailing, 8)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { textHeight = $0 }
            }
            .frame(height: min(max(textHeight, 200), pane.height(0.65, atLeast: 380, upTo: 760)))
            HStack {
                Text(lang.t("The compiler's own text.", "Texto do próprio compilador, em inglês.")).font(.callout).foregroundStyle(Theme.secondary)
                Spacer()
                Button(lang.t("Close", "Fechar")) { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 720)
    }

    /// The rustc explanation is Markdown with `#` headings and reference links at the end; here
    /// they become section headings and disappear, respectively.
    static func markdown(_ text: String) -> String {
        text.components(separatedBy: "\n")
            .filter { !$0.hasPrefix("[") || !$0.contains("]: http") }
            .map { $0.hasPrefix("#") && !$0.hasPrefix("#[") ? "## " + $0.drop { $0 == "#" || $0 == " " } : $0 }
            .joined(separator: "\n")
    }
}

/// A list of compiler and checker messages, errors first.
struct DiagnosticList: View {
    let diagnostics: [Diagnostic]
    var file: String?
    var files: [String] = []
    var onReveal: ((Int) -> Void)?
    var onRevealFile: ((String, Int) -> Void)?

    @Environment(\.appLanguage) private var lang
    @Environment(\.codeLanguage) private var codeLanguage

    var body: some View {
        let sorted = sorted
        let entries = sorted.map { codeLanguage?.glossary(for: $0, in: lang)?.id }
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(sorted.enumerated()), id: \.element.id) { i, diagnostic in
                DiagnosticCard(diagnostic: diagnostic, file: file, files: files, onReveal: onReveal, onRevealFile: onRevealFile,
                               explains: entries[i] == nil || entries.firstIndex(of: entries[i]) == i)
            }
        }
    }

    private var sorted: [Diagnostic] {
        diagnostics.filter { $0.level == .error } + diagnostics.filter { $0.level != .error }
    }
}
