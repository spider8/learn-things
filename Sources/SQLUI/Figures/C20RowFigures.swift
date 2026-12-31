import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Four sessions on the same row: who waits for the owner's transaction and who waits for the place in line.
struct RowLockWaitFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    private let story = RowWaitStory()

    var body: some View {
        FigureSteps(notes: notes, pace: .milliseconds(2400)) { step in
            VStack(spacing: 10) {
                tuple(step)
                LockBoard(script: story.script, step: step, remarks: remarks)
            }
        }
    }

    /// The row version that counts now, with its owner in `xmax`.
    private func tuple(_ step: Int) -> some View {
        let version = story.versions[step], tint = version.xmax.map { LabTimeline.color(of: $0) } ?? Theme.secondary
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return HStack(spacing: 14) {
            field("ctid", "(0,\(version.item))", Theme.text)
            field("id", "1", Theme.text)
            field("balance", lang.number(version.balance), Theme.text)
            field("xmax", lang.t("xid of \(version.xmax ?? "")", "xid de \(version.xmax ?? "")"), tint)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(tint.opacity(0.1), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.6)))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(lang.t("Row version (0,\(version.item)), xmax of session \(version.xmax ?? "")", "Versão (0,\(version.item)) da linha, xmax da sessão \(version.xmax ?? "")"))
    }

    private func field(_ name: String, _ value: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(name).font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
            Text(value).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(tint)
        }
        .fixedSize()
    }

    private var remarks: [Int: String] {
        [0: lang.t("writes, and its xid goes in `xmax`", "escreve, e o xid dela vai no `xmax`"),
         1: lang.t("takes `tuple`, waits for `transactionid`", "pega `tuple`, espera `transactionid`"),
         2: lang.t("waits for `tuple`", "espera `tuple`"),
         3: lang.t("waits for `tuple`", "espera `tuple`"),
         6: lang.t("ends, and C goes in", "termina, e C entra")]
    }

    private var notes: [String] {
        [lang.t("A changes the row. No lock of the row goes to memory: what says that it is taken is the `xmax`. A only has the `transactionid`, its own xid.",
                "A muda a linha. Nenhuma trava da linha vai para a memória: quem diz que ela está ocupada é o `xmax`. A só tem o `transactionid`, o xid dela mesma."),
         lang.t("B reads A's xid in the `xmax`. It takes the `tuple` lock, which keeps its place, and waits for A's **transaction**.",
                "B lê o xid de A no `xmax`. Pega o lock `tuple`, que guarda o lugar dela, e espera pela **transação** de A."),
         lang.t("C finds the place taken. From the third on, the wait is for `tuple`, and whoever blocks C is B, who is also waiting.",
                "C acha o lugar ocupado. Do terceiro em diante a espera é por `tuple`, e quem bloqueia C é B, que também espera."),
         lang.t("D stays behind both. Many sessions waiting for `tuple` means one row fought over by three or more.",
                "D fica atrás das duas. Muita gente em `tuple` quer dizer uma linha disputada por três ou mais."),
         lang.t("A ends and B writes the next version. The place in the old one is worth nothing now: C and D follow the row to B's version and **both** wait for B.",
                "A termina, e B grava a versão seguinte. O lugar na velha já não vale nada: C e D seguem a linha até a versão de B, e **as duas** esperam por B."),
         lang.t("B ends, and C and D wake up together. In this recording D wrote first, although it arrived last: the order is not guaranteed.",
                "B termina, e C e D acordam juntas. Nesta gravação D escreveu primeiro, embora tenha chegado por último: a ordem não é garantida."),
         lang.t("C is the last. Four `UPDATE`s of one row, one at a time: 4 versions, and each waited for all the ones before.",
                "C é a última. Quatro `UPDATE`s de uma linha, um de cada vez: 4 versões, e cada um esperou todos os anteriores.")]
    }
}

/// A job queue and three workers. The learner changes how the next one is picked and takes down worker A.
struct SkipLockedFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Namespace private var space
    @State private var pick = JobQueueStory.Pick.plain
    @State private var falls = false

    var body: some View {
        let story = JobQueueStory(pick, falls: falls)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Subquery", "Subconsulta"), selection: $pick, options: [
                    (.plain, lang.t("No lock", "Sem trava")), (.forUpdate, "FOR UPDATE"), (.skipLocked, "FOR UPDATE SKIP LOCKED"),
                ])
                FigureCheck(lang.t("worker A crashes halfway", "o worker A cai no meio"), isOn: $falls)
            }
            FigureSteps(notes: story.moments.indices.map { note(story, $0) }, pace: .milliseconds(2200)) { step in
                VStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        FigureSQL("UPDATE jobs SET status = 'rodando' WHERE id = (")
                        FigureSQL("  SELECT id FROM jobs WHERE status = 'pendente'")
                        FigureSQL("  ORDER BY id LIMIT 1\(pick.clause))" + (pick == .plain ? " AND status = 'pendente'" : ""))
                    }
                    jobs(story.moments[step])
                    HStack(spacing: 8) {
                        ForEach(JobQueueStory.workers, id: \.self) { hand($0, story.moments[step]) }
                    }
                    score(story.moments[step])
                }
            }
            .id("\(pick.rawValue) \(falls)")
        }
    }

    private func jobs(_ moment: JobQueueStory.Moment) -> some View {
        VStack(spacing: 4) {
            ForEach(moment.jobs.indices, id: \.self) { i in job(i, moment) }
        }
        .frame(width: 330 * scale.figureScale)
    }

    private func job(_ index: Int, _ moment: JobQueueStory.Moment) -> some View {
        let state = moment.jobs[index], number = index + 1, s = scale.figureScale
        let (word, tint): (String, Color) = switch state {
        case .pending: (lang.t("pending", "pendente"), Theme.secondary)
        case .held(let worker): (lang.t("running", "rodando"), LabTimeline.color(of: worker))
        case .done: (lang.t("done", "feito"), Theme.pass)
        }
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let waiting = JobQueueStory.workers.filter { moment.hands[$0] == .waits(number) }
        let skipped = JobQueueStory.workers.filter { moment.skipped[$0]?.contains(number) == true && moment.hands[$0] == .works(moment.skipped[$0]!.last! + 1) }
        return HStack(spacing: 8) {
            FigureTitle("job \(number)", mono: true).fixedSize()
            Text(word).font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(tint)
                .fixedSize()
                .frame(width: 58 * s, alignment: .leading)
            HStack(spacing: 4) {
                if case .held(let worker) = state {
                    SessionBadge(session: worker, side: 19).matchedGeometryEffect(id: worker, in: space)
                    Image(systemName: "lock.fill").font(Theme.scaled(10, scale: scale, maxFactor: 1.4)).foregroundStyle(tint)
                }
            }
            .frame(width: 40 * s, alignment: .leading)
            Spacer(minLength: 0)
            ForEach(waiting, id: \.self) { worker in
                HStack(spacing: 3) {
                    SessionBadge(session: worker, side: 19).matchedGeometryEffect(id: worker, in: space)
                    Image(systemName: "hourglass").font(Theme.scaled(10, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.warn)
                }
            }
            ForEach(skipped, id: \.self) { worker in
                HStack(spacing: 2) {
                    SessionBadge(session: worker, side: 15)
                    Image(systemName: "arrow.turn.right.down").font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .bold)).foregroundStyle(LabTimeline.color(of: worker))
                }
                .opacity(0.75)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 30 * s)
        .background(tint.opacity(state == .pending ? 0.07 : 0.14), in: shape)
        .overlay(shape.strokeBorder(state == .pending ? Theme.hairline : tint.opacity(0.6)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("job \(number), \(word)")
        .accessibilityValue((waiting.map { lang.t("\($0) waits", "\($0) espera") } + skipped.map { lang.t("\($0) skipped it", "\($0) pulou") }).joined(separator: ", "))
    }

    private func hand(_ worker: String, _ moment: JobQueueStory.Moment) -> some View {
        let state = moment.hands[worker] ?? .idle, s = scale.figureScale
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let (word, tint): (String, Color) = switch state {
        case .idle: (lang.t("free", "livre"), Theme.secondary)
        case .works(let job): (lang.t("on job \(job)", "no job \(job)"), LabTimeline.color(of: worker))
        case .waits(let job): (lang.t("waits for \(job)", "espera o \(job)"), Theme.warn)
        case .empty: ("UPDATE 0", Theme.fail)
        case .finished(let job): (lang.t("did job \(job)", "fez o job \(job)"), Theme.pass)
        case .fell: (lang.t("crashed", "caiu"), Theme.fail)
        }
        return HStack(spacing: 6) {
            SessionBadge(session: worker, side: 18)
            Text(word).font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .medium)).foregroundStyle(tint).fixedSize()
        }
        .frame(width: 105 * s, height: 30 * s)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(Theme.hairline))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("worker \(worker): \(word)")
    }

    private func score(_ moment: JobQueueStory.Moment) -> some View {
        let time = Int(moment.seconds)
        return FigureTitle(lang.t("\(moment.done) done in \(time) s", "\(moment.done) \(moment.done == 1 ? "feito" : "feitos") em \(time) s"),
                           color: moment.done > 1 ? Theme.pass : Theme.text)
    }

    private func note(_ story: JobQueueStory, _ step: Int) -> String {
        guard let worker = story.actors[step] else {
            return lang.t("Five jobs, three workers, 2 s of work each. The three ask for the next one almost together.",
                          "Cinco jobs, três workers, 2 s de trabalho cada. Os três pedem o próximo quase juntos.")
        }
        let moment = story.moments[step], state = moment.hands[worker] ?? .idle
        switch state {
        case .works(let job) where worker == "A":
            return lang.t("A picks job \(job) and holds its row until the end of the transaction. To the others it is still `pendente`.",
                          "A escolhe o job \(job) e segura a linha dele até o fim da transação. Para os outros ele ainda está `pendente`.")
        case .works(let job):
            return lang.t("\(worker) finds the locked rows, skips them and takes job \(job). Nobody waits.", "\(worker) acha as linhas travadas, pula todas e pega o job \(job). Ninguém espera.")
        case .waits where worker == "B":
            return pick == .plain
                ? lang.t("The subquery of B does not see A's lock and picks the same job 1. The `UPDATE` stops at the row.",
                         "A subconsulta de B não vê a trava de A e escolhe o mesmo job 1. O `UPDATE` para na linha.")
                : lang.t("`FOR UPDATE` stops B in the subquery itself: before choosing, it has to know what A does with job 1.",
                         "O `FOR UPDATE` para B na própria subconsulta: antes de escolher, ele precisa saber o que A faz com o job 1.")
        case .waits:
            return lang.t("C does the same. Three connections busy, one job running, four with nobody.", "C faz o mesmo. Três conexões ocupadas, um job rodando, quatro sem ninguém.")
        case .fell:
            return pick == .skipLocked
                ? lang.t("A's connection drops and the `ROLLBACK` undoes both things: the lock and the `rodando`. Job 1 is `pendente` again, for whoever asks next.",
                         "A conexão de A cai, e o `ROLLBACK` desfaz as duas coisas: a trava e o `rodando`. O job 1 volta a `pendente`, para o próximo que pedir.")
                : lang.t("A's connection drops, and the `ROLLBACK` gives job 1 back. B, who was waiting for it, gets the job.",
                         "A conexão de A cai, e o `ROLLBACK` devolve o job 1. B, que esperava por ele, fica com o job.")
        default: break
        }
        let last = step == story.moments.count - 1
        let left = moment.hands.values.contains(.empty)
        switch pick {
        case .plain where left:
            return falls
                ? lang.t("C had chosen job 1 before B did it, and comes back with `UPDATE 0`. Four jobs still wait.", "C tinha escolhido o job 1 antes de B terminá-lo, e volta com `UPDATE 0`. Quatro jobs ainda esperam.")
                : lang.t("Job 1 is no longer `pendente`. B and C had chosen it, do not choose again, and come back with `UPDATE 0`. One job in 2 s, with three workers.",
                         "O job 1 já não está `pendente`. B e C o tinham escolhido, não escolhem de novo e voltam com `UPDATE 0`. Um job em 2 s, com três workers.")
        case .forUpdate where !last:
            return lang.t("\(worker) ends, and the next one looks for another row. It takes one, and whoever is left stops behind it.",
                          "\(worker) termina, e o próximo procura outra linha. Pega uma, e quem sobrou para atrás dele.")
        case .forUpdate:
            return falls
                ? lang.t("Every job is done once, but one at a time. Three workers do the work of one.", "Cada job é feito uma vez só, mas um por vez. Três workers fazem o trabalho de um.")
                : lang.t("Three jobs in 6 s: right, and as slow as a single worker.", "Três jobs em 6 s: certo, e tão lento quanto um worker só.")
        case .skipLocked where last:
            return falls
                ? lang.t("Two jobs done in 2 s, and job 1 is waiting for the next dequeue. No cleanup was needed.", "Dois jobs em 2 s, e o job 1 espera o próximo dequeue. Não foi preciso limpar nada.")
                : lang.t("Three jobs in the same 2 s. With 10 workers and jobs for all of them, it would be 10.", "Três jobs nos mesmos 2 s. Com 10 workers e jobs para todos, seriam 10.")
        default:
            return lang.t("\(worker) ends its job and is free for the next. The others did not depend on it.", "\(worker) termina e está livre para o próximo. Os outros não dependiam dele.")
        }
    }
}
