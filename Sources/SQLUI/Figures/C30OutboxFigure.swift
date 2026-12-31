import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The order in the database and the event in the queue, with the process crashing between two steps.
struct OutboxFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var run = OutboxRun(.writeFirst, done: 2)

    private var k: CGFloat { scale.figureScale }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("The order of the writes", "A ordem das escritas"), selection: Binding { run.order } set: { run = OutboxRun($0, done: $0 == .outbox ? 5 : 2) }, options: [
                (.writeFirst, lang.t("write, then publish", "gravar, depois publicar")), (.publishFirst, lang.t("publish, then write", "publicar, depois gravar")), (.outbox, "outbox"),
            ])
            StopSlider(name: lang.t("the process dies", "o processo morre"), value: run.crashes ? run.done == 0 ? lang.t("before the first step", "antes do primeiro passo") : lang.t("after step \(run.done)", "depois do passo \(run.done)") : lang.t("never", "nunca"),
                       stop: $run.done, count: run.acts.count + 1)
                .id(run.order)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 28) { listing; results(vertical: true) }
                VStack(spacing: 14) { listing; results(vertical: false) }
            }
            FigureNote(note, reserving: [Self.repeated(lang), Self.lost(lang), Self.waiting(lang)], lines: .center).frame(maxWidth: 560 * k)
        }
        .animation(.snappy(duration: 0.3), value: run)
    }

    private var listing: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(run.acts.enumerated()), id: \.offset) { i, act in
                if run.order == .outbox, i == 0 || i == 3 {
                    Text(i == 0 ? lang.t("the application", "a aplicação") : lang.t("the consumer", "o consumidor"))
                        .font(.system(size: max(11 * k, Theme.minimumSize), weight: .semibold)).foregroundStyle(Theme.secondary)
                        .padding(.top, i == 0 ? 0 : 8).padding(.bottom, 2)
                }
                cut(at: i)
                HStack(spacing: 8) {
                    Text(verbatim: "\(i + 1)").foregroundStyle(Theme.tertiary)
                    Text(verbatim: text(act)).foregroundStyle(i < run.done ? Theme.text : Theme.tertiary).strikethrough(i >= run.done, color: Theme.tertiary)
                }
                .font(.system(size: max(12 * k, 11), design: .monospaced))
                .frame(height: 22 * k)
            }
            cut(at: run.acts.count)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }

    /// The crash's place reserves the height in every position, so the list doesn't jump.
    @ViewBuilder private func cut(at i: Int) -> some View {
        Rectangle().fill(i == run.done && run.crashes ? Theme.fail : .clear).frame(width: 230 * k, height: 2)
            .overlay(alignment: .trailing) {
                if i == run.done, run.crashes {
                    Image(systemName: "bolt.fill").font(.system(size: max(11 * k, Theme.minimumSize))).foregroundStyle(Theme.fail).offset(x: 14 * k)
                }
            }
            .padding(.vertical, 1.5)
    }

    private func text(_ act: OutboxRun.Act) -> String {
        switch act {
        case .insert: "BEGIN; INSERT orders"
        case .insertEvent: "INSERT outbox"
        case .commit: "COMMIT"
        case .publish: lang.t("publish to the queue", "publica na fila")
        case .pick: "SELECT … SKIP LOCKED"
        case .mark: lang.t("sets processed_at; COMMIT", "marca processed_at; COMMIT")
        }
    }

    private func results(vertical: Bool) -> some View {
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            light(run.hasOrder ? lang.t("order in the database", "pedido no banco") : lang.t("orders in the database", "pedidos no banco"), run.hasOrder ? 1 : 0, tint: run.hasOrder == (run.events > 0) ? Theme.pass : Theme.fail)
            light(run.events == 1 ? lang.t("event in the queue", "evento na fila") : lang.t("events in the queue", "eventos na fila"), run.events, tint: run.events == 2 ? Theme.warn : run.hasOrder == (run.events > 0) ? Theme.pass : Theme.fail)
        }
    }

    private func light(_ name: String, _ count: Int, tint: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return VStack(spacing: 2) {
            Text(verbatim: "\(count)").font(.system(size: 20 * k, weight: .bold, design: .monospaced)).foregroundStyle(tint).contentTransition(.numericText())
            Text(name).font(.system(size: max(11 * k, Theme.minimumSize))).foregroundStyle(Theme.secondary)
        }
        .frame(width: 150 * k, height: 58 * k)
        .background(tint.opacity(0.1), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.6)))
        .accessibilityElement(children: .combine)
    }

    private var note: String {
        if !run.crashes { return lang.t("Without a crash the three orders give the same result. That's why the defect only shows up in production.", "Sem queda, as três ordens dão o mesmo resultado. É por isso que o defeito só aparece em produção.") }
        if run.order == .outbox, run.hasOrder { return run.events == 2 ? Self.repeated(lang) : Self.waiting(lang) }
        if run.hasOrder { return Self.lost(lang) }
        if run.events > 0 { return lang.t("**Phantom event**: whoever listens to the queue ships an order that doesn't exist. The message can't be taken back.", "**Evento fantasma**: quem ouve a fila despacha um pedido que não existe. A mensagem não tem volta.") }
        return lang.t("Without a `COMMIT` nothing remains, on either side. The two systems agree, and whoever called can repeat.", "Sem `COMMIT` não sobra nada, em nenhum dos lados. Os dois sistemas concordam, e quem chamou pode repetir.")
    }
    private static func lost(_ lang: AppLanguage) -> String {
        lang.t("**Lost event**: the order exists and nobody downstream will know. There is no trace that the publication was missing.", "**Evento perdido**: o pedido existe, e ninguém dali em diante vai saber. Não sobra nenhum rastro de que faltou publicar.")
    }
    private static func waiting(_ lang: AppLanguage) -> String {
        lang.t("The event is in the table, without `processed_at`. The dead consumer's lock is released, another one picks the row and publishes it.", "O evento está na tabela, sem `processed_at`. A trava do consumidor morto se solta, outro pega a linha e publica.")
    }
    private static func repeated(_ lang: AppLanguage) -> String {
        lang.t("The worst cut of the outbox: it published and died before marking. Another consumer publishes **again**, and whoever receives it discards it by the event's `id`.", "O pior corte do outbox: publicou e morreu antes de marcar. Outro consumidor publica **de novo**, e quem recebe descarta pelo `id` do evento.")
    }
}
