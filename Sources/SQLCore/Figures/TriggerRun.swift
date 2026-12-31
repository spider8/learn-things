/// Os triggers de um `INSERT` de duas linhas em `accounts`, na ordem em que o PostgreSQL os chama.
package struct TriggerRun: Sendable {
    /// O que o primeiro trigger faz com o saldo negativo: conserta a linha ou a descarta com `RETURN NULL`.
    package enum Fix: CaseIterable, Sendable { case correct, discard }
    package enum After: CaseIterable, Sendable { case rows, statement, deferred }
    package enum Stage: Int, CaseIterable, Sendable { case start, first, second, end, commit }

    package struct Row: Hashable, Sendable {
        package let id: Int
        package let name: String
        package var balance: Int
    }

    /// Um lugar na linha do tempo: a chamada de um trigger ou a gravação de uma linha.
    package struct Slot: Hashable, Sendable, Identifiable {
        package let stage: Stage
        /// Sem nome, é a gravação da linha.
        package let trigger: String?
        package let row: Int?
        package var id: String { "\(stage.rawValue)-\(trigger ?? "")-\(row ?? 0)" }
    }

    package enum Effect: Hashable, Sendable {
        case ran
        case kept(Int)
        case changed(Int, Int)
        case discarded
        case refused(Int)
        case written
        case sees(Int)
    }

    package struct Frame: Sendable {
        /// Nulo no começo e no `COMMIT`.
        package var slot: Slot?
        package var effects: [String: Effect] = [:]
        package var table: [Row] = []
        package var queue: [Slot] = []
        package var failed = false
        /// O `COMMIT` chegou; as chamadas adiadas ainda rodam antes de ele terminar.
        package var committing = false
        /// Terminou, e as outras sessões veem as linhas.
        package var committed = false
    }

    package static let rows = [Row(id: 10, name: "Fábio", balance: 50), Row(id: 11, name: "Gisele", balance: -5)]

    /// Todas as chamadas possíveis, inclusive as que não chegam a acontecer.
    package let slots: [Slot]
    package let frames: [Frame]

    package init(fixer: String, fix: Fix, after: After) {
        // Entre triggers do mesmo tipo só o nome decide.
        let before = [fixer, "recusa"].sorted()
        var slots = [Slot(stage: .start, trigger: "before_cmd", row: nil)]
        for (stage, row) in zip([Stage.first, .second], Self.rows) {
            slots += (before.map(Optional.some) + [nil]).map { Slot(stage: stage, trigger: $0, row: row.id) }
        }
        let perRow = Self.rows.map { Slot(stage: after == .deferred ? .commit : .end, trigger: "after_lin", row: $0.id) }
        let perStatement = Slot(stage: .end, trigger: "after_cmd", row: nil)
        slots += after == .rows ? perRow + [perStatement] : after == .statement ? [perStatement] : [perStatement] + perRow

        var frame = Frame(), frames = [frame], returned = Dictionary(uniqueKeysWithValues: Self.rows.map { ($0.id, $0) })
        func step(_ slot: Slot?, _ effect: Effect?) {
            frame.slot = slot
            if let slot, let effect { frame.effects[slot.id] = effect }
            frames.append(frame)
        }
        for slot in slots {
            if slot.stage == .commit, !frame.committing { frame.committing = true; step(nil, nil) }
            guard let id = slot.row, slot.stage.rawValue <= Stage.second.rawValue else {
                if let id = slot.row {
                    guard let place = frame.queue.firstIndex(where: { $0.row == id }) else { continue }
                    frame.queue.remove(at: place)
                }
                step(slot, slot.stage == .start ? .ran : after == .statement ? .sees(frame.table.count) : .ran)
                continue
            }
            guard var row = returned[id] else { continue }
            switch slot.trigger {
            case nil:
                frame.table.append(row)
                if after != .statement { frame.queue.append(perRow.first { $0.row == id }!) }
                step(slot, .written)
            case fixer:
                if row.balance >= 0 { step(slot, .kept(row.balance)); continue }
                if fix == .discard { returned[id] = nil; step(slot, .discarded); continue }
                let old = row.balance
                row.balance = -old
                returned[id] = row
                step(slot, .changed(old, row.balance))
            default:
                if row.balance >= 0 { step(slot, .kept(row.balance)); continue }
                (frame.failed, frame.table, frame.queue) = (true, [], [])
                step(slot, .refused(row.balance))
                (self.slots, self.frames) = (slots, frames)
                return
            }
        }
        (frame.committing, frame.committed) = (true, true)
        step(nil, nil)
        (self.slots, self.frames) = (slots, frames)
    }

    /// As chamadas de `AFTER` que a mesma instrução faria com mais linhas.
    package static func afterCalls(_ after: After, rows: Int) -> Int { after == .statement ? 1 : rows + 1 }
}
