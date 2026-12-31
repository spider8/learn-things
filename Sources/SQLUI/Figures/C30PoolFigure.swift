import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Three clients sharing two real connections, and what one of them leaves on the connection it returns.
struct PoolFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var mode = PoolRun.Mode.transaction
    @State private var command = PoolRun.Command.set

    var body: some View {
        let run = PoolRun(mode, command)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: "pool_mode", selection: $mode, options: [(.transaction, "transaction"), (.session, "session")])
                FigurePicker(label: lang.t("What client A runs", "O que o cliente A roda"), selection: $command, options: PoolRun.Command.allCases.map { ($0, $0.sql) })
            }
            FigureSteps(notes: run.frames.map(note), pace: .milliseconds(2800)) { step in
                PoolStage(frame: run.frames[step], command: command, inTransaction: run.frames[step].phase == .ran)
            }
            .id([AnyHashable(mode), command])
        }
    }

    private func note(_ frame: PoolRun.Frame) -> String {
        let kept = command.survivesCommit
        switch frame.phase {
        case .idle:
            return mode == .transaction
                ? lang.t("Three clients connected to PgBouncer, and only two real connections. In `transaction`, a client holds one of them only between `BEGIN` and `COMMIT`.",
                         "Três clientes ligados ao PgBouncer, e só duas conexões reais. Em `transaction`, um cliente só segura uma delas entre o `BEGIN` e o `COMMIT`.")
                : lang.t("Three clients and two real connections. In `session`, whoever gets one keeps it until disconnecting.",
                         "Três clientes e duas conexões reais. Em `session`, quem pega uma fica com ela até se desconectar.")
        case .ran:
            return mode == .transaction
                ? lang.t("Client A opens a transaction, gets connection 1 and runs `\(command.sql)`.", "O cliente A abre uma transação, recebe a conexão 1 e roda `\(command.sql)`.")
                : lang.t("A and B took the two connections. C waits, even if the other two do nothing.", "A e B pegaram as duas conexões. C espera, mesmo que os outros dois não façam nada.")
        case .committed:
            return kept
                ? lang.t("`COMMIT`. The connection goes back to the pool **with what was left on it**. In this mode nobody cleans it.", "`COMMIT`. A conexão volta ao pool **com o que sobrou nela**. Neste modo ninguém a limpa.")
                : lang.t("`COMMIT`. The effect only lasted for the transaction, and the connection goes back to the pool clean.", "`COMMIT`. O efeito só valia na transação, e a conexão volta limpa ao pool.")
        case .handedOver: return inherited
        case .returned: return comeback
        case .waiting:
            return lang.t("`COMMIT`, and A stays on the same connection. What it left there is its own, and nothing leaks. The price is that C is still waiting.",
                          "`COMMIT`, e A continua na mesma conexão. O que deixou ali é dele, e nada vaza. O preço é que C continua esperando.")
        case .released:
            return lang.t("A disconnects. PgBouncer runs `DISCARD ALL`, and only then hands the clean connection to C.", "A se desconecta. O PgBouncer roda `DISCARD ALL`, e só então entrega a conexão limpa a C.")
        }
    }

    /// What client B finds.
    private var inherited: String {
        switch command {
        case .set: lang.t("Client B gets connection 1 and sorts with 256 MB per operation, without having asked. A leaked `statement_timeout` or `lock_timeout` would be worse: it would cancel B's queries.",
                          "O cliente B recebe a conexão 1 e ordena com 256 MB por operação, sem ter pedido. Um `statement_timeout` ou um `lock_timeout` esquecido seria pior: cancelaria consultas de B.")
        case .lock: lang.t("Client B carries A's lock without knowing. Whoever asks for lock 42 on another connection waits.", "O cliente B carrega a trava de A sem saber. Quem pedir a trava 42 em outra conexão espera.")
        case .prepare: lang.t("Client B gets connection 1 with a `search` it never prepared. If it prepares one with the same name, it fails with `42P05`.",
                              "O cliente B recebe a conexão 1 com uma `search` que nunca preparou. Se preparar outra com o mesmo nome, falha com `42P05`.")
        case .listen: lang.t("The notifications for A arrive on a connection that now serves B. A never sees them.", "As notificações de A chegam numa conexão que agora serve a B. A nunca as vê.")
        case .temp: lang.t("Client B finds a table that isn't its own. If it creates another `draft`, it fails with `42P07`.", "O cliente B acha uma tabela que não é dele. Se criar outra `draft`, falha com `42P07`.")
        case .setLocal, .xactLock: lang.t("Client B gets connection 1 as if it were new. That's why behind a pooler only the transaction forms are used.",
                                          "O cliente B recebe a conexão 1 como se fosse nova. É por isso que atrás de um pooler só se usam as formas que duram uma transação.")
        }
    }

    /// What client A finds when it comes back.
    private var comeback: String {
        switch command {
        case .set: lang.t("A comes back, gets connection 2 and reads `\(command.answer)`: its own setting stayed with somebody else.", "A volta, recebe a conexão 2 e lê `\(command.answer)`: a configuração dele ficou com outro.")
        case .setLocal: lang.t("A comes back on connection 2 and reads `\(command.answer)`, as it would on any other. It has to repeat the `SET LOCAL` in each transaction.",
                               "A volta na conexão 2 e lê `\(command.answer)`, como leria em qualquer outra. Ele tem de repetir o `SET LOCAL` em cada transação.")
        case .lock: lang.t("A comes back to release it, but on connection 2. `pg_advisory_unlock(42)` returns `false`, and the lock **stays held**.",
                           "A volta para soltar a trava, mas na conexão 2. `pg_advisory_unlock(42)` devolve `false`, e a trava **continua presa**.")
        case .xactLock: lang.t("A comes back on connection 2 and can take the lock again: it was released at the `COMMIT`.", "A volta na conexão 2 e consegue pegar a trava de novo: ela foi solta no `COMMIT`.")
        case .prepare: lang.t("A comes back on connection 2, and `EXECUTE search` fails with `26000`. `max_prepared_statements` doesn't help here: it only tracks those of the protocol.",
                              "A volta na conexão 2, e `EXECUTE search` falha com `26000`. O `max_prepared_statements` não ajuda aqui: ele só rastreia os do protocolo.")
        case .listen: lang.t("On connection 2 A isn't listening to anything. A worker that uses `LISTEN` needs a direct connection, without the pooler.",
                             "Na conexão 2, A não está ouvindo nada. Um worker que usa `LISTEN` precisa de uma conexão direta, sem o pooler.")
        case .temp: lang.t("A comes back on connection 2, and its table doesn't exist: `42P01`. With `ON COMMIT DROP`, at least nothing would be left behind.",
                           "A volta na conexão 2, e a tabela dele não existe: `42P01`. Com `ON COMMIT DROP`, pelo menos não sobraria nada.")
        }
    }
}

private struct PoolStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var width: CGFloat = 560
    let frame: PoolRun.Frame
    let command: PoolRun.Command
    let inTransaction: Bool

    private var k: CGFloat { scale.figureScale }
    private var clientWidth: CGFloat { 92 * k }
    private var serverWidth: CGFloat { min(190 * k, width * 0.5) }

    private func client(_ i: Int) -> CGRect { CGRect(x: 0, y: CGFloat(i) * 60 * k + 4, width: clientWidth, height: 44 * k) }
    private func server(_ i: Int) -> CGRect { CGRect(x: width - serverWidth, y: CGFloat(i) * 92 * k + 4, width: serverWidth, height: 72 * k) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<3, id: \.self) { i in
                if let at = frame.holders.firstIndex(of: i) {
                    Tie(from: CGPoint(x: client(i).maxX, y: client(i).midY), to: CGPoint(x: server(at).minX, y: server(at).midY), sideways: true)
                        .stroke(tint(i), lineWidth: 2.5).transition(.opacity)
                }
            }
            bouncer
            ForEach(0..<3, id: \.self) { clientCard($0).framed(client($0)) }
            ForEach(0..<2, id: \.self) { serverCard($0).framed(server($0)) }
        }
        .frame(maxWidth: 560 * k)
        .frame(height: 180 * k)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func tint(_ client: Int) -> Color { [TokenPalette.identifier, TokenPalette.type, TokenPalette.keyword][client] }

    private var bouncer: some View {
        let left = clientWidth, right = width - serverWidth
        return RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.panel).overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Theme.hairline))
            .overlay {
                Text(verbatim: "PgBouncer").font(.system(size: max(11 * k, Theme.minimumSize), weight: .semibold)).foregroundStyle(Theme.secondary)
                    .fixedSize().rotationEffect(.degrees(-90))
            }
            .framed(CGRect(x: (left + right) / 2 - 12 * k, y: 4, width: 24 * k, height: 164 * k))
    }

    private func clientCard(_ i: Int) -> some View {
        let waiting = frame.waiting.contains(i), on = frame.holders.contains(i), shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return VStack(spacing: 1) {
            Text(verbatim: lang.t("client", "cliente") + " " + ["A", "B", "C"][i]).font(.system(size: max(12 * k, 11), weight: .semibold)).foregroundStyle(tint(i))
            Text(waiting ? lang.t("waiting", "espera") : on ? lang.t("being served", "atendido") : lang.t("idle", "ocioso"))
                .font(.system(size: max(10.5 * k, Theme.minimumSize))).foregroundStyle(waiting ? Theme.warn : Theme.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(tint(i).opacity(on ? 0.2 : 0.06), in: shape)
        .overlay(shape.strokeBorder(waiting ? Theme.warn : tint(i).opacity(on ? 0.9 : 0.35), style: StrokeStyle(lineWidth: 1, dash: waiting ? [3, 3] : [])))
        .accessibilityElement(children: .combine)
    }

    private func serverCard(_ i: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous), holder = frame.holders[i]
        let tried = i == 1 && frame.phase == .returned
        let broken = tried && command.survivesCommit
        return VStack(spacing: 5) {
            Text(verbatim: lang.t("connection", "conexão") + " \(i + 1)").font(.system(size: max(12 * k, 11), weight: .semibold))
            if i == 0, let carried = frame.carried {
                pill(carried, frame.foreign || frame.phase == .committed ? Theme.fail : TokenPalette.identifier)
            } else if tried {
                pill(lang.t("answers ", "responde ") + command.answer, broken ? Theme.fail : Theme.pass)
            } else {
                Text(lang.t("clean", "limpa")).font(.system(size: max(11 * k, Theme.minimumSize))).foregroundStyle(Theme.tertiary).frame(height: 22 * k)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background((holder.map(tint) ?? Theme.secondary).opacity(holder == nil ? 0.05 : 0.12), in: shape)
        .overlay(shape.strokeBorder(holder.map(tint) ?? Theme.hairline))
        .accessibilityElement(children: .combine)
    }

    private func pill(_ text: String, _ color: Color) -> some View {
        Text(verbatim: text)
            .font(.system(size: max(11 * k, Theme.minimumSize), weight: .semibold, design: .monospaced))
            .foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.92)
            .padding(.horizontal, 7).frame(height: 22 * k)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(color.opacity(0.6)))
            .padding(.horizontal, 4)
            .transition(.opacity.combined(with: .scale(scale: 0.8)))
    }
}
