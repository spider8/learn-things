import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Os comandos que uma sessão manda e o que ela segura quando fica parada depois do último.
struct IdleSessionFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var session = IdleSession()

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Isolation level", "Nível de isolamento"), selection: Binding { session.level } set: { session = IdleSession(level: $0) },
                         options: IdleSession.Level.allCases.map { ($0, $0.rawValue) })
            FlowLayout(spacing: 6) {
                ForEach(IdleSession.Command.allCases, id: \.self) { command in
                    Button { change { $0.send(command) } } label: { Text(command.rawValue).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced)) }
                        .disabled(!session.allows(command))
                }
                Button(lang.t("Start over", "Recomeçar")) { change { $0 = IdleSession(level: $0.level) } }
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .disabled(session.log.isEmpty)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            panel
            FigureNote(note(session.answer), reserving: longest, lines: .center)
                .frame(maxWidth: 560)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    private func change(_ edit: (inout IdleSession) -> Void) { withAnimation(still ? nil : .smooth(duration: 0.3)) { edit(&session) } }

    // MARK: o painel

    private var tint: Color {
        switch session.state {
        case .idle: Theme.secondary
        case .inTransaction: TokenPalette.identifier
        case .aborted: Theme.fail
        }
    }

    private var panel: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text(String(session.state.rawValue))
                    .font(Theme.scaled(17, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                    .foregroundStyle(tint)
                    .contentTransition(.numericText())
                    .frame(width: 32 * scale.figureScale, height: 32 * scale.figureScale)
                    .background(tint.opacity(0.18), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    FigureTitle(session.state.name, color: tint, mono: true)
                    FigureNote(session.log.isEmpty ? lang.t("no command yet", "nenhum comando ainda") : session.log.suffix(5).map { "`\($0.rawValue)`" }.joined(separator: " · "))
                        .lineLimit(1)
                }
            }
            .accessibilityElement(children: .combine)
            Divider()
            hold(lang.t("Lock on `produtos`", "Trava em `produtos`"), value: session.locks.last,
                 effect: lang.t("an `ALTER TABLE` waits", "um `ALTER TABLE` espera"))
            hold("xid", value: session.xids == 0 ? nil : session.xids == 1 ? "1" : lang.t("\(session.xids), counting the savepoint's", "\(session.xids), contando o do savepoint"),
                 effect: lang.t("whoever wants the same row waits", "quem quer a mesma linha espera"), active: session.locks.contains("RowExclusiveLock"))
            hold("snapshot", value: session.snapshot ? lang.t("the one of the first command", "o do primeiro comando") : nil,
                 effect: lang.t("the next command sees the same data", "o próximo comando vê os mesmos dados"))
            hold(lang.t("Horizon of `VACUUM`", "Horizonte do `VACUUM`"), value: session.holdsHorizon ? lang.t("held", "preso") : nil,
                 effect: lang.t("dead rows pile up in the whole database", "linhas mortas se acumulam no banco inteiro"))
        }
        .padding(14)
        .frame(maxWidth: 480 * scale.figureScale, alignment: .leading)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.5)))
    }

    private func hold(_ name: String, value: String?, effect: String, active: Bool = true) -> some View {
        let held = value != nil
        return HStack(alignment: .top, spacing: 8) {
            Image(systemName: held ? "lock.fill" : "circle.dotted")
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .foregroundStyle(held ? Theme.warn : Theme.tertiary)
                .frame(width: 18 * scale.figureScale)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    FigureNote(name, color: held ? Theme.text : Theme.secondary).fixedSize()
                    Spacer(minLength: 6)
                    Text(value ?? lang.t("nothing", "nada"))
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: held ? .semibold : .regular))
                        .foregroundStyle(held ? Theme.text : Theme.secondary)
                        .multilineTextAlignment(.trailing)
                }
                FigureNote(effect).opacity(held && active ? 1 : 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name.replacing("`", with: ""))
        .accessibilityValue(held ? value! + (active ? ", " + effect.replacing("`", with: "") : "") : lang.t("nothing", "nada"))
    }

    // MARK: textos

    private var longest: [String] {
        [.none, .begun, .alone(.select), .alone(.fail), .ran(.select), .ran(.update), .failed(whole: true), .failed(whole: false), .refused, .saved, .restored, .ended, .undone].map(note)
    }

    private func note(_ answer: IdleSession.Answer) -> String {
        switch answer {
        case .none:
            lang.t("Send commands and look at what stays held while the session waits for the next one.",
                   "Mande comandos e olhe o que fica preso enquanto a sessão espera o próximo.")
        case .begun:
            lang.t("`BEGIN` alone holds nothing: no table, no xid, no snapshot. It is the first command that begins to take things.",
                   "O `BEGIN` sozinho não prende nada: nem tabela, nem xid, nem snapshot. Quem começa a pegar é o primeiro comando.")
        case .alone(.fail):
            lang.t("It failed, and its own transaction was undone. Outside a block, an error leaves nothing behind.",
                   "Falhou, e a transação só dele foi desfeita. Fora de um bloco, um erro não deixa nada para trás.")
        case .alone:
            lang.t("Without `BEGIN`, the command had a transaction of its own, which ended with it. The session went back to holding nothing.",
                   "Sem `BEGIN`, o comando teve uma transação só dele, que acabou junto. A sessão voltou a não segurar nada.")
        case .ran(.select):
            session.level == .readCommitted
                ? lang.t("The lock on the table stays until the end of the transaction. The snapshot doesn't: in `READ COMMITTED`, each command takes a new one.",
                         "A trava da tabela fica até o fim da transação. O snapshot, não: em `READ COMMITTED`, cada comando tira um novo.")
                : lang.t("Besides the lock, the snapshot stays: every command until the end will use it, and `VACUUM` keeps the versions it can see.",
                         "Além da trava, fica o snapshot: todo comando até o fim vai usá-lo, e o `VACUUM` guarda as versões que ele vê.")
        case .ran:
            lang.t("Now there is an xid, and with it the horizon of `VACUUM` is held at any level. The new version of the row waits for the end.",
                   "Agora há um xid, e com ele o horizonte do `VACUUM` fica preso em qualquer nível. A versão nova da linha espera o fim.")
        case .failed(whole: true):
            lang.t("The session is stuck in the block, but it already let go of everything: the transaction was undone at the moment of the error.",
                   "A sessão está presa no bloco, mas já soltou tudo: a transação foi desfeita na hora do erro.")
        case .failed(whole: false):
            lang.t("Only what came after the savepoint was undone. What the transaction took before it stays held while the session waits.",
                   "Só o que veio depois do savepoint foi desfeito. O que a transação pegou antes dele continua preso enquanto a sessão espera.")
        case .refused:
            lang.t("`25P02`: the command was refused without running. The way out is `ROLLBACK`, or `ROLLBACK TO` if there is a savepoint.",
                   "`25P02`: o comando foi recusado sem rodar. A saída é o `ROLLBACK`, ou o `ROLLBACK TO`, se houver savepoint.")
        case .saved:
            lang.t("A savepoint opens a subtransaction, and it only gets an xid if it writes.",
                   "O savepoint abre uma subtransação, que só ganha um xid se escrever.")
        case .restored:
            lang.t("Back to the savepoint: what was taken after it is released, and the transaction accepts commands again.",
                   "De volta ao savepoint: o que foi pego depois dele é solto, e a transação volta a aceitar comandos.")
        case .ended:
            lang.t("`COMMIT` releases everything at once, and whoever was waiting moves on.",
                   "O `COMMIT` solta tudo de uma vez, e quem esperava anda.")
        case .undone:
            lang.t("Everything released, and nothing was saved. A `COMMIT` in an aborted transaction also ends like this.",
                   "Tudo solto, e nada foi gravado. Um `COMMIT` numa transação abortada também acaba assim.")
        }
    }
}
