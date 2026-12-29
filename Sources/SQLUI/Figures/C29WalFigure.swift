import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Uma fita de WAL lida por dois servidores, e de quem é o disco que enche quando um deles para.
struct WalTapeFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var trouble = WalTape.Trouble.network
    @State private var slot = WalTape.Slot.unlimited
    @State private var hours = 8

    var body: some View {
        let tape = WalTape(trouble, slot: slot, hours: hours)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("What fails", "O que falha"), selection: $trouble, options: [
                    (.network, lang.t("the network goes down", "a rede cai")), (.replay, lang.t("the replay stops", "o replay para")),
                ])
                FigurePicker(label: lang.t("Slot", "Slot"), selection: $slot, options: [
                    (.none, lang.t("no slot", "sem slot")), (.unlimited, lang.t("slot", "com slot")),
                    (.limited, lang.t("slot with a 100 GB cap", "slot com teto de 100 GB")),
                ])
                FigurePicker(label: lang.t("For how long", "Por quanto tempo"), selection: $hours, options: [(4, lang.t("for 4 hours", "por 4 horas")), (8, lang.t("for 8 hours", "por 8 horas"))])
            }
            FigureSteps(notes: tape.frames.map(note), pace: .milliseconds(1800)) { step in
                VStack(spacing: 14) {
                    disks(tape.frames[step])
                    TapeStage(tape: tape, frame: tape.frames[step], cut: trouble == .network && (1...hours).contains(tape.frames[step].hour))
                    chips(tape.frames[step])
                }
            }
            .id("\(trouble) \(slot) \(hours)")
        }
    }

    private func disks(_ frame: WalTape.Frame) -> some View {
        HStack(alignment: .bottom, spacing: 12) {
            DiskGauge(name: lang.t("primary's disk", "disco do primário"), used: frame.primaryDisk, tint: TapeStage.primary)
            DiskGauge(name: lang.t("replica's disk", "disco da réplica"), used: frame.replicaDisk, tint: TapeStage.replica)
        }
        .frame(maxWidth: 520)
    }

    private func chips(_ frame: WalTape.Frame) -> some View {
        FlowLayout(spacing: 8) {
            ValueChip(name: lang.t("hour", "hora"), value: "\(frame.hour)", tint: Theme.text)
            ValueChip(name: lang.t("replica behind", "réplica atrasada"), value: "\(frame.behind) GB", tint: frame.behind > 0 ? Theme.warn : Theme.pass)
            if let status = frame.status {
                ValueChip(name: "wal_status", value: status.rawValue, tint: status == .lost ? Theme.fail : status == .extended ? Theme.warn : Theme.pass)
            }
        }
    }

    private func note(_ frame: WalTape.Frame) -> String {
        switch frame.event {
        case .normal:
            return lang.t("The primary writes 20 GB of WAL an hour, one mark on the tape. The replica receives and replays right away, so neither disk keeps more than the last stretch.",
                          "O primário escreve 20 GB de WAL por hora, um risco da fita. A réplica recebe e reaplica na hora, e nenhum dos dois discos guarda mais que o último trecho.")
        case .breaks:
            return trouble == .network
                ? lang.t("The network between the two goes down now. Whoever writes to the primary notices nothing.", "A rede entre os dois cai agora. Quem escreve no primário não percebe nada.")
                : lang.t("A long query on the replica needs rows that the WAL would remove, and with `max_standby_streaming_delay = -1` the replay waits for it.",
                         "Uma consulta longa na réplica precisa de linhas que o WAL apagaria, e com `max_standby_streaming_delay = -1` o replay espera por ela.")
        case .waits where trouble == .replay && slot == .none:
            return lang.t("The WAL keeps arriving and is safe on the replica's disk, and the primary recycles its own as always. The one piling up is **the replica**: \(frame.received - frame.replayed) GB received and not replayed.",
                          "O WAL continua chegando e está seguro no disco da réplica, e o primário recicla o dele como sempre. Quem acumula é **a réplica**: \(frame.received - frame.replayed) GB recebidos e não reaplicados.")
        case .waits where trouble == .replay:
            return lang.t("The WAL keeps arriving and is safe on the replica's disk, so the slot moves on and the primary lets go. The one piling up is **the replica**: \(frame.received - frame.replayed) GB received and not replayed.",
                          "O WAL continua chegando e está seguro no disco da réplica, então o slot anda e o primário solta. Quem acumula é **a réplica**: \(frame.received - frame.replayed) GB recebidos e não reaplicados.")
        case .waits where slot == .none:
            return lang.t("The primary doesn't know anyone is missing a piece, and goes on recycling. Its disk is fine.", "O primário não sabe que falta um pedaço a alguém, e segue reciclando. O disco dele vai bem.")
        case .waits where frame.status == .lost:
            return lang.t("The primary is safe and keeps working. The slot is still listed, and is no longer good for anything.", "O primário está salvo e continua trabalhando. O slot ainda aparece na lista, e não serve para mais nada.")
        case .waits:
            return lang.t("The slot marks where the replica stopped, and nothing after that point can be deleted. The one piling up is **the primary**: \(frame.primaryDisk) GB.",
                          "O slot marca onde a réplica parou, e nada depois desse ponto pode ser apagado. Quem acumula é **o primário**: \(frame.primaryDisk) GB.")
        case .recycled:
            return lang.t("The next checkpoint recycles WAL that the replica didn't receive. Nobody warned the primary: a stretch of the tape no longer exists anywhere.",
                          "O checkpoint seguinte recicla WAL que a réplica não recebeu. Ninguém avisou o primário: um trecho da fita já não existe em lugar nenhum.")
        case .slotLost:
            return lang.t("The slot went past the cap. The primary chooses to stay alive: it deletes the WAL, and the slot becomes `lost`.", "O slot passou do teto. O primário escolhe continuar vivo: apaga o WAL, e o slot vira `lost`.")
        case .primaryFull:
            return lang.t("**The primary's disk is full, and it stops.** `PANIC: could not write to file … No space left on device`. The replica that vanished took down the server that was working.",
                          "**O disco do primário encheu, e ele para.** `PANIC: could not write to file … No space left on device`. A réplica que sumiu derrubou o servidor que funcionava.")
        case .replicaFull where slot == .none:
            return lang.t("**The replica's disk is full, and it stops.** Without a slot, the primary goes on recycling and keeps nothing for it: if it takes long to return, the piece it lacks will be gone.",
                          "**O disco da réplica encheu, e ela para.** Sem slot, o primário segue reciclando e não guarda nada para ela: se demorar a voltar, o pedaço que falta já não existe.")
        case .replicaFull:
            return lang.t("**The replica's disk is full, and it stops.** The primary goes on, but because of the slot it starts piling up from now on, because nobody is receiving.",
                          "**O disco da réplica encheu, e ela para.** O primário segue, mas por causa do slot começa a acumular daqui em diante, porque ninguém mais recebe.")
        case .caughtUp:
            return trouble == .network
                ? lang.t("The network is back. The replica asks for the tape from where it stopped, the primary still has it, and both disks empty.", "A rede voltou. A réplica pede a fita de onde parou, o primário ainda a tem, e os dois discos esvaziam.")
                : lang.t("The query ends, the replay runs through what was waiting, and the replica's disk empties.", "A consulta termina, o replay percorre o que esperava, e o disco da réplica esvazia.")
        case .refused:
            return lang.t("The network is back, too late: `requested WAL segment … has already been removed`. The replica has to be rebuilt with `pg_basebackup`.",
                          "A rede voltou, tarde demais: `requested WAL segment … has already been removed`. A réplica tem de ser refeita com `pg_basebackup`.")
        }
    }
}

private struct DiskGauge: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let name: String
    let used: Int
    let tint: Color

    var body: some View {
        let full = used >= WalTape.disk, color = full ? Theme.fail : tint
        VStack(alignment: .leading, spacing: 4) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { title; Spacer(minLength: 6); amount(full) }
                VStack(alignment: .leading, spacing: 1) { title; amount(full) }
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Theme.fill)
                    RoundedRectangle(cornerRadius: 4, style: .continuous).fill(color.opacity(0.7))
                        .frame(width: max(4, proxy.size.width * CGFloat(used) / CGFloat(WalTape.disk)))
                }
            }
            .frame(height: 12 * scale.figureScale)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(lang.t("\(used) of \(WalTape.disk) GB", "\(used) de \(WalTape.disk) GB"))
    }

    private var title: some View {
        Text(name).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(tint).fixedSize()
    }

    private func amount(_ full: Bool) -> some View {
        Text(verbatim: full ? lang.t("full", "cheio") : lang.t("\(used) of \(WalTape.disk) GB", "\(used) de \(WalTape.disk) GB"))
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: full ? .bold : .regular).monospacedDigit())
            .foregroundStyle(full ? Theme.fail : Theme.secondary)
            .fixedSize()
    }
}

/// A fita no meio; em cima, o trecho que o primário ainda guarda, e embaixo, o que a réplica guarda.
private struct TapeStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let tape: WalTape
    let frame: WalTape.Frame
    let cut: Bool

    static let primary = TokenPalette.identifier, replica = TokenPalette.type
    private var k: CGFloat { scale.figureScale }
    private var height: CGFloat { 142 * k }
    /// A fita vai até onde a história chegaria, para a régua não mudar entre os passos.
    private var length: Int { WalTape.rate * (tape.hours + 3) }

    var body: some View {
        GeometryReader { proxy in
            let width = min(proxy.size.width, 620 * k), unit = width / CGFloat(length)
            ZStack(alignment: .topLeading) { drawing(width, unit) }
                .frame(width: width, height: height, alignment: .topLeading)
                .frame(maxWidth: .infinity)
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    @ViewBuilder private func drawing(_ width: CGFloat, _ unit: CGFloat) -> some View {
        let tapeRow = CGRect(x: 0, y: 26 * k, width: width, height: 22 * k)
        // A fita inteira, com um risco a cada hora de escrita.
        RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(Theme.hairline).framed(tapeRow)
        Rectangle().fill(Theme.fill).framed(CGRect(x: 0, y: tapeRow.minY, width: unit * CGFloat(frame.insert), height: tapeRow.height))
        ForEach(1..<length / WalTape.rate, id: \.self) { i in
            Rectangle().fill(Theme.hairline).framed(CGRect(x: unit * CGFloat(i * WalTape.rate), y: tapeRow.minY, width: 1, height: tapeRow.height))
        }
        kept(lang.t("on the primary", "no primário"), from: frame.keptFrom, to: frame.insert, Self.primary, y: 2 * k, unit, full: frame.primaryDisk >= WalTape.disk)
        kept(lang.t("on the replica", "na réplica"), from: frame.replayed, to: frame.received, Self.replica, y: 52 * k, unit, full: frame.replicaDisk >= WalTape.disk)
        if frame.received < frame.keptFrom, frame.event != .normal {
            // O pedaço que ninguém mais tem.
            let gap = CGRect(x: unit * CGFloat(frame.received), y: tapeRow.minY, width: unit * CGFloat(frame.keptFrom - frame.received), height: tapeRow.height)
            Rectangle().fill(Theme.fail.opacity(0.22)).overlay { Rectangle().strokeBorder(Theme.fail.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [3, 3])) }
                .overlay {
                    Text(lang.t("deleted", "apagado"))
                        .font(.system(size: max(10.5 * k, Theme.minimumSize), weight: .semibold))
                        .foregroundStyle(Theme.fail)
                        .fixedSize()
                        .opacity(gap.width > 60 * k ? 1 : 0)
                }
                .framed(gap)
        }
        pin("insert", frame.insert, Theme.text, row: 0, unit, width)
        pin(lang.t("replica's flush", "flush da réplica"), frame.received, Self.replica, row: 1, unit, width, broken: cut)
        pin(lang.t("replica's replay", "replay da réplica"), frame.replayed, Theme.warn, row: 2, unit, width)
        if let status = frame.status, status != .lost {
            pin("restart_lsn", frame.keptFrom == frame.insert - WalTape.floor ? frame.received : frame.keptFrom, TokenPalette.keyword, row: 3, unit, width)
        }
    }

    private func kept(_ name: String, from: Int, to: Int, _ tint: Color, y: CGFloat, _ unit: CGFloat, full: Bool) -> some View {
        let color = full ? Theme.fail : tint
        let place = CGRect(x: unit * CGFloat(from), y: y, width: max(3, unit * CGFloat(to - from)), height: 20 * k)
        return RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(color.opacity(0.35))
            .strokeBorder(color.opacity(0.9))
            .overlay(alignment: .trailing) {
                Text(name)
                    .font(.system(size: max(10.5 * k, Theme.minimumSize), weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .fixedSize()
                    .padding(.trailing, 6)
                    .opacity(place.width > 96 * k ? 1 : 0)
            }
            .framed(place)
    }

    /// Um marcador da fita: um risco que desce até a linha com o nome dele.
    private func pin(_ name: String, _ at: Int, _ tint: Color, row: Int, _ unit: CGFloat, _ width: CGFloat, broken: Bool = false) -> some View {
        let x = unit * CGFloat(at), y = (80 + CGFloat(row) * 15) * k, right = x < width * 0.45
        return ZStack(alignment: .topLeading) {
            Rectangle().fill(tint).framed(CGRect(x: x - 0.75, y: 24 * k, width: 1.5, height: y + 7 * k - 24 * k))
            Circle().fill(tint).framed(CGRect(x: x - 3, y: y + 4 * k, width: 6, height: 6))
            HStack(spacing: 4) {
                if broken { Image(systemName: "wifi.slash").foregroundStyle(Theme.fail) }
                Text(verbatim: name).foregroundStyle(tint)
            }
            .font(.system(size: max(10.5 * k, Theme.minimumSize), weight: .semibold))
            .fixedSize()
            .framed(CGRect(x: right ? x + 7 : x - 207, y: y, width: 200, height: 14 * k), alignment: right ? .leading : .trailing)
        }
    }

    private var spoken: String {
        lang.t("Hour \(frame.hour). The primary has written up to \(frame.insert) GB and keeps \(frame.primaryDisk). The replica received up to \(frame.received) and replayed up to \(frame.replayed).",
               "Hora \(frame.hour). O primário escreveu até \(frame.insert) GB e guarda \(frame.primaryDisk). A réplica recebeu até \(frame.received) e reaplicou até \(frame.replayed).")
    }
}
