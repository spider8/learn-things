import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The charge that loses its response: where it failed, and what the second attempt does.
struct RetryFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var trouble = RetryRun.Trouble.afterCommit
    @State private var withKey = false

    var body: some View {
        let run = RetryRun(trouble, withKey: withKey)
        let lanes = trouble == .race ? ["API 1", lang.t("database", "banco"), "API 2"] : [lang.t("client", "cliente"), "API", lang.t("database", "banco")]
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("What goes wrong", "O que dá errado"), selection: $trouble, options: [
                    (.beforeInsert, lang.t("drops before INSERT", "cai antes do INSERT")), (.beforeCommit, lang.t("before COMMIT", "antes do COMMIT")),
                    (.afterCommit, lang.t("after COMMIT", "depois do COMMIT")), (.race, lang.t("two at once", "dois ao mesmo tempo")),
                ])
                FlagChip(name: lang.t("idempotency key", "chave de idempotência"), isOn: $withKey, tint: Theme.pass)
            }
            FigureSteps(notes: run.steps.map { note($0.act) }, pace: .milliseconds(2600)) { step in
                VStack(spacing: 12) {
                    LaneDiagram(lanes: lanes, events: run.steps.indices.map { event($0, run.steps[$0].act) }, reached: step)
                    ValueChip(name: lang.t("charges in the database", "cobranças no banco"), value: "\(run.steps[step].charges)",
                              tint: [Theme.secondary, Theme.pass, Theme.fail][run.steps[step].charges])
                }
            }
            .id([AnyHashable(trouble), withKey])
        }
    }

    private var conflict: String { withKey ? "INSERT … ON CONFLICT DO NOTHING" : "INSERT" }

    private func event(_ id: Int, _ act: RetryRun.Act) -> LaneEvent {
        let race = trouble == .race, db = race ? 1 : 2, api = race ? 0 : 1
        switch act {
        case .request:
            return race ? .note(id, at: 0, lang.t("receives a request", "recebe um pedido"), detail: withKey ? "req-1" : nil)
                : .message(id, from: 0, to: 1, "POST /cobrancas", detail: withKey ? "Idempotency-Key: req-1" : nil)
        case .secondRequest: return .note(id, at: 2, lang.t("receives the same one", "recebe o mesmo"), detail: withKey ? "req-1" : nil)
        case .insert: return .message(id, from: api, to: db, "BEGIN; INSERT")
        case .insertLost: return .message(id, from: 1, to: 2, "BEGIN; INSERT", tint: Theme.fail, lost: true)
        case .undone: return .note(id, at: 2, lang.t("the connection drops: ROLLBACK", "a conexão cai: ROLLBACK"), tint: Theme.fail)
        case .commit: return .message(id, from: api, to: db, "COMMIT", tint: Theme.pass)
        case .replyLost: return .message(id, from: 2, to: 1, lang.t("COMMIT done", "COMMIT feito"), tint: Theme.fail, lost: true)
        case .unknown: return .message(id, from: 1, to: 0, "503", detail: lang.t("connection lost", "conexão perdida"), tint: Theme.warn)
        case .retry: return .message(id, from: 0, to: 1, lang.t("POST again", "POST de novo"), detail: withKey ? "Idempotency-Key: req-1" : nil)
        case .insertAgain: return .message(id, from: race ? 2 : 1, to: db, "BEGIN; INSERT")
        case .conflict: return .message(id, from: 2, to: 1, lang.t("INSERT: 0 rows", "INSERT: 0 linhas"), detail: lang.t("the row already exists", "a linha já existe"), tint: Theme.pass)
        case .commitAgain: return .message(id, from: 1, to: 2, "COMMIT", tint: run(act))
        case .commitSecond: return .message(id, from: 2, to: 1, "COMMIT", tint: Theme.fail)
        case .answer: return .message(id, from: 1, to: 0, "200", tint: Theme.pass)
        case .waits: return .message(id, from: 2, to: 1, "INSERT … req-1", detail: lang.t("waits for API 1", "espera a API 1"), tint: Theme.warn)
        case .emptyHanded: return .message(id, from: 1, to: 2, lang.t("0 rows", "0 linhas"), tint: Theme.warn)
        case .rereads: return .message(id, from: 2, to: 1, "SELECT … req-1", detail: lang.t("1 row", "1 linha"), tint: Theme.pass)
        }
    }

    private func run(_: RetryRun.Act) -> Color { trouble == .afterCommit ? Theme.fail : Theme.pass }

    private func note(_ act: RetryRun.Act) -> String {
        switch act {
        case .request:
            return trouble == .race
                ? lang.t("The same click arrives twice, on two servers of the API.", "O mesmo clique chega duas vezes, em dois servidores da API.")
                : withKey ? lang.t("The client generates one key per intention, and will send the same one if it has to repeat.", "O cliente gera uma chave por intenção, e vai mandar a mesma se tiver de repetir.")
                : lang.t("The client asks for a charge. Nothing in the request identifies it.", "O cliente pede uma cobrança. Nada no pedido a identifica.")
        case .secondRequest: return lang.t("The second one arrives before the first confirms.", "O segundo chega antes de o primeiro confirmar.")
        case .insert: return lang.t("The row exists only for this transaction. Nobody else sees it before the `COMMIT`.", "A linha só existe para esta transação. Ninguém mais a vê antes do `COMMIT`.")
        case .insertLost: return lang.t("The connection drops, and the database never receives the command.", "A conexão cai, e o banco nunca recebe o comando.")
        case .undone: return lang.t("Without a `COMMIT`, PostgreSQL undoes the transaction of the connection that dropped.", "Sem `COMMIT`, o PostgreSQL desfaz a transação da conexão que caiu.")
        case .commit: return trouble == .race && withKey
            ? lang.t("The `COMMIT` of the first one releases the second from the wait on the unique index.", "O `COMMIT` do primeiro solta o segundo da espera no índice único.")
            : lang.t("The row is recorded. From here on, the money was charged.", "A linha está gravada. Daqui em diante, o dinheiro foi cobrado.")
        case .replyLost: return lang.t("The database confirmed, but the answer is lost on the way.", "O banco confirmou, mas a resposta se perde no caminho.")
        case .unknown: return lang.t("The API sees **the same error** in the three cuts. It cannot tell whether the database recorded it.", "A API vê **o mesmo erro** nos três cortes. Ela não sabe se o banco gravou.")
        case .retry: return lang.t("The client doesn't know either, and tries again.", "O cliente também não sabe, e tenta de novo.")
        case .insertAgain:
            return trouble == .race ? lang.t("Without a unique key, the database sees two different charges, and no one waits.", "Sem uma chave única, o banco vê duas cobranças diferentes, e ninguém espera.")
                : trouble == .afterCommit ? lang.t("For the database this is a new charge: nothing links it to the first.", "Para o banco, esta é uma cobrança nova: nada a liga à primeira.")
                : lang.t("The first attempt left nothing behind, so this one inserts.", "A primeira tentativa não deixou nada, e esta insere.")
        case .conflict: return lang.t("The unique index finds `req-1`. `ON CONFLICT DO NOTHING` inserts nothing, and the API reads the charge that already existed.",
                                      "O índice único acha a `req-1`. O `ON CONFLICT DO NOTHING` não insere nada, e a API lê a cobrança que já existia.")
        case .commitAgain: return trouble == .afterCommit
            ? lang.t("**Two charges** for one purchase. The retry that saved the other two cases caused this one.", "**Duas cobranças** para uma compra. A repetição que salvou os outros dois casos causou este.")
            : lang.t("One charge. Repeating was the right thing here, but the API had no way to know it.", "Uma cobrança. Repetir era o certo aqui, mas a API não tinha como saber.")
        case .commitSecond: return lang.t("**Two charges** for one click, and neither API saw an error.", "**Duas cobranças** para um clique, e nenhuma das APIs viu um erro.")
        case .answer: return trouble == .afterCommit && withKey
            ? lang.t("The client gets the same answer as if the first had arrived. One charge.", "O cliente recebe a mesma resposta que teria recebido na primeira. Uma cobrança.")
            : trouble == .afterCommit ? lang.t("The client sees success and doesn't know it paid twice.", "O cliente vê sucesso e não sabe que pagou duas vezes.")
            : lang.t("One request, one charge.", "Um pedido, uma cobrança.")
        case .waits: return lang.t("The unique index already has a `req-1` that hasn't been confirmed. The second one has to wait to know whether it counts.",
                                   "O índice único já tem uma `req-1` ainda não confirmada. O segundo precisa esperar para saber se ela vale.")
        case .emptyHanded: return lang.t("It inserted nothing, and the `SELECT` in the same command uses a snapshot from before the `COMMIT`: **zero rows**.",
                                         "Ele não inseriu nada, e o `SELECT` do mesmo comando usa um snapshot de antes do `COMMIT`: **zero linhas**.")
        case .rereads: return lang.t("A new command takes a new snapshot and finds the row. Both APIs answer with the same charge.", "Um comando novo tira um snapshot novo e acha a linha. As duas APIs respondem com a mesma cobrança.")
        }
    }
}
