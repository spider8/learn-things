import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// `EvalPlanQual`: the search reads the snapshot, the check reads the new version, and only the
/// candidates cross from one side to the other. The learner changes B's command and the level.
struct RecheckFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var command = RecheckStory.Command.equals
    @State private var level = IsolationLevel.readCommitted

    var body: some View {
        let story = RecheckStory(command, at: level)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("B's command", "Comando de B"), selection: $command, options: [
                    (.equals, "hits = 10"), (.atLeast, "hits >= 10"), (.byID, "WHERE id = 2"), (.withdraw, lang.t("withdrawal", "saque")),
                ])
                FigurePicker(label: lang.t("Level", "Nível"), selection: $level, options: [(.readCommitted, "READ COMMITTED"), (.repeatableRead, "REPEATABLE READ")])
            }
            FigureSteps(notes: RecheckStory.Phase.allCases.map { note(story, $0) }, pace: .milliseconds(2600)) { step in
                let phase = RecheckStory.Phase(rawValue: step)!
                VStack(spacing: 12) {
                    commands(story, phase)
                    board(story, phase)
                }
            }
            .id("\(command.rawValue) \(level.rawValue)")
        }
    }

    // MARK: The two sessions

    private func commands(_ story: RecheckStory, _ phase: RecheckStory.Phase) -> some View {
        let waits = phase == .wait
        return VStack(alignment: .leading, spacing: 6) {
            line("A", command.other, phase < .otherCommits ? lang.t("open", "aberta") : lang.t("committed", "confirmou"), phase < .otherCommits ? Theme.warn : Theme.pass)
            line("B", command.sql, bState(story, phase), waits ? Theme.warn : phase == .result ? (story.fails ? Theme.fail : Theme.text) : Theme.secondary)
                .opacity(phase == .otherWrites ? 0 : 1)
        }
        .frame(maxWidth: 560 * scale.figureScale)
    }

    private func bState(_ story: RecheckStory, _ phase: RecheckStory.Phase) -> String {
        switch phase {
        case .otherWrites: ""
        case .search: lang.t("searches", "procura")
        case .wait: lang.t("waits for A", "espera A")
        case .otherCommits: lang.t("wakes up", "acorda")
        case .recheck: story.fails ? "40001" : lang.t("checks", "confere")
        case .result: story.tag
        }
    }

    private func line(_ session: String, _ sql: String, _ state: String, _ tint: Color) -> some View {
        HStack(spacing: 8) {
            SessionBadge(session: session, side: 18)
            FigureSQL(sql, size: 11.5)
            Spacer(minLength: 6)
            Text(state).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(tint).fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: The snapshot and the new version

    private func board(_ story: RecheckStory, _ phase: RecheckStory.Phase) -> some View {
        let s = scale.figureScale
        return Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            GridRow {
                Color.clear.frame(width: 1, height: 1)
                heading(lang.t("B's picture", "foto de B"), LabTimeline.color(of: "B")).opacity(phase == .otherWrites ? 0 : 1)
                Color.clear.frame(width: 1, height: 1)
                heading(phase < .otherCommits ? lang.t("A's version", "versão de A") : phase == .result && !story.fails ? lang.t("in the end", "no fim") : lang.t("newest version", "versão mais nova"),
                        phase < .otherCommits ? LabTimeline.color(of: "A") : Theme.secondary)
            }
            ForEach(story.lines, id: \.id) { line in
                GridRow {
                    Text("id \(line.id)")
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize()
                    photoTile(line, phase)
                    road(line, story, phase)
                    newTile(line, story, phase)
                }
            }
        }
        .frame(width: 346 * s)
    }

    private func heading(_ text: String, _ tint: Color) -> some View {
        Text(text).font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .medium)).foregroundStyle(tint).fixedSize()
    }

    private func tile(_ value: String, test: String, passes: Bool?, tint: Color, dash: Bool = false, faded: Bool = false, gone: Bool = false, label: String) -> some View {
        let s = scale.figureScale, shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return VStack(spacing: 2) {
            HStack(spacing: 5) {
                Text(command.column).foregroundStyle(Theme.secondary)
                Text(value).fontWeight(.bold).foregroundStyle(Theme.text).strikethrough(gone).contentTransition(.numericText())
                if gone { Image(systemName: "trash").foregroundStyle(Theme.fail) }
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
            HStack(spacing: 4) {
                Text(test.isEmpty ? " " : test).foregroundStyle(Theme.secondary)
                if let passes, !test.isEmpty { Image(systemName: passes ? "checkmark" : "xmark").accessibilityRemoveTraits(.isSelected).foregroundStyle(passes ? Theme.pass : Theme.fail).fontWeight(.bold) }
            }
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
        }
        .fixedSize()
        .frame(maxWidth: .infinity)
        .frame(height: 46 * s)
        .background(tint.opacity(0.12), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.6), style: StrokeStyle(lineWidth: 1.2, dash: dash ? [4, 3] : [])))
        .opacity(faded ? 0.35 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label), \(command.column) \(value)")
        .accessibilityValue(test.isEmpty ? "" : "\(test), \(passes == true ? lang.t("yes", "sim") : lang.t("no", "não"))")
    }

    private func photoTile(_ line: RecheckStory.Line, _ phase: RecheckStory.Phase) -> some View {
        tile("\(line.photo)", test: phase == .otherWrites ? "" : command.test(id: line.id, line.photo), passes: line.candidate, tint: LabTimeline.color(of: "B"),
             faded: phase > .search && !line.candidate, label: lang.t("Row \(line.id) in the picture", "Linha \(line.id) na foto"))
            .opacity(phase == .otherWrites ? 0 : 1)
    }

    private func newTile(_ line: RecheckStory.Line, _ story: RecheckStory, _ phase: RecheckStory.Phase) -> some View {
        let done = phase == .result && line.passes, asked = phase >= .recheck && line.candidate && !story.fails
        return tile("\(done ? line.final ?? line.newest : line.newest)", test: asked ? command.test(id: line.id, line.newest) : "", passes: line.passes,
                    tint: phase < .otherCommits ? LabTimeline.color(of: "A") : Theme.secondary, dash: phase < .otherCommits, gone: done && line.final == nil,
                    label: lang.t("Newest version of row \(line.id)", "Versão mais nova da linha \(line.id)"))
    }

    /// The candidate's path, from the snapshot to the new version. What isn't a candidate has no path.
    private func road(_ line: RecheckStory.Line, _ story: RecheckStory, _ phase: RecheckStory.Phase) -> some View {
        let word: (String, String, Color) = switch phase {
        case .otherWrites: ("", "", .clear)
        case .search: line.candidate ? (lang.t("candidate", "candidata"), "arrow.right", LabTimeline.color(of: "B")) : (lang.t("ruled out", "descartada"), "", Theme.secondary)
        case .wait: line.candidate ? (lang.t("locked", "travada"), "hourglass", Theme.warn) : ("", "", .clear)
        case .otherCommits: line.candidate ? (lang.t("free", "livre"), "arrow.right", LabTimeline.color(of: "B")) : ("", "", .clear)
        case .recheck, .result:
            !line.candidate ? (lang.t("nobody asks", "ninguém confere"), "", Theme.secondary)
                : story.fails ? (lang.t("changed", "mudou"), "xmark", Theme.fail)
                : line.passes ? (lang.t("still fits", "ainda serve"), "arrow.right", Theme.pass) : (lang.t("skips it", "pula"), "xmark", Theme.fail)
        }
        return VStack(spacing: 2) {
            if !word.1.isEmpty { Image(systemName: word.1).font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .bold)).accessibilityHidden(true) }
            Text(word.0.isEmpty ? " " : word.0).font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .medium)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(word.2)
        .frame(width: 66 * scale.figureScale)
    }

    // MARK: As notas

    private func note(_ story: RecheckStory, _ phase: RecheckStory.Phase) -> String {
        let bank = command == .withdraw
        switch phase {
        case .otherWrites:
            return bank
                ? lang.t("A withdraws 80 from an account with 100, and has not committed yet.", "A saca 80 de uma conta com 100, e ainda não confirmou.")
                : lang.t("A adds 1 to every row, and has not committed yet: 9 and 10 become 10 and 11.", "A soma 1 em todas as linhas, e ainda não confirmou: 9 e 10 viram 10 e 11.")
        case .search:
            return bank
                ? lang.t("B searches in its own picture, from before A. There the balance is 100, and the row is a candidate.", "B procura na foto dela, de antes de A. Ali o saldo é 100, e a linha é candidata.")
                : lang.t("B searches in its own picture, from before A. Only row 2 is a candidate; row 1 is ruled out here, for good.", "B procura na foto dela, de antes de A. Só a linha 2 é candidata; a linha 1 é descartada aqui, e não volta.")
        case .wait: return lang.t("The candidate is locked by A. B waits with its list ready: it will not search again.", "A candidata está travada por A. B espera com a lista pronta: não vai procurar de novo.")
        case .otherCommits:
            return bank || command == .byID
                ? lang.t("A commits, and its version becomes the current one. B wakes up.", "A confirma, e a versão dela passa a ser a atual. B acorda.")
                : lang.t("A commits. Row 1 now has 10, but it is no longer on B's list.", "A confirma. A linha 1 agora tem 10, mas já não está na lista de B.")
        case .recheck where story.fails:
            return lang.t("In `REPEATABLE READ` there is no checking against the new version: it is not in the picture. The row changed, and B fails.",
                          "Em `REPEATABLE READ` não há conferência na versão nova: ela não está na foto. A linha mudou, e B cai.")
        case .recheck:
            return switch command {
            case .equals: lang.t("B checks the candidate in the new version: 11 = 10? No, and it skips the row.", "B confere a candidata na versão nova: 11 = 10? Não, e pula a linha.")
            case .atLeast: lang.t("B checks the candidate in the new version: 11 >= 10? Yes.", "B confere a candidata na versão nova: 11 >= 10? Sim.")
            case .byID: lang.t("The condition is on the `id`, which A did not change. The row still fits, and the sum starts from 11.", "A condição é pelo `id`, que A não mudou. A linha ainda serve, e a conta parte do 11.")
            case .withdraw: lang.t("B checks the candidate in the new version: 20 >= 80? No.", "B confere a candidata na versão nova: 20 >= 80? Não.")
            }
        case .result where story.fails:
            return lang.t("An error instead of a strange result. The application repeats the transaction, now with a picture from after A.", "Um erro no lugar de um resultado estranho. A aplicação repete a transação, agora com uma foto de depois de A.")
        case .result:
            return switch command {
            case .equals: lang.t("`DELETE 0`, and a row with 10 is still in the table. B saw neither the state before A nor the one after.", "`DELETE 0`, e uma linha com 10 continua na tabela. B não viu nem o estado de antes de A nem o de depois.")
            case .atLeast: lang.t("`DELETE 1`. Row 1 also has 10 now, and it stayed.", "`DELETE 1`. A linha 1 também tem 10 agora, e ficou.")
            case .byID: lang.t("12: both increments count. This is why `SET hits = hits + 1` is safe.", "12: as duas somas contaram. É por isso que `SET hits = hits + 1` é seguro.")
            case .withdraw: lang.t("`UPDATE 0`: the second withdrawal did not happen. A guard on the row itself is checked again, and it works.", "`UPDATE 0`: o segundo saque não aconteceu. Uma guarda na própria linha é conferida de novo, e funciona.")
            }
        }
    }
}
