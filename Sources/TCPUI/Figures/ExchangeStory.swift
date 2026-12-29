import LearnCore
import SwiftUI
import TCPCore

extension WireScript {
    /// A conversa entre ana e web, um acontecimento por linha, na ordem em que o modelo os registrou.
    init(_ exchange: Exchange, windows: Bool = false, lang: AppLanguage) {
        self.init(lanes: ["ana", "web"])
        trips = exchange.packets.map { packet in
            guard packet.outbound else {
                return Trip(from: 1, to: 0, label: packet.opening ? "SYN+ACK" : "ack \(packet.ack)",
                            detail: windows ? lang.t("window \(lang.number(packet.window))", "janela \(lang.number(packet.window))") : nil,
                            tint: SegmentPalette.color(packet.opening ? .syn : .ack), lost: packet.lost)
            }
            let bytes = packet.length == 1 ? "byte \(packet.seq)" : "\(packet.seq)–\(packet.last)"
            return Trip(from: 0, to: 1, label: bytes, detail: packet.fin ? "+ FIN" : nil,
                        tint: packet.retransmit ? SegmentPalette.retransmit : SegmentPalette.color(.data), lost: packet.lost)
        }
        entries = exchange.moments.map { moment in
            switch moment.happening {
            case .departs(let id): Entry(time: moment.time, item: .departs(id))
            case .arrives(let id): Entry(time: moment.time, item: .arrives(id))
            case .reads(let count): Entry(time: moment.time, item: .happens(lane: 1, lang.t("reads \(count)", "lê \(count)")))
            }
        }
        // O temporizador que venceu: do último zero dele até a retransmissão.
        for (index, moment) in exchange.moments.enumerated() {
            guard case .departs(let id) = moment.happening, exchange.packets[id].retransmit, index > 0,
                  exchange.moments[index - 1].deadline == moment.time else { continue }
            let from = exchange.moments[..<index].lastIndex { $0.deadline != moment.time }.map { $0 + 1 } ?? 0
            waits.append(Wait(lane: 0, from: from, to: index, label: "RTO " + Numbers.ms(exchange.moments[index - 1].rto, language: lang)))
        }
    }
}

/// O que cada passo de uma conversa muda, em palavras.
struct ExchangeStory {
    let exchange: Exchange
    let beats: [Int]
    let lang: AppLanguage

    init(_ exchange: Exchange, beats: [Int], lang: AppLanguage) {
        self.exchange = exchange
        self.beats = beats
        self.lang = lang
    }

    var notes: [String] {
        beats.indices.map { step in
            note(exchange.moments[(step == 0 ? 0 : beats[step - 1] + 1)...beats[step]], before: step == 0 ? nil : exchange.moments[beats[step - 1]])
        }
    }

    private func number(_ n: Int) -> String { Numbers.integer(n, language: lang) }

    private func note(_ moments: ArraySlice<Exchange.Moment>, before: Exchange.Moment?) -> String {
        guard let first = moments.first, let last = moments.last else { return "" }
        let sent = moments.compactMap { moment -> Exchange.Packet? in
            guard case .departs(let id) = moment.happening, exchange.packets[id].outbound else { return nil }
            return exchange.packets[id]
        }
        switch first.happening {
        case .reads(let count): return reads(count, last, answered: moments.count > 1)
        case .departs(let id):
            let packet = exchange.packets[id]
            if packet.opening {
                return lang.t("web's SYN+ACK announces a window of **\(number(packet.window))** bytes.", "O SYN+ACK de web anuncia uma janela de **\(number(packet.window))** bytes.")
            }
            if packet.retransmit { return expires(packet, before: before) }
            return departs(sent, last)
        case .arrives(let id):
            return exchange.packets[id].outbound ? reachesWeb(moments, last) : ack(exchange.packets[id], sent, last, before: before)
        }
    }

    private func departs(_ sent: [Exchange.Packet], _ last: Exchange.Moment) -> String {
        let flying = lang.many(last.next - last.acked, "byte", "bytes", "byte", "bytes")
        if last.next >= last.acked + last.window {
            if sent.count == 1, last.acked > 1, let only = sent.first {
                return lang.t("ana sends **\(only.seq)**, and the window is full again: \(flying) in flight.",
                              "ana manda o **\(only.seq)**, e a janela está cheia de novo: \(flying) em voo.")
            }
            return lang.t("ana sends until the window is full: **\(flying)** in flight. Nothing else may leave before an ack.",
                          "ana manda até a janela encher: **\(flying)** em voo. Nada mais pode sair antes de um ack.")
        }
        return sent.count == 1
            ? lang.t("ana sends one segment. **\(flying)** in flight.", "ana manda um segmento. **\(flying)** em voo.")
            : lang.t("ana sends \(sent.count) segments. **\(flying)** in flight, all in the outstanding list.", "ana manda \(sent.count) segmentos. **\(flying)** em voo, todos na lista.")
    }

    private func reachesWeb(_ moments: ArraySlice<Exchange.Moment>, _ last: Exchange.Moment) -> String {
        guard exchange.setup.reader == .instant else {
            let free = exchange.setup.capacity - (last.pushed - last.popped)
            if let hole = last.pending.first {
                return lang.t("Byte **\(last.pushed + 1)** is missing: web had dropped the probe. It keeps what starts at \(hole.lowerBound) and repeats ack \(last.pushed + 1). Only the RTO fills the hole.",
                              "Falta o byte **\(last.pushed + 1)**: web tinha descartado a sonda. Ela guarda o que começa no \(hole.lowerBound) e repete o ack \(last.pushed + 1). Só o RTO tapa o buraco.")
            }
            if case .arrives(let id) = moments.first!.happening, exchange.packets[id].seq > last.pushed {
                return lang.t("Byte \(exchange.packets[id].seq) finds the queue full. web drops it and acknowledges only what it already had, with window **0**.",
                              "O byte \(exchange.packets[id].seq) encontra a fila cheia. web o descarta e confirma só o que já tinha, com janela **0**.")
            }
            return lang.t("The bytes enter web's queue. **\(number(free))** \(free == 1 ? "byte is" : "bytes are") left free, and the ack announces that number.",
                          "Os bytes entram na fila de web. \(free == 1 ? "Sobra **1** livre" : "Sobram **\(number(free))** livres"), e é esse número que o ack anuncia.")
        }
        guard let hole = last.pending.first else {
            return lang.t("web has everything up to byte \(last.pushed) and acknowledges it. ana does not know that yet.",
                          "web tem tudo até o byte \(last.pushed) e confirma. ana ainda não sabe disso.")
        }
        return lang.t("web is missing byte **\(last.pushed + 1)**. It keeps what arrived from \(hole.lowerBound) on, and each arrival repeats **ack \(last.pushed + 1)**.",
                      "Falta a web o byte **\(last.pushed + 1)**. Ela guarda o que chegou de \(hole.lowerBound) em diante, e cada chegada repete o **ack \(last.pushed + 1)**.")
    }

    private func ack(_ packet: Exchange.Packet, _ sent: [Exchange.Packet], _ last: Exchange.Moment, before: Exchange.Moment?) -> String {
        if packet.opening { return departs(sent, last) }
        let resent = sent.filter(\.retransmit), fresh = sent.filter { !$0.retransmit }
        if packet.repeated, exchange.setup.reader == .instant {
            let count = last.repeats
            if let hole = resent.first, count == 3 {
                return lang.t("The **third** duplicate ack \(packet.ack). Something is arriving after the hole, so ana resends \(hole.seq) at once, without the timer.",
                              "O **terceiro** ack \(packet.ack) repetido. Alguma coisa está chegando depois do buraco, então ana reenvia o \(hole.seq) na hora, sem o temporizador.")
            }
            if let hole = resent.first {
                return lang.t("This ack also lists the blocks web already has. Three segments arrived above \(hole.seq), so \(hole.seq) is lost too, and it leaves **now**.",
                              "Este ack também lista os blocos que web já tem. Três segmentos chegaram acima do \(hole.seq), então ele também se perdeu, e sai **agora**.")
            }
            if exchange.setup.recovery != .timeout, count > 3 {
                return lang.t("Ack \(packet.ack) again: duplicate number **\(count)**. The resend has already left, so this one changes nothing.",
                              "O ack \(packet.ack) de novo: repetido número **\(count)**. O reenvio já saiu, e este não muda nada.")
            }
            return exchange.setup.recovery == .timeout
                ? lang.t("Ack \(packet.ack) again. It acknowledges nothing new: the list stays as it is and the timer keeps running.",
                         "O ack \(packet.ack) de novo. Ele não confirma nada novo: a lista fica como está e o temporizador continua.")
                : lang.t("Ack \(packet.ack) again: duplicate number **\(count)**. One or two may be just reordering.", "O ack \(packet.ack) de novo: repetido número **\(count)**. Um ou dois podem ser só troca de ordem.")
        }
        if last.outstanding.isEmpty, last.next > exchange.setup.bytes {
            return lang.t("Ack \(packet.ack) covers the last byte. The list is empty, the timer stops, and it is over at **\(Numbers.ms(last.time, language: lang))**.",
                          "O ack \(packet.ack) cobre o último byte. A lista fica vazia, o temporizador para, e acabou em **\(Numbers.ms(last.time, language: lang))**.")
        }
        if let hole = resent.first {
            return lang.t("Ack \(packet.ack) stops short of everything that was in flight: there is **another hole**, at \(hole.seq), and ana resends it.",
                          "O ack \(packet.ack) não cobre tudo o que estava em voo: há **outro buraco**, no \(hole.seq), e ana o reenvia.")
        }
        if let probe = fresh.first(where: \.probe), packet.window == 0 {
            return lang.t("Window zero. ana does not go quiet: it sends **byte \(probe.seq)** as a probe, to force an answer.",
                          "Janela zero. ana não se cala: manda o **byte \(probe.seq)** como sonda, para obrigar uma resposta.")
        }
        if packet.window == 0 {
            return lang.t("Window **zero**: ana has \(lang.many(max(exchange.setup.bytes - last.next + 1, 0), "byte", "bytes", "byte", "bytes")) left and may send nothing.",
                          "Janela **zero**: ana ainda tem \(lang.many(max(exchange.setup.bytes - last.next + 1, 0), "byte", "bytes", "byte", "bytes")) e não pode mandar nada.")
        }
        if let first = fresh.first {
            return packet.update
                ? lang.t("web announced on its own that \(lang.many(packet.window, "byte is", "bytes are", "byte", "bytes")) free. ana sends from \(first.seq) on.", "web avisou por conta própria que há \(lang.many(packet.window, "byte", "bytes", "byte livre", "bytes livres")). ana manda do \(first.seq) em diante.")
                : lang.t("Ack \(packet.ack) takes the front out of the window. The window moves, and byte \(first.seq) onward may leave.", "O ack \(packet.ack) tira o começo da janela. Ela anda, e do byte \(first.seq) em diante já pode sair.")
        }
        if sent.isEmpty, last.next < last.acked + last.window, last.next <= exchange.setup.bytes, before?.acked != last.acked {
            return lang.t("Ack \(packet.ack) confirms the front. The window moves, and the block at **\(last.next)** may leave.",
                          "O ack \(packet.ack) confirma o começo. A janela anda, e o bloco **\(last.next)** já pode sair.")
        }
        if let deadline = last.deadline, before?.acked != last.acked {
            return lang.t("Ack \(packet.ack) takes what it covers off the list, and the timer starts again: it now expires at \(Numbers.ms(deadline, language: lang)).",
                          "O ack \(packet.ack) tira da lista o que ele cobre, e o temporizador recomeça: agora vence em \(Numbers.ms(deadline, language: lang)).")
        }
        return lang.t("Ack \(packet.ack), window \(number(packet.window)).", "Ack \(packet.ack), janela \(number(packet.window)).")
    }

    private func expires(_ packet: Exchange.Packet, before: Exchange.Moment?) -> String {
        let rto = Numbers.ms(before?.rto ?? exchange.setup.rto, language: lang)
        if packet.probe {
            return lang.t("\(rto) without an ack for the probe. The timer expires and the **same byte** goes again.", "\(rto) sem ack da sonda. O temporizador vence e o **mesmo byte** vai de novo.")
        }
        return lang.t("\(rto) without news of the oldest one. The timer expires, and only segment **\(packet.seq)** goes again.",
                      "\(rto) sem notícia do mais antigo. O temporizador vence, e só o segmento **\(packet.seq)** sai de novo.")
    }

    private func reads(_ count: Int, _ last: Exchange.Moment, answered: Bool) -> String {
        let read = lang.many(count, "byte", "bytes", "byte", "bytes")
        let room = exchange.setup.capacity - (last.pushed - last.popped)
        let free = number(room), livres = "\(free) \(room == 1 ? "livre" : "livres")"
        if last.popped == exchange.setup.bytes {
            return lang.t("The app reads the last \(count == 1 ? "byte" : read). All \(number(last.popped)) were delivered.", "A aplicação lê \(count == 1 ? "o último byte" : "os últimos \(read)"). Os \(number(last.popped)) foram entregues.")
        }
        if answered {
            return lang.t("The app reads \(read) and web **announces** it: \(free) free.", "A aplicação lê \(read) e web **avisa**: \(livres).")
        }
        guard last.next > last.acked || last.next <= exchange.setup.bytes, last.window == 0 else {
            return lang.t("The app reads \(read). Now \(free) \(room == 1 ? "is" : "are") free.", "A aplicação lê \(read). Agora há \(livres).")
        }
        return lang.t("The app reads \(read). \(free) \(room == 1 ? "is" : "are") free, and web **says nothing**: ana still believes the window is 0.",
                      "A aplicação lê \(read). Há \(livres), e web **não avisa**: ana ainda acha que a janela é 0.")
    }
}
