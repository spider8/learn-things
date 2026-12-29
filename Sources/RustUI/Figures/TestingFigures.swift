import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// Que entradas separam a função certa das erradas.
enum TestingFigures: String, FigureGroup {
    case mutants = "boundary-mutants"

    var body: some View {
        switch self {
        case .mutants: MutantsFigure()
        }
    }
}

/// A função da caixa de correio e três versões erradas dela, com capacidade 10.
nonisolated enum MailboxRule: String, CaseIterable, Sendable {
    case right, orEqual, tooStrict, always

    static let capacity = 10
    static let inputs = 0...12
    static let mutants = allCases.filter { $0 != .right }

    func accepts(_ used: Int) -> Bool {
        switch self {
        case .right: used < Self.capacity
        case .orEqual: used <= Self.capacity
        case .tooStrict: used < Self.capacity - 2
        case .always: true
        }
    }

    func body(_ lang: AppLanguage) -> String {
        let used = lang.t("used", "usadas"), capacity = lang.t("capacity", "capacidade")
        return switch self {
        case .right: "\(used) < \(capacity)"
        case .orEqual: "\(used) <= \(capacity)"
        case .tooStrict: "\(used) < \(capacity) - 2"
        case .always: "true"
        }
    }

    /// Um teste pega a versão errada quando alguma entrada dele tem outra resposta.
    func isCaught(by inputs: Set<Int>) -> Bool { inputs.contains { accepts($0) != Self.right.accepts($0) } }
}

private struct MutantsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var chosen: Set<Int> = [5, 12]

    var body: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Caption(lang.t("messages in the box: click the ones your test uses", "mensagens na caixa: clique nas que o seu teste usa"), size: 12)
                    HStack(spacing: 2) { ForEach(MailboxRule.inputs, id: \.self, content: input) }
                }
                ForEach(MailboxRule.allCases, id: \.self, content: version)
                HStack(spacing: 16) {
                    legend(lang.t("accepts", "aceita"), filled: true)
                    legend(lang.t("refuses", "recusa"), filled: false)
                }
            }
            .fixedSize()
            FigureNote(note(chosen), color: survivors(chosen).isEmpty ? Theme.pass : Theme.secondary, reserving: [note([5]), note([5, 10]), note([5, 9, 10])], lines: .center)
                .frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.25), value: chosen)
    }

    private var side: CGFloat { 23 * scale.figureScale }

    private func input(_ value: Int) -> some View {
        let on = chosen.contains(value)
        return Button { chosen.formSymmetricDifference([value]) } label: {
            Mono("\(value)", size: 12, color: on ? RoleInk.value : Theme.secondary, weight: on ? .bold : .regular)
                .frame(width: side, height: 26 * scale.figureScale)
                .background(RoleInk.value.opacity(on ? 0.24 : 0.06), in: RoundedRectangle(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(RoleInk.value.opacity(on ? 0.9 : 0.3), lineWidth: on ? 1.5 : 1))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func version(_ rule: MailboxRule) -> some View {
        let caught = rule.isCaught(by: chosen)
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Mono(rule.body(lang), size: 12, color: caught ? Theme.secondary : Theme.text, weight: .semibold).strikethrough(caught)
                Spacer(minLength: 12)
                if rule == .right {
                    Caption(lang.t("the right one", "a certa"))
                } else {
                    Image(systemName: caught ? "checkmark.circle.fill" : "exclamationmark.triangle.fill").font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(caught ? Theme.pass : Theme.warn)
                        .accessibilityHidden(true)
                    Caption(caught ? lang.t("caught", "o teste pega") : lang.t("slips through", "passa sem ser vista"), color: caught ? Theme.pass : Theme.warn, weight: .semibold)
                }
            }
            HStack(spacing: 2) { ForEach(MailboxRule.inputs, id: \.self) { cell(rule, $0) } }
        }
        .accessibilityElement(children: .combine)
    }

    private func cell(_ rule: MailboxRule, _ value: Int) -> some View {
        let accepts = rule.accepts(value), used = chosen.contains(value), differs = accepts != MailboxRule.right.accepts(value)
        let shape = RoundedRectangle(cornerRadius: 3)
        return ZStack {
            shape.fill(RoleInk.shared.opacity(accepts ? (used ? 0.75 : 0.32) : 0))
            shape.strokeBorder(used && differs ? Theme.fail : RoleInk.shared.opacity(used ? 1 : 0.4), lineWidth: used ? 2 : 1)
            // A resposta que denuncia a versão errada, só onde o teste olha.
            if used && differs { Image(systemName: "xmark").font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .heavy)).foregroundStyle(accepts ? Color.white : Theme.fail) }
        }
        .frame(width: side, height: 16 * scale.figureScale)
        .accessibilityHidden(true)
    }

    private func legend(_ name: String, filled: Bool) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(RoleInk.shared.opacity(filled ? 0.4 : 0))
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(RoleInk.shared.opacity(0.5)))
                .frame(width: 16, height: 12)
            Caption(name)
        }
    }

    private func survivors(_ chosen: Set<Int>) -> [MailboxRule] { MailboxRule.mutants.filter { !$0.isCaught(by: chosen) } }

    private func note(_ chosen: Set<Int>) -> String {
        let left = survivors(chosen).count, used = chosen.count
        if left > 0 {
            return left == 1
                ? lang.t("One wrong version gives the right answer for every input you chose. Look for where its strip differs from the right one.", "Uma versão errada dá a resposta certa em todas as entradas que você escolheu. Procure onde a faixa dela difere da certa.")
                : lang.t("\(left) wrong versions give the right answer for every input you chose. The test would pass with any of them.", "\(left) versões erradas dão a resposta certa em todas as entradas que você escolheu. O teste passaria com qualquer uma.")
        }
        return used == 2
            ? lang.t("All three caught with two inputs. The one that matters most is the first refused value, right at the edge.", "As três pegas com duas entradas. A mais importante é o primeiro valor recusado, bem na fronteira.")
            : lang.t("All three caught, with \(used) inputs. Can you do it with two?", "As três pegas, com \(used) entradas. Dá para fazer com duas?")
    }
}
