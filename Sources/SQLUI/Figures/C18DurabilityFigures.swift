import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The path of a `COMMIT`: the value of `synchronous_commit` only changes when the "ok" comes, and
/// the step where the server crashes says what is left.
struct CommitDurabilityFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var setting = CommitStory.Setting.on

    var body: some View {
        let story = CommitStory(setting)
        VStack(spacing: 14) {
            FigurePicker(label: "synchronous_commit", selection: $setting, options: CommitStory.Setting.allCases.map { ($0, $0.rawValue) })
            FigureSteps(notes: story.events.map { note($0) }, pace: .milliseconds(2000)) { step in
                VStack(spacing: 14) {
                    LaneDiagram(lanes: [lang.t("Client", "Cliente"), lang.t("Server", "Servidor"), lang.t("Disk", "Disco"), lang.t("Replica", "Réplica")],
                                events: story.events.enumerated().map { event($1, id: $0) }, reached: step)
                        .frame(maxWidth: 620)
                    VStack(spacing: 6) {
                        FigureTitle(lang.t("If the server crashes now, this transaction", "Se o servidor cair agora, esta transação"), color: Theme.secondary)
                        FlowLayout(spacing: 8) {
                            fate(lang.t("after restarting", "depois de reiniciar"), story.afterRestart(at: step), answered: story.answered(at: step))
                            fate(lang.t("promoting the replica", "promovendo a réplica"), story.afterFailover(at: step), answered: story.answered(at: step))
                        }
                    }
                }
            }
            .id(setting)
        }
    }

    private func fate(_ title: String, _ fate: CommitStory.Fate, answered: Bool) -> some View {
        let bad = fate == .lost && answered
        let word = fate == .kept ? lang.t("is there", "existe") : bad ? lang.t("is gone, and the client heard \"ok\"", "some, e o cliente ouviu \"ok\"") : lang.t("is gone, with no \"ok\"", "some, sem \"ok\"")
        let tint = fate == .kept ? Theme.pass : bad ? Theme.fail : Theme.secondary
        return HStack(spacing: 6) {
            Image(systemName: fate == .kept ? "checkmark.circle.fill" : bad ? "xmark.circle.fill" : "circle.dashed").accessibilityRemoveTraits(.isSelected).foregroundStyle(tint)
            Text(title).foregroundStyle(Theme.secondary)
            Text(word).fontWeight(.semibold).foregroundStyle(tint)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func event(_ event: CommitStory.Event, id: Int) -> LaneEvent {
        switch event {
        case .asked: .message(id, from: 0, to: 1, "COMMIT")
        case .logged: .note(id, at: 1, lang.t("record in memory", "registro na memória"))
        case .synced: .message(id, from: 1, to: 2, "WAL + fsync")
        case .replicaWrote: .message(id, from: 1, to: 3, "WAL", detail: lang.t("write", "escreve"))
        case .replicaSynced: .note(id, at: 3, "fsync")
        case .replicaApplied: .note(id, at: 3, lang.t("applies", "aplica"))
        case .answered: .message(id, from: 1, to: 0, "ok", tint: Theme.pass)
        }
    }

    private func note(_ event: CommitStory.Event) -> String {
        switch event {
        case .asked: lang.t("The client asks for the `COMMIT` and waits for the answer.", "O cliente pede o `COMMIT` e espera a resposta.")
        case .logged: lang.t("The commit record enters the WAL, still in the server's memory.", "O registro de commit entra no WAL, ainda na memória do servidor.")
        case .synced: lang.t("The WAL up to that record reaches the disk. From here on, a restart brings the transaction back.", "O WAL até esse registro chega ao disco. Daqui em diante, um restart traz a transação de volta.")
        case .replicaWrote: lang.t("The replica receives the WAL and hands it to its operating system. Now it survives the loss of the primary.", "A réplica recebe o WAL e o entrega ao sistema operacional dela. Agora sobrevive à perda do primário.")
        case .replicaSynced: lang.t("The WAL is on the replica's disk too: it survives even if both machines lose power.", "O WAL está também no disco da réplica: sobrevive mesmo que as duas máquinas percam a energia.")
        case .replicaApplied: lang.t("The replica replays the record. A query there now sees the change.", "A réplica reaplica o registro. Uma consulta nela já enxerga a mudança.")
        case .answered:
            switch setting {
            case .off: lang.t("The \"ok\" comes before the disk. For up to 600 ms, a crash takes a commit the client believes in.", "O \"ok\" sai antes do disco. Por até 600 ms, uma queda leva um commit em que o cliente acredita.")
            case .local: lang.t("The \"ok\" comes after the local `fsync`. The replica may still be behind.", "O \"ok\" sai depois do `fsync` local. A réplica ainda pode estar atrás.")
            case .remoteWrite: lang.t("The \"ok\" waits for the replica to write. Only both falling together would lose it.", "O \"ok\" espera a réplica escrever. Só a queda das duas juntas o perderia.")
            case .on: lang.t("The \"ok\" waits for the replica's `fsync`. With no synchronous replica, it comes right after the local one.", "O \"ok\" espera o `fsync` da réplica. Sem réplica síncrona, sai logo depois do local.")
            case .remoteApply: lang.t("The \"ok\" is the last thing: whoever reads from the replica after it sees the change.", "O \"ok\" é a última coisa: quem lê na réplica depois dele vê a mudança.")
            }
        }
    }
}

/// The savepoint stack and the rows with the xid of whoever wrote them. Nothing leaves the table:
/// `ROLLBACK TO` only changes who is seen.
struct SavepointStackFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var stack = Self.opening
    @State private var marks = 2

    private static let names = ["Davi", "Eva", "Fábio", "Gina", "Hugo", "Iara"]
    private static var opening: SavepointStack {
        var stack = SavepointStack()
        stack.insert("Davi")
        stack.savepoint("s1")
        stack.insert("Eva")
        stack.savepoint("s2")
        stack.insert("Fábio")
        return stack
    }

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 22) { levels; rows }
                VStack(spacing: 14) { levels; rows }
            }
            FigureSQL(stack.log.last.map { $0 + ";" } ?? " ", size: 12)
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
            FlowLayout(spacing: 8) {
                Button("INSERT") { change { $0.insert(Self.names[$0.rows.count]) } }.disabled(stack.rows.count == Self.names.count)
                Button("SAVEPOINT s\(marks + 1)") {
                    change { $0.savepoint("s\(marks + 1)") }
                    marks += 1
                }
                .disabled(stack.levels.count == 4)
                Button(lang.t("Start over", "Recomeçar")) {
                    change { $0 = Self.opening }
                    marks = 2
                }
            }
            .buttonStyle(.bordered)
            .figureControls()
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            .frame(maxWidth: 420 * s)
        }
    }

    private func change(_ edit: (inout SavepointStack) -> Void) {
        withAnimation(still ? nil : .smooth(duration: 0.35)) { edit(&stack) }
    }

    /// The levels grow upward, like the stack.
    private var levels: some View {
        let s = scale.figureScale
        return VStack(alignment: .leading, spacing: 5) {
            FigureTitle(lang.t("Savepoints", "Savepoints"), color: Theme.secondary)
            Spacer(minLength: 0)
            ForEach(stack.levels.indices.reversed(), id: \.self) { level($0) }
        }
        .frame(width: 340 * s, height: 176 * s)
    }

    private func level(_ index: Int) -> some View {
        let s = scale.figureScale, level = stack.levels[index], tint = tint(level.xid)
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return HStack(spacing: 8) {
            FigureTitle(level.savepoint ?? "BEGIN", mono: true).fixedSize()
            Text(level.xid.map { "xid \($0)" } ?? lang.t("no xid yet", "ainda sem xid"))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                .foregroundStyle(level.xid == nil ? Theme.secondary : tint)
                .fixedSize()
            Spacer(minLength: 4)
            if let name = level.savepoint {
                Button("ROLLBACK TO") { change { $0.rollback(to: name) } }
                    .accessibilityLabel("ROLLBACK TO \(name)")
                Button("RELEASE") { change { $0.release(name) } }
                    .accessibilityLabel("RELEASE \(name)")
            }
        }
        .buttonStyle(.bordered)
        .figureControls(from: .mini)
        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
        .padding(.horizontal, 10)
        .frame(height: 32 * s)
        .background(tint.opacity(0.12), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.6)))
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    private var rows: some View {
        let s = scale.figureScale
        return VStack(alignment: .leading, spacing: 4) {
            FigureTitle(lang.t("Rows in the table", "Linhas na tabela"), color: Theme.secondary)
            ForEach(Self.names.indices, id: \.self) { i in
                let row = i < stack.rows.count ? stack.rows[i] : nil
                HStack(spacing: 8) {
                    if let row {
                        Text(row.name).foregroundStyle(Theme.text).strikethrough(row.aborted)
                        Spacer(minLength: 4)
                        Text(verbatim: "xmin \(row.xmin)").monospaced().foregroundStyle(row.aborted ? Theme.fail : tint(row.xmin))
                        Image(systemName: row.aborted ? "eye.slash" : "eye").foregroundStyle(row.aborted ? Theme.secondary : Theme.text)
                            .frame(width: 18 * s)
                    }
                }
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                .padding(.horizontal, 8)
                .frame(width: 220 * s, height: 20 * s)
                .opacity(row?.aborted == true ? 0.5 : 1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: row.map { "\($0.name), xmin \($0.xmin), \($0.aborted ? lang.t("aborted", "abortada") : lang.t("visible", "visível"))" } ?? ""))
                .accessibilityHidden(row == nil)
            }
        }
    }

    private func tint(_ xid: Int?) -> Color {
        let palette = [TokenPalette.identifier, TokenPalette.type, TokenPalette.op, TokenPalette.string, TokenPalette.number, TokenPalette.keyword]
        return xid.map { palette[($0 - 2_249) % palette.count] } ?? Theme.secondary
    }

    private var notes: [String] {
        [lang.t("Each savepoint that writes gets an xid of its own, and its rows carry it in the `xmin`. Go back to one and see who stops being seen.",
                "Cada savepoint que escreve ganha um xid próprio, e as linhas dele o levam no `xmin`. Volte para um e veja quem deixa de ser visto."),
         lang.t("Nothing left the table. The xids from that point on were marked as aborted, and their rows are no longer seen. The savepoint itself is still there.",
                "Nada saiu da tabela. Os xids dali em diante foram marcados como abortados, e as linhas deles não são mais vistas. O savepoint continua lá."),
         lang.t("A new savepoint, with no xid: it only gets one if it writes.", "Um savepoint novo, sem xid: ele só ganha um se escrever."),
         lang.t("The row carries the xid of the level on top of the stack.", "A linha leva o xid do nível do topo da pilha."),
         lang.t("The mark is gone and the rows stay. They now depend on the level below: going back to it undoes them too.",
                "A marca saiu e as linhas ficam. Agora dependem do nível de baixo: voltar a ele desfaz essas também.")]
    }

    private var note: String {
        guard stack != Self.opening, let last = stack.log.last else { return notes[0] }
        return last.hasPrefix("ROLLBACK") ? notes[1] : last.hasPrefix("SAVEPOINT") ? notes[2] : last.hasPrefix("INSERT") ? notes[3] : notes[4]
    }
}

/// The `position` index as a line of slots. Each row moves one slot, and the picker says when
/// someone asks whether there are two in the same one.
struct UniqueCheckFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var check = UniqueCheckStory.Check.row

    var body: some View {
        let story = UniqueCheckStory(check)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("When to check", "Quando checar"), selection: $check, options: [
                (.row, lang.t("At each row", "A cada linha")), (.statement, lang.t("End of the statement", "Fim do comando")), (.commit, lang.t("At the commit", "No commit")),
            ])
            FigureSteps(notes: story.moments.map(note), pace: .milliseconds(1600)) { step in
                VStack(spacing: 10) {
                    FigureSQL("UPDATE … SET position = position + 1", size: 12)
                    slots(story.moments[step])
                }
            }
            .id(check)
        }
    }

    private func slots(_ moment: UniqueCheckStory.Moment) -> some View {
        let s = scale.figureScale, wide = 64 * s, tall = 28 * s
        let failed = if case .failed = moment.phase { true } else { false }
        return ZStack(alignment: .topLeading) {
            ForEach(1...5, id: \.self) { slot in
                let doubled = moment.doubled.contains(slot), shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
                VStack {
                    Spacer()
                    Text("\(slot)").font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                        .foregroundStyle(doubled ? (failed ? Theme.fail : Theme.warn) : Theme.secondary)
                        .padding(.bottom, 5)
                }
                .frame(width: wide, height: 92 * s)
                .background((doubled ? (failed ? Theme.fail : Theme.warn) : Theme.secondary).opacity(doubled ? 0.16 : 0.06), in: shape)
                .overlay(shape.strokeBorder(doubled ? (failed ? Theme.fail : Theme.warn) : Theme.hairline))
                .offset(x: CGFloat(slot - 1) * (wide + 6 * s))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(lang.t("Position \(slot)", "Posição \(slot)"))
                .accessibilityValue(zip(UniqueCheckStory.names, moment.positions).filter { $0.1 == slot }.map(\.0).joined(separator: ", "))
            }
            ForEach(UniqueCheckStory.names.indices, id: \.self) { i in
                let position = moment.positions[i], moved = position == i + 2
                Text(UniqueCheckStory.names[i])
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .frame(width: wide - 8 * s, height: tall)
                    .background(TokenPalette.identifier.opacity(moved ? 0.34 : 0.16), in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
                    .offset(x: CGFloat(position - 1) * (wide + 6 * s) + 4 * s, y: (moved ? 4 : 34) * s)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: 5 * wide + 24 * s, height: 92 * s, alignment: .topLeading)
    }

    private func note(_ moment: UniqueCheckStory.Moment) -> String {
        let names = UniqueCheckStory.names
        switch moment.phase {
        case .start: return lang.t("Four rows, one per position. The `UPDATE` moves one at a time.", "Quatro linhas, uma por posição. O `UPDATE` move uma de cada vez.")
        case .failed(let i):
            return lang.t("\(names[i]) reaches position \(i + 2), where \(names[i + 1]) still is. The check is at each row, and the `UPDATE` stops here: `23505`.",
                          "\(names[i]) chega à posição \(i + 2), onde \(names[i + 1]) ainda está. A checagem é a cada linha, e o `UPDATE` para aqui: `23505`.")
        case .row(let i) where i < 3:
            return lang.t("\(names[i]) moves. There are two rows in \(i + 2), and nobody asks yet.", "\(names[i]) anda. Há duas linhas na \(i + 2), e ninguém pergunta ainda.")
        case .row(let i): return lang.t("\(names[i]) moves, and the repetition is gone.", "\(names[i]) anda, e a repetição some.")
        case .statementEnd:
            return check == .statement
                ? lang.t("The statement ends, and only now is the check made: no position repeats. It passes.", "O comando termina, e só agora vem a checagem: nenhuma posição se repete. Passa.")
                : lang.t("The statement ends, and still nobody asks. Another one could still fix a repetition.", "O comando termina, e ninguém pergunta ainda. Outro comando poderia desfazer uma repetição.")
        case .commit: return lang.t("The check comes at the `COMMIT`. If a position repeated, the whole transaction would be undone here.", "A checagem vem no `COMMIT`. Se uma posição se repetisse, a transação inteira seria desfeita aqui.")
        }
    }
}
