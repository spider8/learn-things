import LearnCore
import LearnUI
import SwiftUI
import TCPCore

enum DriverFigures: String, FigureGroup {
    case ring = "descriptor-ring"
    case race = "interrupt-race"

    var body: some View {
        switch self {
        case .ring: DescriptorRingFigure()
        case .race: InterruptRaceFigure()
        }
    }
}

/// Who owns a slot, in the chapter and in the full path.
enum RingInk {
    static let card = TokenPalette.number
    static let done = TokenPalette.type
}

private struct DescriptorRingFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var ring = RingModel()

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach(0..<4, id: \.self) { slot($0) }
            }
            .animation(still ? nil : .smooth(duration: 0.25), value: ring)
            FigureLegend(entries: [
                .init(lang.t("free", "livre"), Theme.tertiary, hollow: true),
                .init(lang.t("belongs to the card", "é da placa"), RingInk.card),
                .init(lang.t("returned by the card", "devolvida pela placa"), RingInk.done),
            ])
            FlowLayout(spacing: 8) {
                move(lang.t("Driver: post", "Driver: entregar"), .post)
                move(lang.t("Card: send", "Placa: enviar"), .transmit)
                move(lang.t("Driver: take back", "Driver: recolher"), .reclaim)
                Button(lang.t("Start over", "Recomeçar")) { ring = RingModel() }.disabled(ring == RingModel())
            }
            .figureControls()
            FigureNote(text(ring.outcome), color: Theme.text, reserving: [text(.full), text(.stillWithCard), text(.start)], lines: .center)
                .frame(maxWidth: 520)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    private func move(_ title: String, _ move: RingModel.Move) -> some View {
        Button(title) { ring.make(move) }
    }

    private func slot(_ i: Int) -> some View {
        let (tint, frame): (Color?, Int?) = switch ring.slots[i] {
        case .empty: (nil, nil)
        case .card(let frame): (RingInk.card, frame)
        case .done(let frame): (RingInk.done, frame)
        }
        return VStack(spacing: 4) {
            Text(lang.t("slot \(i)", "vaga \(i)")).font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
            Text(frame.map { lang.t("frame \($0)", "quadro \($0)") } ?? " ")
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.3, weight: .semibold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity)
                .frame(height: 46 * scale.figureScale)
                .background { Swatch(tint: tint ?? Theme.tertiary, hollow: tint == nil, radius: Theme.rowRadius) }
            VStack(spacing: 1) {
                pointer(lang.t("post here", "entrega aqui"), ring.next == i)
                pointer(lang.t("take back here", "recolhe aqui"), ring.oldest == i)
            }
        }
        .frame(maxWidth: 104 * scale.figureScale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("slot \(i)", "vaga \(i)") + ", " + state(ring.slots[i]))
    }

    private func pointer(_ text: String, _ here: Bool) -> some View {
        Text(text)
            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.3, weight: .medium))
            .foregroundStyle(Theme.text)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .opacity(here ? 1 : 0)
    }

    private func state(_ slot: RingModel.Slot) -> String {
        switch slot {
        case .empty: lang.t("free", "livre")
        case .card(let n): lang.t("frame \(n), belongs to the card", "quadro \(n), é da placa")
        case .done(let n): lang.t("frame \(n), returned by the card", "quadro \(n), devolvido pela placa")
        }
    }

    private func text(_ outcome: RingModel.Outcome) -> String {
        switch outcome {
        case .start: lang.t("The four slots are free and belong to the driver. Post a frame.", "As quatro vagas estão livres e são do driver. Entregue um quadro.")
        case .posted(let frame, let slot): lang.t("Frame \(frame) is in slot \(slot), and the slot belongs to the card. The driver rang the doorbell.",
                                                  "O quadro \(frame) está na vaga \(slot), e a vaga é da placa. O driver tocou a campainha.")
        case .full: lang.t("There is no room: the next slot was not taken back yet. The driver refuses the frame and stops the queue above.",
                           "Não há lugar: a próxima vaga ainda não foi recolhida. O driver recusa o quadro e para a fila de cima.")
        case .sent(let frame, let slot): lang.t("The card put frame \(frame) on the cable and gave slot \(slot) back. The driver does not know it yet.",
                                                "A placa pôs o quadro \(frame) no cabo e devolveu a vaga \(slot). O driver ainda não sabe.")
        case .idle: lang.t("The card looks at the next slot, sees that it is not its own, and waits for the doorbell.",
                           "A placa olha a próxima vaga, vê que não é sua, e espera a campainha.")
        case .reclaimed(let frame, let slot): lang.t("The driver took back the buffer of frame \(frame). Slot \(slot) is free again.",
                                                     "O driver recolheu o buffer do quadro \(frame). A vaga \(slot) está livre de novo.")
        case .stillWithCard: lang.t("The oldest slot still belongs to the card, which may be reading it. The driver leaves it alone.",
                                    "A vaga mais antiga ainda é da placa, que pode estar lendo dela. O driver não mexe.")
        case .nothingPosted: lang.t("There is nothing to take back: no slot was posted.", "Não há o que recolher: nenhuma vaga foi entregue.")
        }
    }
}

private struct InterruptRaceFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var order = InterruptRace.Order.lookFirst
    @State private var arrival = InterruptRace.Arrival.between

    var body: some View {
        let race = InterruptRace(order, arrival)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Order", "Ordem"), selection: $order, options: [
                (.lookFirst, lang.t("Look, then turn on", "Olhar e depois ligar")), (.enableFirst, lang.t("Turn on, then look", "Ligar e depois olhar")),
            ])
            FigurePicker(label: lang.t("The frame arrives", "O quadro chega"), selection: $arrival, options: [
                (.before, lang.t("Arrives before", "Chega antes")), (.between, lang.t("In between", "No meio")), (.after, lang.t("After", "Depois")),
            ])
            VStack(alignment: .leading, spacing: 8) {
                ForEach(race.acts.indices, id: \.self) { row(race.acts[$0], number: $0 + 1) }
                if race.acts.count < 3 {
                    ForEach(race.acts.count..<3, id: \.self) { _ in row(.enable, number: 3).hidden().accessibilityHidden(true) }
                }
            }
            .frame(maxWidth: 440 * scale.figureScale, alignment: .leading)
            FigureNote(verdict(race), color: race.noticed ? Theme.pass : Theme.fail,
                       reserving: [verdict(InterruptRace(.lookFirst, .between)), verdict(InterruptRace(.enableFirst, .between))], lines: .center)
                .frame(maxWidth: 520)
        }
    }

    private func row(_ act: InterruptRace.Act, number: Int) -> some View {
        let (symbol, tint, text): (String, Color, String) = switch act {
        case .look(true): ("eye", TokenPalette.type, lang.t("The driver looks at the ring and finds the frame. It asks for another turn.", "O driver olha o anel e acha o quadro. Pede outro turno."))
        case .look(false): ("eye", Theme.secondary, lang.t("The driver looks at the ring: empty.", "O driver olha o anel: vazio."))
        case .enable: ("bell", TokenPalette.type, lang.t("The driver turns the interrupt on.", "O driver liga a interrupção."))
        case .arrive(true): ("arrow.down.to.line", TokenPalette.number, lang.t("The frame arrives, and the card interrupts.", "O quadro chega, e a placa interrompe."))
        case .arrive(false): ("arrow.down.to.line", TokenPalette.number, lang.t("The frame arrives. The interrupt is off, so no bell rings.", "O quadro chega. A interrupção está desligada, e nada toca."))
        }
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            StageNumber(number: number).accessibilityHidden(true)
            Image(systemName: symbol)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 20 * scale.figureScale)
                .accessibilityHidden(true)
            FigureNote(text, color: Theme.text)
        }
    }

    private func verdict(_ race: InterruptRace) -> String {
        race.noticed
            ? lang.t("Someone notices the frame, and it is delivered right away.", "Alguém nota o quadro, e ele é entregue na hora.")
            : lang.t("Nobody notices. The frame stays in the ring until another one arrives.", "Ninguém nota. O quadro fica no anel até outro chegar.")
    }
}
