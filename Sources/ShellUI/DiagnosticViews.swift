import LearnCore
import LearnUI
import SwiftUI
import ShellCore

/// Uma mensagem do bash ou do ShellCheck: o que ele disse, a linha apontada, a explicação curta
/// quando a mensagem é conhecida e o caminho até a linha.
struct DiagnosticCard: View {
    let diagnostic: Diagnostic
    /// O arquivo do aluno: só as linhas dele levam ao editor.
    var file: String?
    var onReveal: ((Int) -> Void)?
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
                Text(heading)
                    .font(.system(size: 12 * scale, weight: .semibold, design: .monospaced))
                    .foregroundStyle(color)
                    .fixedSize()
                Text(diagnostic.message)
                    .font(.system(size: 13 * scale, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                Spacer(minLength: 0)
            }
            if let entry = diagnostic.glossary(in: lang) {
                GlossaryNote(entry: entry).padding(.leading, 22)
            }
            if diagnostic.rendered != diagnostic.message {
                RenderedText(text: diagnostic.rendered)
            }
            HStack(spacing: 14) {
                if let file, let line = diagnostic.line(in: file), let onReveal {
                    Button(lang.t("Go to Line \(line)", "Ir para a linha \(line)")) { onReveal(line) }
                        .buttonStyle(.link)
                }
                if let code = diagnostic.code, let url = URL(string: "https://www.shellcheck.net/wiki/\(code)") {
                    Link(lang.t("What \(code) means", "O que é o \(code)"), destination: url)
                }
            }
            .font(.callout)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: Theme.innerRadius, fill: color.opacity(0.07))
    }

    private var heading: String {
        let place = diagnostic.line.map { "\(diagnostic.file ?? ""):\($0)" }
        switch diagnostic.source {
        case .syntax: return place ?? lang.t("syntax", "sintaxe")
        case .runtime: return place ?? "bash"
        case .shellcheck: return "ShellCheck" + (diagnostic.line.map { lang.t(" · line \($0)", " · linha \($0)") } ?? "")
        }
    }

    private var color: Color { diagnostic.level == .error ? Theme.fail : Theme.warn }
    private var symbol: String { diagnostic.level == .error ? "xmark.octagon.fill" : "exclamationmark.triangle.fill" }
}

/// O texto do bash como o terminal mostra: monoespaçado, rolando de lado se preciso.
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

/// Uma lista de mensagens do bash e do ShellCheck, erros primeiro.
struct DiagnosticList: View {
    let diagnostics: [Diagnostic]
    var file: String?
    var onReveal: ((Int) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(sorted) { diagnostic in
                DiagnosticCard(diagnostic: diagnostic, file: file, onReveal: onReveal)
            }
        }
    }

    private var sorted: [Diagnostic] {
        diagnostics.filter { $0.level == .error } + diagnostics.filter { $0.level != .error }
    }
}
