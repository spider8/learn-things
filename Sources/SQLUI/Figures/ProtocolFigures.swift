import LearnCore
import LearnUI
import SwiftUI

/// Capítulo 21: o caminho de uma query.
enum ProtocolFigures: String, FigureGroup {
    case extendedProtocol = "extended-protocol"

    var body: some View {
        switch self {
        case .extendedProtocol: ExtendedProtocolFigure()
        }
    }
}

/// Uma consulta com parâmetro, mensagem a mensagem: as cinco do cliente e, na cor de cada uma, o que
/// o servidor responde.
private struct ExtendedProtocolFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let parse = TokenPalette.identifier, bind = TokenPalette.keyword, describe = TokenPalette.type
        let execute = TokenPalette.number, sync = TokenPalette.op
        LanePlayer(lanes: [lang.t("Client", "Cliente"), lang.t("Server", "Servidor")], events: [
            .message(0, from: 0, to: 1, "Parse", detail: "`SELECT nome FROM produtos WHERE id = $1`", tint: parse),
            .message(1, from: 0, to: 1, "Bind", detail: lang.t("`$1` = `3`, in text or binary format", "`$1` = `3`, em formato texto ou binário"), tint: bind),
            .message(2, from: 0, to: 1, "Describe", detail: "portal `\"\"`", tint: describe),
            .message(3, from: 0, to: 1, "Execute", detail: lang.t("portal `\"\"`, `max_rows` = `0`: all the rows", "portal `\"\"`, `max_rows` = `0`: todas as linhas"), tint: execute),
            .message(4, from: 0, to: 1, "Sync", tint: sync),
            .message(5, from: 1, to: 0, "ParseComplete", detail: answer("Parse"), tint: parse),
            .message(6, from: 1, to: 0, "BindComplete", detail: answer("Bind"), tint: bind),
            .message(7, from: 1, to: 0, "RowDescription", detail: answer("Describe"), tint: describe),
            .message(8, from: 1, to: 0, "DataRow", detail: answer("Execute"), tint: execute),
            .message(9, from: 1, to: 0, "CommandComplete", detail: answer("Execute"), tint: execute),
            .message(10, from: 1, to: 0, "ReadyForQuery('I')", detail: answer("Sync"), tint: sync),
        ], notes: [
            lang.t("The text goes once, with a hole at `$1`. The server parses it and keeps the prepared statement.",
                   "O texto vai uma vez, com um buraco no `$1`. O servidor o analisa e guarda o statement preparado."),
            lang.t("The value travels apart from the text, so it is never read as SQL. Statement plus values make a **portal**.",
                   "O valor viaja separado do texto, e por isso nunca é lido como SQL. O statement com os valores forma um **portal**."),
            lang.t("The client asks which columns the portal will return, before any row exists.",
                   "O cliente pergunta que colunas o portal vai devolver, antes de existir qualquer linha."),
            lang.t("Only now the plan runs. A `max_rows` above 0 would stop at that many rows and leave the portal open.",
                   "Só agora o plano roda. Um `max_rows` acima de 0 pararia nessa quantidade e deixaria o portal aberto."),
            lang.t("**Sync** closes the group and asks for the answers. All five messages fit in one trip.",
                   "O **Sync** fecha o grupo e pede as respostas. As cinco mensagens cabem numa viagem só."),
            lang.t("The answers come in the order of the questions, each in the color of the message it answers.",
                   "As respostas vêm na ordem das perguntas, cada uma na cor da mensagem a que responde."),
            lang.t("The parameter was accepted: its type matched the `int4` that Parse declared.",
                   "O parâmetro foi aceito: o tipo bateu com o `int4` que o Parse declarou."),
            lang.t("The names and types of the columns, answering Describe.", "Os nomes e os tipos das colunas, em resposta ao Describe."),
            lang.t("One `DataRow` per row. Here `id` is unique, so there is one at most.", "Um `DataRow` por linha. Aqui o `id` é único, então vem no máximo um."),
            lang.t("The portal ran to the end, and says how many rows it returned.", "O portal chegou ao fim, e diz quantas linhas devolveu."),
            lang.t("`I` means idle: no transaction is open, and the connection takes another query.",
                   "`I` quer dizer ociosa: nenhuma transação aberta, e a conexão aceita outra consulta."),
        ])
    }

    private func answer(_ message: String) -> String { lang.t("answers \(message)", "responde ao \(message)") }
}
