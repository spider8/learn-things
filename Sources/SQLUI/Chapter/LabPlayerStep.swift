import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// Uma linha da gravação: o passo tN, o SQL na coluna da sessão que o rodou, o que aconteceu
/// (resultado, erro ou espera por lock) e a nota. Depois do primeiro passo, os que ainda não
/// rodaram ficam apagados; antes dele, o roteiro inteiro se lê.
struct LabStepRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let index: Int
    let step: LabRecording.Step
    let recording: LabRecording
    /// Índice do passo atual; -1 antes de começar.
    let current: Int
    /// Uma coluna só: cada passo diz de que sessão é.
    let stacked: Bool

    private var revealed: Bool { index <= current }
    private var isCurrent: Bool { index == current }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: LabTimeline.gap) {
                badge
                if stacked {
                    cell
                } else {
                    ForEach(recording.sessions, id: \.self) { s in
                        if s == step.s {
                            cell
                        } else {
                            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                        }
                    }
                }
            }
            if revealed, !step.note.isEmpty {
                Text(step.note)
                    .font(.system(size: 13 * scale))
                    .foregroundStyle(isCurrent ? Theme.prose : Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, LabTimeline.badgeWidth + LabTimeline.gap)
            }
            if isCurrent { observed.padding(.leading, LabTimeline.badgeWidth + LabTimeline.gap) }
        }
        .opacity(revealed || current < 0 ? 1 : 0.6)
    }

    private var badge: some View {
        Text("t\(index + 1)")
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .foregroundStyle(isCurrent ? Color.white : (revealed ? Theme.text : Theme.secondary))
            .frame(width: LabTimeline.badgeWidth, height: 22)
            .background(isCurrent ? Theme.accent : Theme.track, in: Capsule())
            .padding(.top, 6)
    }

    private var cell: some View {
        VStack(alignment: .leading, spacing: 8) {
            if stacked { LabTimeline.label(step.s, lang) }
            Text(CodePalette.attributed(step.sql, size: 12 * scale))
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if revealed { outcome }
        }
        .well()
        .overlay(
            RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
                .strokeBorder(isCurrent ? LabTimeline.color(of: step.s).opacity(0.6) : Theme.hairline)
        )
    }

    /// Bloqueado até o passo `completedAfter` (sem ele, até o fim da gravação).
    private var blockedNow: Bool {
        guard step.wasBlocked == true else { return false }
        return step.completedAfter.map { current < $0 } ?? true
    }

    @ViewBuilder private var outcome: some View {
        if blockedNow {
            let on = recording.steps[current].waiting.first { $0.who == step.s }?.on ?? []
            Pill(
                text: on.isEmpty
                    ? lang.t("waiting for lock…", "aguardando lock…")
                    : lang.t("waiting for lock held by \(on.joined(separator: ", "))…", "aguardando lock de \(on.joined(separator: ", "))…"),
                color: Theme.warn,
                symbol: "lock.fill"
            )
        } else {
            VStack(alignment: .leading, spacing: 6) {
                if step.wasBlocked == true, let after = step.completedAfter {
                    Pill(text: lang.t("unblocked at t\(after + 1)", "desbloqueada em t\(after + 1)"), color: Theme.link, symbol: "lock.open.fill")
                }
                if step.status == "error" {
                    ErrorBox(error: step.pgError)
                } else if let result = step.result, !result.fields.isEmpty {
                    ResultGrid(result: result, maxRows: 12)
                } else {
                    Pill(text: step.command ?? "ok", color: Theme.pass, symbol: "checkmark")
                }
            }
        }
    }

    /// O que uma conexão fora das sessões vê depois deste passo, e quem espera quem.
    @ViewBuilder private var observed: some View {
        let waits = step.waiting
        if step.observe?.fields.isEmpty == false || !waits.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    LabelText(observedTitle, lines: 2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    ForEach(waits, id: \.who) { w in
                        Pill(
                            text: lang.t("\(w.who) waits on \(w.on.joined(separator: ", "))", "\(w.who) espera \(w.on.joined(separator: ", "))"),
                            color: Theme.warn,
                            symbol: "hourglass"
                        )
                    }
                }
                if let o = step.observe, !o.fields.isEmpty {
                    ResultGrid(result: PGResult(fields: o.fields, rows: o.rows, command: o.command ?? ""), maxRows: 20)
                }
            }
            .well()
            .transition(.opacity)
        }
    }

    /// Só as tabelas mostram o estado confirmado: locks, sessões e páginas aparecem antes do COMMIT.
    private var observedTitle: String {
        let columns = Set(step.observe?.fields.map(\.name) ?? [])
        if !columns.isDisjoint(with: ["granted", "concedido"]) {
            return lang.t("Locks seen by another connection", "Locks vistos por outra conexão")
        }
        if columns.isEmpty || !columns.isDisjoint(with: ["lp", "state", "versions_in_heap"]) {
            return lang.t("Seen by another connection", "Visto por outra conexão")
        }
        return lang.t("Committed state seen by another connection", "Estado confirmado visto por outra conexão")
    }
}

extension LabRecording.Step {
    /// Sessões esperando por lock logo depois deste passo ("B espera A").
    fileprivate var waiting: [(who: String, on: [String])] {
        (waits ?? []).compactMap { w in
            guard let who = w["who"]?.string else { return nil }
            let on = w["on"]?.array?.compactMap(\.string) ?? []
            return on.isEmpty ? nil : (who, on)
        }
    }

    fileprivate var pgError: PGError {
        PGError(
            code: error?["code"]?.string,
            message: error?.string ?? error?["message"]?.string ?? "erro",
            detail: error?["detail"]?.string,
            hint: error?["hint"]?.string
        )
    }
}
