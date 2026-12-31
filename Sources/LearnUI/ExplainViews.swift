import AppKit
import LearnCore
import SwiftUI

public extension EnvironmentValues {
    /// The app's error explainer, set once at the window root. Without it (in screen tests), the
    /// Explain button doesn't appear.
    @Entry var errorExplainer: ErrorExplainer?
}

public extension View {
    /// Explanations opened here have keys that start with `scope` (the exercise and the run). On a
    /// new run or on leaving the screen, an explanation still being generated stops.
    func explainScope(_ scope: String) -> some View {
        modifier(ExplainScope(scope: scope))
    }
}

private struct ExplainScope: ViewModifier {
    @Environment(\.errorExplainer) private var explainer
    let scope: String

    func body(content: Content) -> some View {
        content
            .onChange(of: scope) { old, _ in explainer?.close(scope: old) }
            .onDisappear { explainer?.close(scope: scope) }
    }
}

/// The ✨ Explain button, next to the error. The style comes from where it is (link or bordered),
/// like the neighboring "Go to line". On a Mac that will never have the model, it doesn't appear.
public struct ExplainButton: View {
    @Environment(\.errorExplainer) private var explainer
    @Environment(\.appLanguage) private var lang
    private let key: String
    private let report: () -> ErrorReport

    /// `report` is only built on click.
    public init(key: String, report: @escaping () -> ErrorReport) {
        self.key = key
        self.report = report
    }

    public var body: some View {
        if let explainer, explainer.offers(in: lang) {
            let open = explainer.isOpen(key, in: lang)
            Button {
                explainer.toggle(report(), key: key, language: lang)
            } label: {
                Label(open ? lang.t("Hide Explanation", "Ocultar explicação") : lang.t("Explain", "Explicar"), systemImage: "sparkles")
            }
            .help(open ? lang.t("Close the explanation below the error", "Fechar a explicação abaixo do erro")
                       : lang.t("Explain this error with the Mac's on-device model", "Explicar este erro com o modelo do Mac"))
        }
    }
}

/// The explanation of the error with key `key`, right below it: it arrives bit by bit, with Stop;
/// afterward, Explain again. When the model isn't available, it says why and what to do.
public struct ExplanationCard: View {
    @Environment(\.errorExplainer) private var explainer
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    private let key: String

    public init(key: String) {
        self.key = key
    }

    public var body: some View {
        if let explainer, explainer.isOpen(key, in: lang) {
            VStack(alignment: .leading, spacing: 10) {
                header(explainer)
                if case .problem(let problem) = explainer.phase {
                    ProblemView(problem: problem, explainer: explainer)
                } else {
                    answer(explainer)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: Theme.innerRadius, fill: Theme.link.opacity(0.06))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(lang.t("Explanation", "Explicação"))
        }
    }

    private func header(_ explainer: ErrorExplainer) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles").foregroundStyle(Theme.link).accessibilityHidden(true)
            Text(lang.t("Explanation", "Explicação"))
                .font(Theme.cardTitle(scale))
                .foregroundStyle(Theme.text)
            Spacer(minLength: 8)
            if explainer.phase == .generating {
                ProgressView().controlSize(.small)
                Button(lang.t("Stop", "Parar")) { explainer.stop() }
                    .buttonStyle(.link)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
            }
        }
    }

    @ViewBuilder private func answer(_ explainer: ErrorExplainer) -> some View {
        if explainer.text.isEmpty {
            Text(explainer.phase == .generating
                 ? lang.t("Reading the error and your code…", "Lendo o erro e o seu código…")
                 : lang.t("Stopped before the first word.", "Parou antes da primeira palavra."))
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.45))
                .foregroundStyle(Theme.secondary)
        } else {
            MarkdownText(text: explainer.text, size: 13, color: Theme.prose, design: .default, leading: 0.3) { _, body, size in
                Text(body)
                    .font(.system(size: size * 0.92, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.inlineCode, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            }
        }
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(explainer.phase == .stopped
                 ? lang.t("Stopped. Written by the Mac's on-device model, without the internet. It can be wrong: check it against the original message.",
                          "Parada. Escrita pelo modelo do Mac, sem internet. Pode errar: confira com a mensagem original.")
                 : lang.t("Written by the Mac's on-device model, without the internet. It can be wrong: check it against the original message.",
                          "Gerada pelo modelo do Mac, sem internet. Pode errar: confira com a mensagem original."))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.45))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if explainer.phase != .generating {
                Button(lang.t("Explain Again", "Explicar de novo")) { explainer.retry() }
                    .buttonStyle(.link)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                    .fixedSize()
            }
        }
    }
}

private struct ProblemView: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let problem: ExplainProblem
    let explainer: ErrorExplainer

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.warn).accessibilityHidden(true)
                Text(problem.message(lang))
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            if problem.opensSettings || problem.canRetry {
                HStack(spacing: 14) {
                    if problem.opensSettings {
                        Button(lang.t("Open Settings", "Abrir Ajustes")) { Self.openAppleIntelligenceSettings() }
                    }
                    if problem.canRetry {
                        Button(lang.t("Try Again", "Tentar de novo")) { explainer.retry() }
                    }
                }
                .buttonStyle(.link)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                .padding(.leading, 22)
            }
        }
    }

    /// The Apple Intelligence & Siri pane in System Settings.
    static func openAppleIntelligenceSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Siri-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
