import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 20: locks.
enum C20Figures: String, FigureGroup {
    case conflicts = "lock-conflicts"
    case rowWait = "row-lock-wait"
    case workers = "skip-locked-workers"
    case deadlock = "deadlock-cycle"
    case lockQueue = "lock-queue"

    var body: some View {
        switch self {
        case .conflicts: LockConflictsFigure()
        case .rowWait: RowLockWaitFigure()
        case .workers: SkipLockedFigure()
        case .deadlock: DeadlockCycleFigure()
        case .lockQueue: LockQueueFigure()
        }
    }
}

/// A migration arrives at a table in use, and the application keeps arriving. The learner changes
/// the command, who was already there and `lock_timeout`, and sees who stops.
private struct LockQueueFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var migration = LockQueueStory.Migration.addColumn
    @State private var opened = LockQueueStory.Opened.report
    @State private var limited = false

    var body: some View {
        let story = LockQueueStory(migration, opened: opened, limited: limited,
                                   table: lang.t("table orders", "tabela orders"), transaction: lang.t("transaction of A", "transação de A"))
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Migration", "Migração"), selection: $migration, options: [
                    (.addColumn, "ADD COLUMN"), (.createIndex, "CREATE INDEX"), (.concurrently, "… CONCURRENTLY"), (.validate, "VALIDATE"),
                ])
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) { conditions }
                    VStack(spacing: 8) { conditions }
                }
            }
            FigureSteps(notes: story.script.steps.indices.map { note(story, $0) }, pace: .milliseconds(2200)) { step in
                VStack(spacing: 12) {
                    LockBoard(script: story.script, step: step, roles: roles, clock: story.seconds.map(time), remarks: remarks(story))
                    stall(story, step)
                }
            }
            .id([migration.rawValue, opened.rawValue, "\(limited)"])
        }
    }

    @ViewBuilder private var conditions: some View {
        FigurePicker(label: lang.t("Already open", "Já aberta"), selection: $opened, options: [
            (.report, lang.t("A report has it open", "Um relatório aberto")), (.update, lang.t("An UPDATE has it open", "Um UPDATE aberto")),
        ])
        FigureCheck("`lock_timeout = '2s'`", isOn: $limited)
    }

    private var roles: [String: String] {
        let app = "app"
        return ["A": opened == .report ? lang.t("report", "relatório") : "app", "B": lang.t("migration", "migração"), "C": app, "D": app, "E": app]
    }

    private func remarks(_ story: LockQueueStory) -> [Int: String] {
        let last = story.script.steps.count - 1
        guard case .end = story.script.steps[last].action, last > 4 else { return [:] }
        return [last: story.script.moments[last].woken.isEmpty ? lang.t("done", "pronto") : lang.t("done, and lets go", "pronto, e solta")]
    }

    private func stall(_ story: LockQueueStory, _ step: Int) -> some View {
        let stuck = story.stuck(at: step), seconds = story.stalled(at: step)
        let color = stuck.isEmpty ? (seconds > 0 ? Theme.text : Theme.pass) : Theme.fail
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: stuck.isEmpty ? (seconds > 0 ? "clock" : "checkmark.circle") : "exclamationmark.triangle.fill")
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .foregroundStyle(color)
                .accessibilityHidden(true)
            FigureTitle(lang.t("app stopped for", "app parada por") + " " + duration(seconds), color: color)
            FigureNote(lang.t("\(stuck.count) of 3 waiting", "\(stuck.count) de 3 esperando"))
        }
        .accessibilityElement(children: .combine)
    }

    private func duration(_ seconds: Double) -> String {
        seconds >= 60 ? "\(Int((seconds / 60).rounded())) min" : (seconds == seconds.rounded() ? "\(Int(seconds))" : seconds.formatted(.number.precision(.fractionLength(1)).locale(lang.locale))) + " s"
    }

    private func time(_ seconds: Double) -> String { seconds < 0 ? "−" + duration(-seconds) : seconds > 0 ? "+" + duration(seconds) : "0 s" }

    private func note(_ story: LockQueueStory, _ step: Int) -> String {
        let moment = story.script.moments[step], item = story.script.steps[step]
        let waits = moment.waiting[item.session] != nil
        let migrationWaits = story.script.moments[1].waiting["B"] != nil
        switch step {
        case 0:
            return opened == .report
                ? lang.t("A report read `orders` and left the transaction open. Its `ACCESS SHARE` stays until the `COMMIT`.",
                         "Um relatório leu `orders` e deixou a transação aberta. O `ACCESS SHARE` dele fica até o `COMMIT`.")
                : lang.t("A transaction of the app changed a row and is still open. Its `ROW EXCLUSIVE` on the table stays until the `COMMIT`.",
                         "Uma transação da aplicação mudou uma linha e continua aberta. O `ROW EXCLUSIVE` dela na tabela fica até o `COMMIT`.")
        case 1:
            return switch migration {
            case .addColumn:
                lang.t("`ADD COLUMN` would take 5 ms, but it asks for `ACCESS EXCLUSIVE`, which goes with nothing. It gets in line behind A.",
                       "O `ADD COLUMN` levaria 5 ms, mas pede `ACCESS EXCLUSIVE`, que não convive com nada. Ele entra na fila atrás de A.")
            case .createIndex where waits:
                lang.t("`CREATE INDEX` asks for `SHARE`, which keeps writes out. A is writing, so B waits.",
                       "O `CREATE INDEX` pede `SHARE`, que barra escritas. A está escrevendo, então B espera.")
            case .createIndex:
                lang.t("`SHARE` goes with a read: B gets it at once and starts building the index.",
                       "`SHARE` convive com uma leitura: B consegue na hora e começa a construir o índice.")
            case .concurrently where waits:
                lang.t("B got `SHARE UPDATE EXCLUSIVE` on the table at once. What it waits for is the **transaction** of A, outside the line of the table.",
                       "B conseguiu o `SHARE UPDATE EXCLUSIVE` da tabela na hora. O que ele espera é a **transação** de A, fora da fila da tabela.")
            case .concurrently, .validate:
                lang.t("`SHARE UPDATE EXCLUSIVE` goes with reads and with writes. B gets it at once and works with the app running.",
                       "`SHARE UPDATE EXCLUSIVE` convive com leitura e com escrita. B consegue na hora e trabalha com a aplicação andando.")
            }
        case 2:
            return waits
                ? lang.t("C only wants to read, which goes with A. It stops anyway: it does not go with B, who is ahead in the line.",
                         "C só quer ler, o que convive com A. Para mesmo assim: não convive com B, que está na frente na fila.")
                : lang.t("A read only stops for `ACCESS EXCLUSIVE`, and nobody has it or waits for it here. C passes.",
                         "Uma leitura só para diante de `ACCESS EXCLUSIVE`, e aqui ninguém o tem nem espera por ele. C passa.")
        case 3:
            guard waits else {
                return lang.t("A write goes with `SHARE UPDATE EXCLUSIVE`, and with the other writers of the table. D passes.",
                              "Uma escrita convive com `SHARE UPDATE EXCLUSIVE` e com os outros que escrevem na tabela. D passa.")
            }
            if !migrationWaits {
                return lang.t("D wants to write, and `SHARE` keeps every write out until the index is ready.",
                              "D quer escrever, e o `SHARE` barra toda escrita até o índice ficar pronto.")
            }
            return migration == .addColumn
                ? lang.t("A write also stops behind B. Each request that arrives holds one more connection of the pool.",
                         "Uma escrita também para atrás de B. Cada pedido que chega prende mais uma conexão do pool.")
                : lang.t("D goes with A, who is also writing, but not with the `SHARE` that waits. It stays behind B.",
                         "D convive com A, que também escreve, mas não com o `SHARE` que espera. Fica atrás de B.")
        case 4:
            return waits
                ? lang.t("The whole app is stopped, and the migration has not even started. The one holding everything is A, who does nothing.",
                         "A aplicação inteira está parada, e a migração nem começou. Quem segura tudo é A, que não faz nada.")
                : story.stuck(at: step).isEmpty
                    ? lang.t("Nobody of the app waits. The same table, the same open transaction, another lock.",
                             "Ninguém da aplicação espera. A mesma tabela, a mesma transação aberta, outra trava.")
                    : lang.t("Reads go on, writes do not: that is what `SHARE` promises.", "As leituras continuam, as escritas não: é o que o `SHARE` promete.")
        default: break
        }
        if case .fail = item.action {
            return story.stuck(at: 4).isEmpty
                ? lang.t("The limit also counts for this wait. B gives up and leaves an `INVALID` index behind, to be dropped before the next try.",
                         "O limite vale também para esta espera. B desiste e deixa um índice `INVALID`, a apagar antes da próxima tentativa.")
                : lang.t("After 2 s B leaves the line, and whoever was behind it goes in. The migration tries again in a few seconds.",
                         "Depois de 2 s, B sai da fila, e quem estava atrás dele entra. A migração tenta de novo dali a alguns segundos.")
        }
        if item.session == "A" {
            return switch migration {
            case .addColumn: lang.t("Twenty minutes later A ends, and only now B goes in. The others go on waiting, now for B.", "Vinte minutos depois A termina, e só agora B entra. Os outros continuam esperando, agora por B.")
            case .createIndex: lang.t("A ends, and B starts to build. D goes on waiting, and now for as long as the index takes.", "A termina, e B começa a construir. D continua esperando, e agora por todo o tempo do índice.")
            default: lang.t("A ends, and B goes on with the build. The app did not notice.", "A termina, e B segue com a construção. A aplicação nem percebeu.")
            }
        }
        if !moment.woken.isEmpty {
            return migration == .addColumn
                ? lang.t("The `ALTER` took 5 ms and cost 20 minutes of a stopped app. Turn on `lock_timeout` and see the difference.",
                         "O `ALTER` levou 5 ms e custou 20 minutos de aplicação parada. Ligue o `lock_timeout` e veja a diferença.")
                : limited && !migrationWaits
                    ? lang.t("`lock_timeout` did not help: B never waited. It limits the wait for a lock, and not the time holding it.",
                             "O `lock_timeout` não ajudou: B nunca esperou. Ele limita a espera pela trava, e não o tempo com ela na mão.")
                    : lang.t("The index is ready, and only now D writes. On a big table, that is what `CONCURRENTLY` avoids.",
                             "O índice ficou pronto, e só agora D escreve. Numa tabela grande, é isso que o `CONCURRENTLY` evita.")
        }
        return lang.t("B took minutes and stopped nobody. That is the lock a migration wants on a busy table.",
                      "B levou minutos e não parou ninguém. É a trava que uma migração quer numa tabela movimentada.")
    }
}
