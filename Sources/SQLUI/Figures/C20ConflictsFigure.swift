import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The matrix of the eight modes, read from two commands: the one already running and the one arriving.
struct LockConflictsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var running = LockCommand.update
    @State private var arriving = LockCommand.createIndex

    private static let cell: CGFloat = 21

    private var waits: Bool { arriving.mode.conflicts(with: running.mode) }

    var body: some View {
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 22) { pickers }
                VStack(alignment: .leading, spacing: 8) { pickers }
            }
            matrix
            VStack(spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: waits ? "hourglass" : "checkmark.circle.fill")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                        .accessibilityHidden(true)
                    FigureTitle(waits ? lang.t("the second waits", "o segundo espera") : lang.t("they run together", "os dois convivem"), color: waits ? Theme.fail : Theme.pass)
                }
                .foregroundStyle(waits ? Theme.fail : Theme.pass)
                FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
            }
            .accessibilityElement(children: .combine)
        }
        .animation(still ? nil : .smooth(duration: 0.25), value: [running, arriving])
    }

    @ViewBuilder private var pickers: some View {
        picker(lang.t("is running", "está rodando"), $running)
        picker(lang.t("arrives now", "chega agora"), $arriving)
    }

    private func picker(_ title: String, _ selection: Binding<LockCommand>) -> some View {
        HStack(spacing: 8) {
            FigureNote(title).fixedSize()
            Picker(title, selection: selection) {
                ForEach(LockCommand.allCases, id: \.self) { Text($0.name).tag($0) }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .figureControls()
            .fixedSize()
        }
    }

    // MARK: The matrix

    private var matrix: some View {
        let side = Self.cell * scale.figureScale
        return Grid(horizontalSpacing: 2, verticalSpacing: 2) {
            GridRow {
                Text(lang.t("arrives ↓  running →", "chega ↓  rodando →"))
                    .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .gridColumnAlignment(.trailing)
                    .padding(.trailing, 6)
                ForEach(TableLock.allCases, id: \.self) { mode in
                    number(mode, lit: mode == running.mode).frame(width: side)
                }
            }
            ForEach(TableLock.allCases, id: \.self) { row in
                GridRow {
                    HStack(spacing: 6) {
                        Text(verbatim: row.name)
                            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: row == arriving.mode ? .bold : .regular))
                            .foregroundStyle(row == arriving.mode ? Theme.text : Theme.secondary)
                            .fixedSize()
                        number(row, lit: row == arriving.mode)
                    }
                    .padding(.trailing, 6)
                    ForEach(TableLock.allCases, id: \.self) { column in cell(row, column, side) }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Conflicts between the eight modes, from the weakest to the strongest", "Conflitos entre os oito modos, do mais fraco ao mais forte"))
        .accessibilityValue(lang.t("\(arriving.mode.name) with \(running.mode.name): \(waits ? "conflict" : "no conflict")", "\(arriving.mode.name) com \(running.mode.name): \(waits ? "conflito" : "sem conflito")"))
    }

    private func number(_ mode: TableLock, lit: Bool) -> some View {
        Text("\(mode.rawValue + 1)")
            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
            .foregroundStyle(lit ? Theme.text : Theme.secondary)
            .fixedSize()
    }

    private func cell(_ row: TableLock, _ column: TableLock, _ side: CGFloat) -> some View {
        let conflict = row.conflicts(with: column)
        let chosen = row == arriving.mode && column == running.mode, lined = row == arriving.mode || column == running.mode
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        return Button {
            arriving = arriving.mode == row ? arriving : LockCommand(row)
            running = running.mode == column ? running : LockCommand(column)
        } label: {
            shape.fill(conflict ? Theme.fail.opacity(lined ? 0.42 : 0.18) : Theme.tertiary.opacity(lined ? 0.3 : 0.1))
                .overlay {
                    if conflict {
                        Image(systemName: "xmark")
                            .font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .bold))
                            .foregroundStyle(lined ? Theme.text : Theme.fail)
                    }
                }
                .overlay(shape.strokeBorder(Theme.text, lineWidth: chosen ? 2 : 0))
                .frame(width: side, height: side)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: What to say about the pair

    private var note: String { note(arriving, running) }

    private var notes: [String] {
        LockCommand.allCases.flatMap { a in LockCommand.allCases.map { note(a, $0) } }
    }

    private func note(_ a: LockCommand, _ b: LockCommand) -> String {
        let modes = Set([a.mode, b.mode])
        let asks = lang.t("`\(a.name)` asks for `\(a.mode.name)`", "`\(a.name)` pede `\(a.mode.name)`")
        func pair(_ x: TableLock, _ y: TableLock) -> Bool { modes == Set([x, y]) }
        let why: String = if a.mode.conflicts(with: b.mode) {
            if pair(.accessShare, .accessExclusive) {
                lang.t("It is the only one of the eight that a read does not go with.", "`ACCESS EXCLUSIVE` é o único dos oito que não convive com uma leitura.")
            } else if modes == [.shareUpdateExclusive] {
                lang.t("Maintenance goes with the app, but not with other maintenance on the same table.", "A manutenção convive com a aplicação, mas não com outra manutenção na mesma tabela.")
            } else if pair(.share, .rowExclusive) {
                lang.t("`SHARE` freezes the content of the table: nobody writes while it lasts.", "`SHARE` congela o conteúdo da tabela: enquanto ele dura, ninguém escreve.")
            } else if modes.contains(.accessExclusive) {
                lang.t("`ACCESS EXCLUSIVE` goes with nothing, not even with itself.", "`ACCESS EXCLUSIVE` não convive com nada, nem consigo mesmo.")
            } else if modes == [.shareRowExclusive] {
                lang.t("It is `SHARE` that also keeps out another one like it: one foreign key at a time.", "É um `SHARE` que barra também outro igual a ele: uma chave estrangeira de cada vez.")
            } else if pair(.rowShare, .exclusive) {
                lang.t("`EXCLUSIVE` only lets plain reads through, and `FOR UPDATE` is not one.", "`EXCLUSIVE` só deixa passar leituras comuns, e o `FOR UPDATE` não é uma.")
            } else {
                lang.t("Whoever runs has `\(b.mode.name)`, and the two keep each other out.", "Quem roda tem `\(b.mode.name)`, e os dois se barram.")
            }
        } else {
            if modes == [.rowExclusive] {
                lang.t("The name misleads: it is a table lock, and it goes with itself. Any dispute is over the **row**.", "O nome engana: é uma trava de tabela, e convive consigo mesma. A disputa, se houver, é pela **linha**.")
            } else if modes.isSubset(of: [.rowShare, .rowExclusive]) {
                lang.t("On the table they go together. On the same row, the second waits for the row lock.", "Na tabela os dois convivem. Na mesma linha, o segundo espera pela trava da linha.")
            } else if modes == [.share] {
                lang.t("Two indexes can be built at once: `SHARE` goes with `SHARE`.", "Dois índices podem ser construídos ao mesmo tempo: `SHARE` convive com `SHARE`.")
            } else if modes.contains(.accessShare) {
                lang.t("A read only stops for `ACCESS EXCLUSIVE`.", "Uma leitura só para diante de `ACCESS EXCLUSIVE`.")
            } else if modes.contains(.shareUpdateExclusive) {
                lang.t("It is the maintenance mode: the app goes on reading and writing.", "`SHARE UPDATE EXCLUSIVE` é o modo da manutenção: a aplicação continua lendo e escrevendo.")
            } else {
                lang.t("Whoever runs has `\(b.mode.name)`, and neither keeps the other out.", "Quem roda tem `\(b.mode.name)`, e nenhum barra o outro.")
            }
        }
        return "\(asks). \(why)"
    }
}
