import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 19, who sees what: the snapshot on the xid ruler, the `VACUUM` horizon and the 32-bit wraparound.
enum C19SnapshotFigures: String, FigureGroup {
    case version = "version-for-snapshot"
    case horizon = "vacuum-horizon"
    case circle = "xid-circle"

    var body: some View {
        switch self {
        case .version: VersionForSnapshotFigure()
        case .horizon: VacuumHorizonFigure()
        case .circle: XidCircleFigure()
        }
    }
}

/// The versions of row 2 as bars from who created it to who replaced it. The learner drags the
/// snapshot and changes what each transaction did; the text's rules decide each version.
private struct VersionForSnapshotFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var history = RowHistory()

    private static let width: CGFloat = 346
    private static let row: CGFloat = 30
    private static let head: CGFloat = 46

    private func x(_ xid: Double) -> CGFloat { (44 + CGFloat(xid - 10) * 96) * scale.figureScale }

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 12) {
            VStack(spacing: 2) {
                ruler
                Slider(value: Binding(get: { Double(history.next) }, set: { history.next = Int($0.rounded()) }), in: 11...13, step: 1)
                    .labelsHidden()
                    .figureControls()
                    .frame(width: x(12.5) - x(10.5) + 13)
                    .offset(x: (x(10.5) + x(12.5)) / 2 - Self.width * s / 2)
                    .spoken(lang.t("Moment of the snapshot", "Momento do snapshot"), history.snapshot.description) { history.next = min(max(history.next + ($0 ? 1 : -1), 11), 13) }
                FigureNote(lang.t("Drag the snapshot. Change what 11 and 12 did.", "Arraste o snapshot. Mude o que a 11 e a 12 fizeram."))
            }
            FlowLayout(spacing: 10) {
                ValueChip(name: "snapshot", value: history.snapshot.description, tint: Theme.warn)
                ValueChip(name: "SELECT v", value: seen, tint: TokenPalette.identifier)
            }
            VStack(alignment: .leading, spacing: 7) {
                ForEach(0..<3, id: \.self) { verdict($0) }
            }
            .frame(maxWidth: 520)
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: history)
    }

    private var seen: String { history.versions.first { history.verdict($0).visible }?.value ?? lang.t("no row", "nenhuma linha") }

    // MARK: The ruler

    private var ruler: some View {
        let s = scale.figureScale, end = Self.width * s, cursor = x(Double(history.next) - 0.5)
        let height = (Self.head + 3 * Self.row + 24) * s
        return ZStack(alignment: .topLeading) {
            Rectangle().fill(Theme.tertiary.opacity(0.1))
                .frame(width: end - cursor, height: height - 6 * s)
                .offset(x: cursor, y: 6 * s)
            ForEach(RowHistory.xids, id: \.self) { xid in
                Rectangle().fill(Theme.hairline).frame(width: 1, height: 3 * Self.row * s).offset(x: x(Double(xid)), y: Self.head * s)
                tick(xid).frame(width: 92 * s).offset(x: x(Double(xid)) - 46 * s, y: 8 * s)
            }
            ForEach(history.versions.indices, id: \.self) { i in
                bar(history.versions[i]).offset(x: x(Double(history.versions[i].xmin)), y: (Self.head + CGFloat(i) * Self.row + 4) * s)
            }
            Text(lang.t("after it", "depois dele"))
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .offset(x: cursor + 7 * s, y: height - 18 * s)
            Rectangle().fill(Theme.warn).frame(width: 2, height: height).offset(x: cursor - 1)
        }
        .frame(width: end, height: height, alignment: .topLeading)
        .accessibilityElement(children: .contain)
    }

    private func tick(_ xid: Int) -> some View {
        VStack(spacing: 1) {
            Text("\(xid)").font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced)).foregroundStyle(Theme.text)
            if xid == 10 || (xid == 12 && history.eleven == .running) {
                state(xid)
            } else {
                Menu {
                    ForEach(RowHistory.Fate.allCases, id: \.self) { fate in
                        Button(name(fate)) { if xid == 11 { history.eleven = fate } else { history.twelve = fate } }
                    }
                } label: {
                    HStack(spacing: 3) {
                        state(xid)
                        Image(systemName: "chevron.down").font(Theme.scaled(8, scale: scale, maxFactor: 1.4, weight: .bold)).foregroundStyle(Theme.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(lang.t("Transaction \(xid)", "Transação \(xid)"))
                .accessibilityValue(name(history.fate(xid)))
            }
        }
    }

    private func state(_ xid: Int) -> some View {
        let fate = history.fate(xid)
        return Text(xid == 12 && history.eleven == .running ? lang.t("waiting for 11", "espera a 11") : name(fate))
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
            .foregroundStyle(fate == .committed ? Theme.pass : fate == .running ? Theme.warn : Theme.fail)
            .fixedSize()
    }

    private func name(_ fate: RowHistory.Fate) -> String {
        switch fate {
        case .committed: lang.t("committed", "confirmada")
        case .running: lang.t("running", "em andamento")
        case .aborted: lang.t("aborted", "abortada")
        }
    }

    private func bar(_ version: RowHistory.Version) -> some View {
        let s = scale.figureScale, visible = history.verdict(version).visible, tint = TokenPalette.identifier
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let width = (version.xmax == 0 ? Self.width * s - 6 : x(Double(version.xmax)) - 3) - x(Double(version.xmin))
        return HStack(spacing: 6) {
            Text(version.value).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
            Image(systemName: visible ? "eye.fill" : "eye.slash").font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4))
        }
        .foregroundStyle(visible ? Theme.text : Theme.secondary)
        .padding(.leading, 8 * s)
        .frame(width: max(width, 20), height: (Self.row - 8) * s, alignment: .leading)
        .background(tint.opacity(visible ? 0.38 : 0.08), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(visible ? 1 : 0.4), style: StrokeStyle(lineWidth: visible ? 1.6 : 1, dash: history.fate(version.xmin) == .aborted ? [4, 3] : [])))
        .accessibilityHidden(true)
    }

    // MARK: The verdict

    @ViewBuilder private func verdict(_ index: Int) -> some View {
        let s = scale.figureScale, version = index < history.versions.count ? history.versions[index] : nil
        let found = version.map(history.verdict)
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Image(systemName: found == nil ? "minus" : found!.visible ? "eye.fill" : "eye.slash")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                .foregroundStyle(found?.visible == true ? TokenPalette.identifier : Theme.secondary)
                .frame(width: 18 * s)
            FigureTitle(version?.value ?? "b3", color: found?.visible == true ? Theme.text : Theme.secondary, mono: true).frame(width: 24 * s, alignment: .leading)
            FigureNote(version.map { reason(found!.reason, $0) } ?? lang.t("does not exist yet: 12 waits for 11 to finish", "ainda não existe: a 12 espera a 11 terminar"),
                       color: found?.visible == true ? Theme.text : Theme.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            FigureNote(found.map { lang.t("rule \($0.rule)", "regra \($0.rule)") } ?? "").fixedSize()
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(found.map { $0.visible ? lang.t("visible", "visível") : lang.t("invisible", "invisível") } ?? "")
    }

    private func reason(_ reason: RowHistory.Verdict.Reason, _ version: RowHistory.Version) -> String {
        switch reason {
        case .creatorNotFinished: lang.t("\(version.xmin), who created it, was still running", "a \(version.xmin), que a criou, estava em andamento")
        case .creatorAborted: lang.t("\(version.xmin), who created it, aborted", "a \(version.xmin), que a criou, abortou")
        case .creatorLater: lang.t("\(version.xmin), who created it, came after the snapshot", "a \(version.xmin), que a criou, veio depois do snapshot")
        case .neverEnded: lang.t("nobody replaced it", "ninguém a substituiu")
        case .enderAborted: lang.t("\(version.xmax) replaced it and aborted: it does not count", "a \(version.xmax) a substituiu e abortou: não vale")
        case .enderNotFinished: lang.t("\(version.xmax) replaced it, but was still running", "a \(version.xmax) a substituiu, mas estava em andamento")
        case .enderLater: lang.t("\(version.xmax) replaced it, but after the snapshot", "a \(version.xmax) a substituiu, mas depois do snapshot")
        case .ended: lang.t("\(version.xmax) had already replaced it", "a \(version.xmax) já a tinha substituído")
        }
    }

    private var note: String {
        if history.eleven == .aborted { return notes[1] }
        if history.eleven == .running { return notes[2] }
        if history.next == 11 { return notes[3] }
        return notes[0]
    }

    private var notes: [String] {
        [
            lang.t("Wherever you put the snapshot, it finds exactly one version of the row.", "Onde quer que você ponha o snapshot, ele encontra exatamente uma versão da linha."),
            lang.t("11 aborted, and `b` is valid again without anybody undoing anything: 12 found it and wrote over its `xmax`. `b2` stays in the page until the `VACUUM`.",
                   "A 11 abortou, e `b` voltou a valer sem ninguém desfazer nada: a 12 a encontrou e escreveu por cima do `xmax` dela. `b2` fica na página até o `VACUUM`."),
            lang.t("While 11 runs, the row that counts for the others is still `b`, even with `xmax` filled in.", "Enquanto a 11 roda, a linha que vale para os outros ainda é `b`, mesmo com o `xmax` preenchido."),
            lang.t("This snapshot is from before 11. It goes on finding `b`, whatever 11 and 12 do afterwards.", "Este snapshot é de antes da 11. Ele continua encontrando `b`, façam o que fizerem a 11 e a 12."),
        ]
    }
}

/// The 21 versions of the lab's counter and the line that separates what `VACUUM` can remove from
/// what someone may still need.
private struct VacuumHorizonFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var session = HorizonStory.Session.wroteElsewhere

    private static let width: CGFloat = 344
    private static let cell: CGFloat = 15

    var body: some View {
        let story = HorizonStory(session)
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                SessionBadge(session: "A")
                FigurePicker(label: lang.t("Session A", "Sessão A"), selection: $session, options: HorizonStory.Session.allCases.map { ($0, name($0)) })
            }
            FigureSteps(notes: HorizonStory.acts.indices.map { note(story, $0) }, start: 0, pace: .milliseconds(2400)) { step in
                VStack(spacing: 10) {
                    commands(story, step)
                    ruler(story, story.moments[step])
                    reading(story, step)
                }
            }
            .id(session)
        }
    }

    private func name(_ session: HorizonStory.Session) -> String {
        switch session {
        case .readCommitted: lang.t("READ COMMITTED, only read", "READ COMMITTED, só leu")
        case .repeatableRead: lang.t("REPEATABLE READ, read at the start", "REPEATABLE READ, leu no começo")
        case .repeatableReadLate: lang.t("REPEATABLE READ, read halfway", "REPEATABLE READ, leu no meio")
        case .wroteElsewhere: lang.t("READ COMMITTED, wrote to another table", "READ COMMITTED, escreveu em outra tabela")
        }
    }

    // MARK: What each session did

    private func commands(_ story: HorizonStory, _ step: Int) -> some View {
        let act = HorizonStory.acts[step], late = session == .repeatableReadLate
        let a = switch session {
        case .readCommitted: "BEGIN; SELECT n FROM counter"
        case .repeatableRead: "BEGIN ISOLATION LEVEL REPEATABLE READ; SELECT n FROM counter"
        case .repeatableReadLate: step == 0 ? "BEGIN ISOLATION LEVEL REPEATABLE READ" : "BEGIN …; SELECT n FROM counter"
        case .wroteElsewhere: "BEGIN; INSERT INTO audit_log VALUES (1)"
        }
        let b = switch act {
        case .opens: "INSERT INTO counter VALUES (1, 0)"
        case .tenUpdates, .tenMore: "UPDATE counter SET n = n + 1"
        default: "VACUUM counter"
        }
        return VStack(alignment: .leading, spacing: 5) {
            command("A", act == .commits || act == .vacuumAgain ? "COMMIT" : a, now: act == .opens || act == .commits || (late && act == .tenUpdates))
            command("B", b, now: act != .commits, times: act == .tenUpdates || act == .tenMore ? 10 : 1)
        }
        .frame(width: Self.width * scale.figureScale, alignment: .leading)
    }

    private func command(_ session: String, _ sql: String, now: Bool, times: Int = 1) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            SessionBadge(session: session, side: 18)
            FigureSQL(sql, size: 11.5)
            if times > 1 { FigureNote(lang.t("\(times) times", "\(times) vezes")).fixedSize() }
        }
        .opacity(now ? 1 : 0.55)
        .frame(minHeight: 32 * scale.figureScale)
    }

    // MARK: The ruler

    private func x(_ xid: Int) -> CGFloat { CGFloat(xid - HorizonStory.first) * Self.cell * scale.figureScale }

    private func ruler(_ story: HorizonStory, _ moment: HorizonStory.Moment) -> some View {
        let s = scale.figureScale, latest = moment.versions.last!, shift = session == .wroteElsewhere ? 1 : 0
        let line = x(moment.horizon)
        return ZStack(alignment: .topLeading) {
            ForEach(0...20, id: \.self) { version in
                let start = version == 0 ? 0 : version + shift, end = version == 20 ? 22 : version + 1 + shift
                let there = moment.versions.contains(version)
                tile(there: there, born: version <= latest, live: version == latest, removable: (story.ended(version, latest: latest) ?? .max) < moment.horizon)
                    .frame(width: CGFloat(end - start) * Self.cell * s - 2, height: 26 * s)
                    .offset(x: CGFloat(start) * Self.cell * s, y: 24 * s)
            }
            Rectangle().fill(Theme.warn).frame(width: 2, height: 58 * s).offset(x: line - 2, y: 14 * s)
            Text(lang.t("horizon \(moment.horizon)", "horizonte \(moment.horizon)"))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(Theme.warn)
                .fixedSize()
                .frame(width: 0, alignment: line > Self.width * s / 2 ? .trailing : .leading)
                .offset(x: line - 1)
            HStack(spacing: 4) {
                if moment.held != nil {
                    SessionBadge(session: "A", side: 16)
                    FigureNote(lang.t("holds it here", "segura aqui")).fixedSize()
                }
            }
            .frame(width: 0, alignment: line > Self.width * s / 2 ? .trailing : .leading)
            .offset(x: line + (line > Self.width * s / 2 ? -5 : 5) * s, y: 56 * s)
        }
        .frame(width: Self.width * s, height: 78 * s, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Horizon at \(moment.horizon), next transaction \(moment.next)", "Horizonte em \(moment.horizon), próxima transação \(moment.next)"))
    }

    private func tile(there: Bool, born: Bool, live: Bool, removable: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous), tint = TokenPalette.identifier
        return Group {
            if !there {
                shape.strokeBorder(Theme.tertiary.opacity(born ? 0.5 : 0.18), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
            } else if live {
                shape.fill(tint.opacity(0.75))
            } else {
                Stripes(tint: removable ? Theme.tertiary : tint, spacing: 4).clipShape(shape).overlay(shape.strokeBorder((removable ? Theme.tertiary : tint).opacity(0.8)))
            }
        }
    }

    private func reading(_ story: HorizonStory, _ step: Int) -> some View {
        let moment = story.moments[step], count = moment.versions.count
        let act = HorizonStory.acts[step]
        return VStack(spacing: 6) {
            HStack(spacing: 14) {
                FigureKey(swatch: .fill(TokenPalette.identifier.opacity(0.75)), text: lang.t("live", "viva"))
                FigureKey(swatch: .stripes(TokenPalette.identifier), text: lang.t("dead, but held", "morta, mas presa"))
                FigureKey(swatch: .stripes(Theme.tertiary), text: lang.t("can go", "pode sair"))
            }
            FigureTitle(act == .vacuum || act == .vacuumAgain
                ? "tuples: \(moment.removed) removed, \(count) remain, \(count - 1) are dead but not yet removable"
                : lang.t("\(count) \(count == 1 ? "version" : "versions") in the page", "\(count) \(count == 1 ? "versão" : "versões") na página"),
                color: act == .vacuum || act == .vacuumAgain ? (count == 1 ? Theme.pass : Theme.fail) : Theme.text, mono: act == .vacuum || act == .vacuumAgain)
                .multilineTextAlignment(.center)
                .frame(minHeight: 34 * scale.figureScale)
        }
    }

    private func note(_ story: HorizonStory, _ step: Int) -> String {
        switch HorizonStory.acts[step] {
        case .opens:
            return switch session {
            case .readCommitted: lang.t("A read and left the transaction open. In `READ COMMITTED` the snapshot ended with the command: A holds nothing.",
                                        "A leu e deixou a transação aberta. Em `READ COMMITTED` o snapshot acabou junto com o comando: A não segura nada.")
            case .repeatableRead: lang.t("A read, and in `REPEATABLE READ` the snapshot stays until the end. Its `backend_xmin` is 101.",
                                         "A leu, e em `REPEATABLE READ` o snapshot fica até o fim. O `backend_xmin` dela é 101.")
            case .repeatableReadLate: lang.t("A opened the transaction, but a snapshot is only born in the first command. It holds nothing yet.",
                                             "A abriu a transação, mas o snapshot só nasce no primeiro comando. Ela ainda não segura nada.")
            case .wroteElsewhere: lang.t("A never touched `counter`. It wrote to `audit_log`, and its xid, 101, is still running.",
                                         "A nunca tocou em `counter`. Escreveu em `audit_log`, e o xid dela, o 101, continua em andamento.")
            }
        case .tenUpdates:
            return session == .repeatableReadLate
                ? lang.t("Ten updates, and now A reads. The horizon stops at 111: the ten versions from before are of no use to anyone.",
                         "Dez atualizações, e agora A lê. O horizonte para em 111: as dez versões de antes não servem a mais ninguém.")
                : story.moments[step].held == nil
                    ? lang.t("Ten updates, ten dead versions. The horizon walks along with the next transaction.", "Dez atualizações, dez versões mortas. O horizonte anda junto com a próxima transação.")
                    : lang.t("Ten updates, ten dead versions. The horizon did not move.", "Dez atualizações, dez versões mortas. O horizonte não saiu do lugar.")
        case .tenMore: return lang.t("Ten more: 21 versions of a single row.", "Mais dez: 21 versões de uma linha só.")
        case .vacuum:
            return switch session {
            case .readCommitted: lang.t("An open transaction, and `VACUUM` cleaned everything. This one only holds a connection and its locks.",
                                        "Uma transação aberta, e o `VACUUM` limpou tudo. Esta só segura uma conexão e as travas dela.")
            case .repeatableRead: lang.t("`VACUUM` ran and removed nothing. A will only read version 0, but the server keeps everything from its snapshot on.",
                                         "O `VACUUM` rodou e não tirou nada. A só vai ler a versão 0, mas o servidor guarda tudo a partir do snapshot dela.")
            case .repeatableReadLate: lang.t("What died before 111 left. What died afterwards stays.", "O que morreu antes do 111 saiu. O que morreu depois fica.")
            case .wroteElsewhere: lang.t("Nothing left, because of a transaction that never read this table. The horizon belongs to the whole database.",
                                         "Nada saiu, por causa de uma transação que nunca leu esta tabela. O horizonte é do banco inteiro.")
            }
        case .commits: return session == .readCommitted
            ? lang.t("A ends, and nothing changes: it held nothing.", "A termina, e nada muda: ela não segurava nada.")
            : lang.t("A ends, and the horizon jumps to the next transaction. The dead versions are still there.", "A termina, e o horizonte salta para a próxima transação. As versões mortas continuam lá.")
        case .vacuumAgain: return session == .readCommitted
            ? lang.t("The second `VACUUM` had nothing to remove: the first one had already left a single version.", "O segundo `VACUUM` não tinha nada para tirar: o primeiro já tinha deixado uma versão só.")
            : lang.t("Only now is there one version left.", "Só agora sobra uma versão.")
        }
    }
}
