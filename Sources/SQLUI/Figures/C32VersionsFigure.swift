import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// A customer's versions on a ruler of the year, and each order linked to the one in effect that day.
struct VersionsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var model = CustomerVersions()
    @State private var width: CGFloat = 600

    private var k: CGFloat { scale.figureScale }
    private let days = 273

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Dimension", "Dimensão"), selection: $model.kind, options: [(.overwrite, lang.t("type 1: overwrites", "tipo 1: sobrescreve")), (.versioned, lang.t("type 2: new version", "tipo 2: versão nova"))])
                FigurePicker(label: lang.t("Validity", "Validade"), selection: $model.defect, options: [(.none, lang.t("versions joined", "versões emendadas")), (.overlap, lang.t("overlapping", "sobrepostas")), (.gap, lang.t("with a gap", "com um buraco"))])
                    .disabled(model.kind == .overwrite).opacity(model.kind == .overwrite ? 0.4 : 1)
            }
            StopSlider(name: lang.t("moves to São Paulo on", "muda para São Paulo em"), value: date(model.move), stop: Binding { CustomerVersions.moves.firstIndex(of: model.move) ?? 0 } set: { model.move = CustomerVersions.moves[$0] }, count: CustomerVersions.moves.count)
            timeline
            FlowLayout(spacing: 8) {
                ValueChip(name: "MG", value: money(model.revenue("MG")), tint: TokenPalette.identifier)
                ValueChip(name: "SP", value: money(model.revenue("SP")), tint: TokenPalette.type)
                ValueChip(name: lang.t("sum", "soma"), value: money(sum), tint: sum == CustomerVersions.total ? Theme.pass : Theme.fail)
            }
            FigureNote(note, reserving: Self.notes(lang), lines: .center).frame(maxWidth: 560 * k)
        }
        .animation(.snappy(duration: 0.3), value: model)
    }

    private var sum: Int { model.revenue("MG") + model.revenue("SP") }
    private func money(_ cents: Int) -> String {
        (Double(cents) / 100).formatted(.number.precision(.fractionLength(2)).locale(Locale(identifier: lang.t("en_US", "pt_BR"))))
    }
    private func date(_ day: Int) -> String {
        var month = 0, rest = day
        let lengths = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        while rest >= lengths[month] { rest -= lengths[month]; month += 1 }
        let names = lang.t("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec", "jan fev mar abr mai jun jul ago set out nov dez").split(separator: " ")
        return lang.t("\(names[month]) \(rest + 1)", "\(rest + 1) \(names[month])")
    }

    private func x(_ day: Int) -> CGFloat { CGFloat(day) / CGFloat(days) * width }

    private var timeline: some View {
        let bar = 26 * k, gap = 6 * k, dots = 2 * bar + gap + 62 * k, bottom = dots + 16 * k
        return ZStack(alignment: .topLeading) {
            if model.kind == .overwrite {
                version("São Paulo, SP", TokenPalette.type, 0, days, y: 0, height: bar)
            } else {
                version("Belo Horizonte, MG", TokenPalette.identifier, 0, model.firstEnds + 1, y: 0, height: bar)
                version("São Paulo, SP", TokenPalette.type, model.secondStarts, days, y: bar + gap, height: bar)
            }
            ForEach(CustomerVersions.orders, id: \.id) { order in
                let states = model.states(of: order), point = CGPoint(x: x(order.day), y: dots)
                ForEach(states, id: \.self) { state in
                    let up = state == "MG" || model.kind == .overwrite ? bar : 2 * bar + gap
                    Tie(from: point, to: CGPoint(x: point.x + (states.count == 2 ? (state == "MG" ? -3 : 3) : 0), y: up))
                        .stroke(state == "MG" ? TokenPalette.identifier : TokenPalette.type, lineWidth: 2)
                }
                Circle().fill(states.count == 1 ? Theme.text : states.isEmpty ? Theme.fail : Theme.warn).frame(width: 10 * k, height: 10 * k).position(point)
                    .accessibilityLabel(lang.t("order \(order.id), \(date(order.day))", "pedido \(order.id), \(date(order.day))"))
                    .accessibilityValue(states.isEmpty ? lang.t("no version", "sem versão") : states.joined(separator: ", "))
            }
            ForEach([0, 59, 120, 181, 243], id: \.self) { day in
                Text(verbatim: String(date(day).filter(\.isLetter))).font(.system(size: max(10.5 * k, Theme.minimumSize))).foregroundStyle(Theme.secondary).fixedSize()
                    .position(x: x(day) + 12 * k, y: bottom + 4)
            }
        }
        .frame(maxWidth: 600)
        .frame(height: bottom + 14 * k)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func version(_ name: String, _ tint: Color, _ from: Int, _ to: Int, y: CGFloat, height: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        return shape.fill(tint.opacity(0.28)).overlay(shape.strokeBorder(tint.opacity(0.8)))
            .overlay {
                Text(verbatim: name).font(.system(size: max(11 * k, Theme.minimumSize), weight: .semibold)).lineLimit(1).minimumScaleFactor(0.9).padding(.horizontal, 3)
            }
            .framed(CGRect(x: x(from), y: y, width: x(to) - x(from), height: height))
    }

    private var note: String {
        let all = Self.notes(lang)
        if model.kind == .overwrite { return all[1] }
        switch model.defect {
        case .none: return all[0]
        case .overlap: return sum == CustomerVersions.total ? all[4] : all[2]
        case .gap: return sum == CustomerVersions.total ? all[4] : all[3]
        }
    }
    private static func notes(_ lang: AppLanguage) -> [String] {
        [lang.t("Each order is tied to the version that was valid **on its date**. The sales before the move still belong to MG, even with the customer living in São Paulo.",
                "Cada pedido fica ligado à versão que valia **na data dele**. As vendas de antes da mudança continuam de MG, mesmo com o cliente morando em São Paulo."),
         lang.t("There's only one row, and it says SP. The orders of March changed state without anyone selling anything: the past was rewritten.",
                "Só existe uma linha, e ela diz SP. Os pedidos de março mudaram de estado sem ninguém vender nada: o passado foi reescrito."),
         lang.t("On the days when the two are valid, the order matches **both**. It gets two threads, and its revenue counts twice.",
                "Nos dias em que as duas valem, o pedido casa com **as duas**. Ele ganha dois fios, e a receita conta em dobro."),
         lang.t("In the gap no version is valid. The red orders match nothing, and the `JOIN` drops them without an error.",
                "No buraco nenhuma versão vale. Os pedidos vermelhos não casam com nada, e o `JOIN` os descarta sem erro."),
         lang.t("The defect is there, but no order fell on those days. The sum comes out right by luck, and that's why the dimension needs its own test.",
                "O defeito está ali, mas nenhum pedido caiu nesses dias. A soma dá certo por sorte, e é por isso que a dimensão precisa de um teste próprio.")]
    }
}
