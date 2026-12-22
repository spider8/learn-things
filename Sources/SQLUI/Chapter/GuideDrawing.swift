import LearnCore
import LearnUI
import SwiftUI

/// As figuras do guia que o app desenha: cada caso é o id que um bloco `drawing` cita. Entram no
/// guia por `drawings`, em `tools/sql/native.mjs`.
enum GuideDrawing: String, View, CaseIterable {
    case extendedProtocol = "extended-protocol"

    var body: some View {
        switch self {
        case .extendedProtocol: ExtendedProtocolFigure()
        }
    }
}

/// O cartão de uma figura desenhada pelo app, com o mesmo cabeçalho e a mesma legenda das em SVG.
struct GuideDrawingView: View {
    let id: String
    let number: Int?
    let title: String
    let caption: String

    var body: some View {
        TitledCard {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                FigureHeading(number: number, title: title)
            }
        } content: {
            VStack(alignment: .leading, spacing: 14) {
                GuideDrawing(rawValue: id)
                FigureCaption(html: caption)
            }
        }
    }
}

/// Uma consulta com parâmetro: as cinco mensagens do cliente e, na cor de cada uma, o que o
/// servidor responde.
private struct ExtendedProtocolFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let parse = TokenPalette.identifier, bind = TokenPalette.keyword, describe = TokenPalette.type
        let execute = TokenPalette.number, sync = TokenPalette.op
        LaneDiagram(lanes: [lang.t("Client", "Cliente"), lang.t("Server", "Servidor")], events: [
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
        ])
        // O diagrama tampa as raias, por trás do texto, com a cor da caixa.
        .well()
    }

    private func answer(_ message: String) -> String { lang.t("answers \(message)", "responde ao \(message)") }
}
