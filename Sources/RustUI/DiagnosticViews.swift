import LearnCore
import LearnUI
import SwiftUI
import RustCore

/// Uma mensagem do compilador: o que ele disse, o trecho como no terminal, a explicação curta
/// do glossário quando o código do erro é conhecido e o caminho até a linha.
struct DiagnosticCard: View {
    let diagnostic: Diagnostic
    /// O arquivo do aluno: só as linhas dele levam ao editor.
    var file: String?
    var files: [String] = []
    var onReveal: ((Int) -> Void)?
    var onRevealFile: ((String, Int) -> Void)?
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    @State private var showingExplanation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
                Text(heading)
                    .font(.system(size: 12 * scale, weight: .semibold, design: .monospaced))
                    .foregroundStyle(color)
                Text(diagnostic.message)
                    .font(.system(size: 13 * scale, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                Spacer(minLength: 0)
            }
            if let entry = ErrorGlossary.entry(diagnostic.code, in: lang) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.title).font(.system(size: 13 * scale, weight: .semibold)).foregroundStyle(Theme.text)
                    MarkdownText(text: entry.text, size: 13)
                }
                .padding(.leading, 22)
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
            }
            .buttonStyle(.link)
            .font(.callout)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: Theme.innerRadius, fill: color.opacity(0.07))
        .sheet(isPresented: $showingExplanation) {
            ExplanationSheet(code: diagnostic.code ?? "", text: diagnostic.explanation ?? "")
        }
    }

    private var heading: String {
        switch diagnostic.level {
        // Em inglês, as mesmas palavras que o rustc escreve no terminal.
        case .error: diagnostic.code.map { lang.t("error[\($0)]", "erro[\($0)]") } ?? lang.t("error", "erro")
        case .warning: lang.t("warning", "aviso")
        case .note: lang.t("note", "nota")
        case .help: lang.t("help", "ajuda")
        case .failureNote, .other: "rustc"
        }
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

/// O texto do compilador como o terminal mostra: monoespaçado, rolando de lado se preciso.
struct RenderedText: View {
    let text: String
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Text(text)
                .font(.system(size: 11.5 * scale, design: .monospaced))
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

/// A explicação longa de um código de erro, a mesma do `rustc --explain`.
private struct ExplanationSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appLanguage) private var lang
    let code: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                LabelText("rustc --explain")
                Text(code).font(.title2.weight(.semibold).monospaced()).foregroundStyle(Theme.text)
                if let entry = ErrorGlossary.entry(code, in: lang) {
                    Text(entry.title).foregroundStyle(Theme.secondary)
                }
            }
            ScrollView {
                MarkdownText(text: Self.markdown(text), size: 14)
                    .environment(\.runsExamples, false)
                    .padding(.trailing, 8)
            }
            HStack {
                Text(lang.t("The compiler's own text.", "Texto do próprio compilador, em inglês.")).font(.callout).foregroundStyle(Theme.secondary)
                Spacer()
                Button(lang.t("Close", "Fechar")) { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 680, height: 600)
    }

    /// A explicação do rustc é Markdown com títulos `#` e links de referência no fim; aqui eles
    /// viram títulos de seção e somem, respectivamente.
    static func markdown(_ text: String) -> String {
        text.components(separatedBy: "\n")
            .filter { !$0.hasPrefix("[") || !$0.contains("]: http") }
            .map { $0.hasPrefix("#") && !$0.hasPrefix("#[") ? "## " + $0.drop { $0 == "#" || $0 == " " } : $0 }
            .joined(separator: "\n")
    }
}

/// Uma lista de mensagens do compilador, erros primeiro.
struct DiagnosticList: View {
    let diagnostics: [Diagnostic]
    var file: String?
    var files: [String] = []
    var onReveal: ((Int) -> Void)?
    var onRevealFile: ((String, Int) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(sorted) { diagnostic in
                DiagnosticCard(diagnostic: diagnostic, file: file, files: files, onReveal: onReveal, onRevealFile: onRevealFile)
            }
        }
    }

    private var sorted: [Diagnostic] {
        diagnostics.filter { $0.level == .error } + diagnostics.filter { $0.level != .error }
    }
}
