import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Duas views empilhadas como duas peneiras, e a linha que um `UPDATE` quer deixar na tabela.
struct CheckLadderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var top = CheckLadder.Option.local
    @State private var bottom = CheckLadder.Option.none
    @State private var price = 50
    @State private var stock = 5

    var body: some View {
        let ladder = CheckLadder(top: top, bottom: bottom, price: price, stock: stock)
        VStack(spacing: 12) {
            FlowLayout(spacing: 14) {
                NamedPicker(label: "price", selection: $price, options: [(50, "50"), (150, "150")])
                NamedPicker(label: "stock", selection: $stock, options: [(0, "0"), (5, "5")])
            }
            LiveSQL("UPDATE v_expensive_with_stock\nSET price = \(price), stock = \(stock) WHERE id = 1", reserving: ["UPDATE v_expensive_with_stock\nSET price = 150, stock = 5 WHERE id = 1"])
            VStack(spacing: 6) {
                floor(.top, ladder, $top)
                FigureArrow(symbol: "arrow.down")
                floor(.bottom, ladder, $bottom)
                FigureArrow(symbol: "arrow.down").opacity(ladder.written ? 1 : 0.25)
                verdict(ladder)
            }
            .frame(maxWidth: 520 * scale.figureScale)
            FigureNote(note(ladder), color: Theme.text, reserving: every, lines: .center).frame(maxWidth: 560)
        }
    }

    private func floor(_ floor: CheckLadder.Floor, _ ladder: CheckLadder, _ option: Binding<CheckLadder.Option>) -> some View {
        let fits = ladder.fits(floor), checks = ladder.checks(floor), stops = ladder.refusedBy == floor
        let tint = stops ? Theme.fail : checks ? Theme.pass : Theme.tertiary
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 8) {
            FlowLayout(spacing: 10) {
                FigureTitle(floor == .top ? "v_expensive_with_stock" : "v_expensive", mono: true)
                FigureSQL(floor == .top ? "WHERE stock > 0" : "WHERE price > 100", size: 12)
            }
            FigurePicker(label: "CHECK OPTION", selection: option, options: [(.none, lang.t("no option", "sem opção")), (.local, "LOCAL"), (.cascaded, "CASCADED")])
            HStack(spacing: 6) {
                Image(systemName: stops ? "xmark.octagon.fill" : checks ? "checkmark.circle.fill" : "eye.slash").foregroundStyle(tint).accessibilityHidden(true)
                FigureNote(!checks ? (fits ? lang.t("doesn't check (it would pass)", "não confere (passaria)") : lang.t("doesn't check, and the row **doesn't fit**", "não confere, e a linha **não cabe**"))
                    : stops ? lang.t("checks, and refuses", "confere, e recusa")
                    : fits ? (option.wrappedValue == .none ? lang.t("checks, because of the `CASCADED` above", "confere, por causa do `CASCADED` de cima") : lang.t("checks, and it passes", "confere, e passa")) : lang.t("would refuse too", "também recusaria"),
                    color: Theme.text)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.08), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.6), style: StrokeStyle(lineWidth: 1.2, dash: checks ? [] : [4, 3])))
        .accessibilityElement(children: .contain)
    }

    private func verdict(_ ladder: CheckLadder) -> some View {
        HStack(spacing: 8) {
            RowChip(text: "products", tint: TokenPalette.type, look: ladder.written ? .lit : .faded)
            FigureNote(ladder.written ? (ladder.visible ? lang.t("written, and the view shows it", "gravada, e a view a mostra") : lang.t("written, and **gone from the view**", "gravada, e **sumiu da view**"))
                : lang.t("nothing written: `44000`", "nada gravado: `44000`"), color: ladder.written ? Theme.text : Theme.fail)
        }
        .accessibilityElement(children: .combine)
    }

    private var every: [String] {
        CheckLadder.Option.allCases.flatMap { a in CheckLadder.Option.allCases.flatMap { b in [50, 150].flatMap { p in [0, 5].map { note(CheckLadder(top: a, bottom: b, price: p, stock: $0)) } } } }
    }

    private func note(_ ladder: CheckLadder) -> String {
        if let by = ladder.refusedBy {
            let view = by == .top ? "v_expensive_with_stock" : "v_expensive"
            return lang.t("`new row violates check option for view \"\(view)\"`. The message names the floor that stopped it.", "`new row violates check option for view \"\(view)\"`. A mensagem cita o andar que barrou.")
        }
        if !ladder.visible {
            return ladder.top == .local && !ladder.fits(.bottom) ? lang.t("`LOCAL` looked only at its own floor, and the one below had no option of its own. The row went in and no longer appears here.", "`LOCAL` olhou só o próprio andar, e o de baixo não tinha opção nenhuma. A linha entrou e não aparece mais aqui.")
                : lang.t("Nobody who should have checked was checking. The row went in and no longer appears here.", "Quem devia conferir não estava conferindo. A linha entrou e não aparece mais aqui.")
        }
        return lang.t("This row fits both floors: with or without the option, it goes in. Change the price or the stock.", "Esta linha cabe nos dois andares: com ou sem a opção, ela entra. Mude o preço ou o estoque.")
    }
}
