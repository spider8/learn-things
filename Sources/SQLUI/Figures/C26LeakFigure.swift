import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// As vinte linhas da tabela diante de dois filtros: o da view e a função do leitor.
struct LeakFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var leak = BarrierLeak()

    private var k: CGFloat { scale.figureScale }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Cost declared by the function", "Custo declarado pela função"), selection: $leak.cheap, options: [(true, "COST 0.0000001"), (false, "COST 100")])
                FlowLayout(spacing: 8) {
                    FlagChip(name: "security_barrier", isOn: $leak.barrier, tint: Theme.pass)
                    FlagChip(name: "LEAKPROOF", isOn: $leak.leakproof, tint: Theme.warn)
                }
            }
            grid
            FlowLayout(spacing: 8) {
                ValueChip(name: lang.t("rows in the attacker's notebook", "linhas no caderno do atacante"), value: "\(leak.noted.count)", tint: leak.spyFirst ? Theme.fail : Theme.secondary)
                ValueChip(name: lang.t("rows returned", "linhas devolvidas"), value: "\(leak.returned)", tint: Theme.pass)
            }
            FigureNote(note, reserving: Self.notes(lang), lines: .center).frame(maxWidth: 560 * k)
        }
        .animation(.snappy(duration: 0.3), value: leak)
    }

    private var grid: some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 2) {
            GridRow {
                head("funcionarios", Theme.secondary)
                if leak.spyFirst { head("1. espia()", Theme.fail); head(lang.t("2. the view", "2. a view"), TokenPalette.identifier) } else { head(lang.t("1. the view", "1. a view"), TokenPalette.identifier); head("2. espia()", Theme.fail) }
            }
            ForEach(BarrierLeak.employees, id: \.self) { employee in
                GridRow {
                    cell(employee.name, Theme.secondary, on: false, alignment: .leading)
                    if leak.spyFirst { spy(employee); view(employee) } else { view(employee); spy(employee) }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: 470 * k)
    }

    private func head(_ text: String, _ tint: Color) -> some View {
        Text(verbatim: text).font(.system(size: max(11.5 * k, Theme.minimumSize), weight: .semibold, design: .monospaced)).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.9)
            .frame(maxWidth: .infinity).padding(.bottom, 3)
    }
    private func view(_ employee: BarrierLeak.Employee) -> some View {
        cell(employee.visible ? "Tecnologia ✓" : "\(employee.department) ✗", employee.visible ? TokenPalette.identifier : Theme.tertiary, on: employee.visible)
    }
    private func spy(_ employee: BarrierLeak.Employee) -> some View {
        let seen = leak.spyFirst || employee.visible
        return cell(seen ? lang.t("sees ", "vê ") + Numbers.integer(employee.salary, language: lang) : "–", seen ? Theme.fail : Theme.tertiary, on: seen && !employee.visible)
    }
    private func cell(_ text: String, _ tint: Color, on: Bool, alignment: Alignment = .center) -> some View {
        Text(verbatim: text).font(.system(size: max(11 * k, Theme.minimumSize), weight: on ? .semibold : .regular)).monospacedDigit().foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.9)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, alignment: alignment).frame(height: 16 * k)
            .background(tint.opacity(on ? 0.16 : 0), in: RoundedRectangle(cornerRadius: 3, style: .continuous))
    }

    private var note: String {
        let all = Self.notes(lang)
        return leak.spyFirst ? (leak.barrier ? all[1] : all[0]) : leak.barrier ? all[2] : all[3]
    }
    private static func notes(_ lang: AppLanguage) -> [String] {
        [lang.t("The planner puts the cheapest filter in front, and the function declared itself almost free. It sees the **20 salaries** before the view hides 9. The result shows nothing strange.",
                "O planner põe o filtro mais barato na frente, e a função se declarou quase de graça. Ela vê os **20 salários** antes de a view esconder 9. O resultado não mostra nada de estranho."),
         lang.t("With `LEAKPROOF`, the function promised not to reveal anything, and the barrier believes it. That's why only a superuser can write that word.",
                "Com `LEAKPROOF`, a função prometeu não revelar nada, e a barreira acredita. Por isso só um superusuário pode escrever essa palavra."),
         lang.t("With the barrier, the view's filter **always** comes first, whatever the cost. The function only sees the 11 rows the reader could already see.",
                "Com a barreira, o filtro da view vem **sempre** primeiro, seja qual for o custo. A função só vê as 11 linhas que o leitor já podia ver."),
         lang.t("Nothing leaked this time, only because the function is expensive. Whoever writes the function picks the cost, so this doesn't protect anything.",
                "Desta vez nada vazou, e só porque a função é cara. Quem escreve a função escolhe o custo, então isso não protege nada.")]
    }
}
