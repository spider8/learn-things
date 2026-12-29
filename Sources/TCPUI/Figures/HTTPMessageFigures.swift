import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

/// As figuras de "A requisição por dentro".
enum HTTPMessageFigures: String, FigureGroup {
    case lostResponse = "lost-response"
    case smuggling = "request-smuggling"
    case bodyLength = "body-length"

    var body: some View {
        switch self {
        case .lostResponse: LostResponseFigure()
        case .smuggling: SmugglingFigure()
        case .bodyLength: BodyLengthFigure()
        }
    }
}

// MARK: A resposta que se perdeu

/// O mesmo acidente com três pedidos: repetir um deles compra duas vezes.
private struct LostResponseFigure: View {
    private enum Kind: CaseIterable { case put, post, keyed }

    @Environment(\.appLanguage) private var lang
    @State private var kind = Kind.post

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Request", "Pedido"), selection: $kind, options: [
                (.put, "PUT"), (.post, "POST"), (.keyed, lang.t("POST with a key", "POST com chave")),
            ])
            LanePlayer(lanes: ["ana", "web"], events: events, notes: notes)
                .id(kind)
        }
    }

    private var request: String {
        kind == .put ? lang.t("PUT /orders/7", "PUT /pedidos/7") : lang.t("POST /orders", "POST /pedidos")
    }

    private var detail: String {
        kind == .keyed ? "Idempotency-Key: a1f3" : lang.t("1 book", "1 livro")
    }

    private var events: [LaneEvent] {
        let after = switch kind {
        case .put: lang.t("orders: 7", "pedidos: 7")
        case .post: lang.t("orders: 7 and 8", "pedidos: 7 e 8")
        case .keyed: lang.t("orders: 7", "pedidos: 7")
        }
        return [
            .message(0, from: 0, to: 1, request, detail: detail, tint: TokenPalette.identifier),
            .note(1, at: 1, lang.t("orders: 7", "pedidos: 7"), tint: Theme.pass),
            .message(2, from: 1, to: 0, "201 Created", tint: TokenPalette.type, lost: true),
            .message(3, from: 0, to: 1, lang.t("\(request), again", "\(request), de novo"), detail: detail, tint: TokenPalette.identifier),
            .note(4, at: 1, after, tint: kind == .post ? Theme.fail : Theme.pass),
            .message(5, from: 1, to: 0, kind == .put ? "200 OK" : "201 Created", tint: TokenPalette.type),
        ]
    }

    private var notes: [String] {
        let effect = switch kind {
        case .put: lang.t("Order 7 already exists, and `PUT` says what it must be: the state ends the same.",
                          "O pedido 7 já existe, e o `PUT` diz como ele tem de ficar: o estado termina igual.")
        case .post: lang.t("`POST` says \"create one more\". web cannot know that this is a repeat, and ana buys twice.",
                           "O `POST` diz \"crie mais um\". web não tem como saber que é repetição, e ana compra duas vezes.")
        case .keyed: lang.t("web has seen the key `a1f3`: it creates nothing and sends the first response again.",
                            "web já viu a chave `a1f3`: não cria nada e manda de novo a primeira resposta.")
        }
        let end = switch kind {
        case .put: lang.t("Repeating was safe: that is what **idempotent** means.", "Repetir não fez mal: é isso que quer dizer **idempotente**.")
        case .post: lang.t("That is why a browser asks before sending a form again.", "É por isso que o navegador pergunta antes de reenviar um formulário.")
        case .keyed: lang.t("The key turns a `POST` into something safe to repeat, if the server keeps it.", "A chave torna o `POST` seguro de repetir, desde que o servidor a guarde.")
        }
        return [
            lang.t("ana sends the request.", "ana manda o pedido."),
            lang.t("web does what was asked.", "web faz o que foi pedido."),
            lang.t("The response is lost. To ana, this looks the same as a request that never arrived.",
                   "A resposta se perde. Para ana, é igual a um pedido que nunca chegou."),
            lang.t("With no answer, ana sends it again.", "Sem resposta, ana manda de novo."),
            effect, end,
        ]
    }
}

// MARK: Request smuggling

/// Os mesmos bytes lidos por dois programas, cada um com a sua régua de onde o corpo acaba.
private struct SmugglingFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var attack = Smuggling.Attack.bothFields
    @State private var proxy = Smuggling.Reader.contentLength
    @State private var server = Smuggling.Reader.other
    @State private var strict = false

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Trick", "Truque"), selection: $attack, options: [
                (.bothFields, lang.t("two lengths", "dois tamanhos")),
                (.spaceBeforeColon, lang.t("space before the colon", "espaço antes dos dois-pontos")),
            ])
            TileGrid(minimum: 300) {
                reader(lang.t("What the proxy reads", "O que o proxy lê"), $proxy, strict: false)
                reader(lang.t("What web reads", "O que web lê"), $server, strict: strict)
            }
            Toggle(lang.t("web refuses what is ambiguous", "web recusa o que é ambíguo"), isOn: $strict)
                .toggleStyle(.namedSwitch)
                .controlSize(.small)
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
            FigureNote(verdict(proxy, server, strict: strict), reserving: verdicts, lines: .center)
                .frame(maxWidth: 580)
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: [proxy, server])
        .animation(still ? nil : .smooth(duration: 0.35), value: strict)
        .animation(still ? nil : .smooth(duration: 0.35), value: attack)
    }

    private func reader(_ title: String, _ rule: Binding<Smuggling.Reader>, strict: Bool) -> some View {
        let bytes = Smuggling(attack)
        let spans = bytes.spans(rule.wrappedValue, strict: strict)
        return FigureTile {
            VStack(alignment: .leading, spacing: 10) {
                FigureTitle(title)
                FigurePicker(label: title, selection: rule, options: attack == .bothFields
                    ? [(.contentLength, "Content-Length"), (.other, "chunked")]
                    : [(.contentLength, lang.t("accepts the field", "aceita o campo")), (.other, lang.t("ignores the field", "ignora o campo"))])
                    .disabled(strict)
                tape(bytes, spans)
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(rows(spans).enumerated()), id: \.offset) { _, row in
                        Verdict(symbol: row.symbol, text: row.text, tint: row.tint)
                    }
                }
                // As três linhas do pior caso ficam reservadas: a caixa não muda de altura.
                .frame(minHeight: 66 * scale.figureScale, alignment: .top)
            }
        }
    }

    /// As linhas como elas aparecem: a do contrabando não tem CRLF, e a seguinte cola nela.
    private func tape(_ bytes: Smuggling, _ spans: [Smuggling.Span]) -> some View {
        let cuts = Set(spans.dropFirst().map(\.range.lowerBound))
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(lines(bytes.stream), id: \.start) { line in
                WireLine(bytes: line.text, start: line.start, cuts: cuts) { position in
                    guard let span = spans.first(where: { $0.range.contains(position) }) else { return WireInk() }
                    return WireInk(tint: tint(span.role), strong: span.role == .smuggled, faint: span.role == .refused)
                }
            }
        }
    }

    private func lines(_ stream: String) -> [(start: Int, text: String)] {
        var lines: [(Int, String)] = [], start = 0
        for piece in stream.split(separator: "\r\n", omittingEmptySubsequences: false).dropLast() {
            lines.append((start, piece + "\r\n"))
            start += piece.utf8.count + 2
        }
        return lines
    }

    private func tint(_ role: Smuggling.Role) -> Color {
        switch role {
        case .head: HTTPInk.startLine
        case .body: HTTPInk.body
        case .smuggled: Theme.fail
        case .next: TokenPalette.keyword
        case .refused: Theme.tertiary
        }
    }

    private func rows(_ spans: [Smuggling.Span]) -> [(symbol: String, text: String, tint: Color)] {
        let body = spans.first { $0.role == .body }?.range.count ?? 0
        return spans.compactMap { span in
            switch span.role {
            case .head where spans.contains { $0.role == .refused }: ("xmark.octagon.fill", lang.t("`POST /`: **400**, and the connection closes", "`POST /`: **400**, e a conexão fecha"), Theme.fail)
            case .head: ("1.circle.fill", body == 0 ? lang.t("`POST /`, no body", "`POST /`, sem corpo") : lang.t("`POST /`, a body of \(lang.many(body, "byte", "bytes", "byte", "bytes"))", "`POST /`, corpo de \(lang.many(body, "byte", "bytes", "byte", "bytes"))"), HTTPInk.startLine)
            case .next: ("2.circle.fill", lang.t("`GET /`, the next client's request", "`GET /`, o pedido do cliente seguinte"), TokenPalette.keyword)
            case .smuggled: ("2.circle.fill", lang.t("`GET /admin`, with the next client's request inside the `X` field", "`GET /admin`, com o pedido do cliente seguinte dentro do campo `X`"), Theme.fail)
            case .body, .refused: nil
            }
        }
    }

    private func verdict(_ proxy: Smuggling.Reader, _ server: Smuggling.Reader, strict: Bool) -> String {
        if strict {
            return lang.t("web answers 400 and closes. Nothing after the headers is read, so there is nothing to smuggle.",
                          "web responde 400 e fecha. Nada depois dos cabeçalhos é lido, e não há o que contrabandear.")
        }
        switch (proxy, server) {
        case (.contentLength, .other):
            return lang.t("**They disagree by 24 bytes.** The proxy let through one `POST /`. web saw a `GET /admin` that nobody checked, and it will answer it to the next client.",
                          "**Eles discordam por 24 bytes.** O proxy deixou passar um `POST /`. web viu um `GET /admin` que ninguém conferiu, e vai responder a ele no lugar do cliente seguinte.")
        case (.other, .contentLength):
            return lang.t("**They disagree the other way.** Here the hidden request becomes a body and does no harm, but there is an attack written for this order too.",
                          "**Eles discordam ao contrário.** Aqui o pedido escondido vira corpo e não faz mal, mas há um ataque escrito para esta ordem também.")
        case (.contentLength, .contentLength):
            return lang.t("**They agree.** The 24 bytes are a body for both, and `GET /admin` is just text.",
                          "**Eles concordam.** Os 24 bytes são corpo para os dois, e `GET /admin` é só texto.")
        case (.other, .other):
            return lang.t("**They agree.** The proxy sees the `GET /admin` too, and can apply its rules to it.",
                          "**Eles concordam.** O proxy também vê o `GET /admin` e pode aplicar as regras dele.")
        }
    }

    private var verdicts: [String] {
        Smuggling.Reader.allCases.flatMap { a in Smuggling.Reader.allCases.map { verdict(a, $0, strict: false) } }
    }
}

// MARK: Onde o corpo acaba

/// As perguntas da RFC 9112, seção 6.3, na ordem, com o caminho que os cabeçalhos escolhidos fazem.
private struct BodyLengthFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var message = BodyLength(length: .five)

    var body: some View {
        VStack(spacing: 14) {
            controls
            headers
            path
            Verdict(symbol: symbol(message.path.verdict), text: text(message.path.verdict), tint: tint(message.path.verdict))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .inkBox(tint(message.path.verdict))
        }
        .animation(still ? nil : .smooth(duration: 0.3), value: message)
    }

    private var controls: some View {
        VStack(spacing: 8) {
            FigurePicker(label: lang.t("Message", "Mensagem"), selection: $message.isResponse, options: [
                (false, lang.t("Request", "Pedido")), (true, lang.t("Response", "Resposta")),
            ])
            FlowLayout(spacing: 12) {
                Toggle("chunked", isOn: $message.chunked)
                    .toggleStyle(.checkbox)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                menu("Content-Length", $message.length, [
                    (.none, lang.t("none", "nenhum")), (.five, "5"), (.conflicting, lang.t("5 and 6", "5 e 6")), (.malformed, "5x"),
                ])
                menu("status", $message.answer, [
                    (.ok, "200"), (.noContent, "204"), (.notModified, "304"), (.toHead, lang.t("200 to a HEAD", "200 a um HEAD")),
                ])
                .disabled(!message.isResponse)
                .opacity(message.isResponse ? 1 : 0.5)
            }
        }
    }

    private func menu<Value: Hashable>(_ label: String, _ value: Binding<Value>, _ options: [(Value, String)]) -> some View {
        LabeledControl(label: label) {
            Picker(label, selection: value) { ForEach(options, id: \.0) { Text($0.1).tag($0.0) } }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
                .controlSize(.small)
        }
    }

    /// A mensagem como ela vai no fio, com o lugar de quatro linhas reservado.
    private var headers: some View {
        let status = switch message.answer {
        case .ok, .toHead: "HTTP/1.1 200 OK"
        case .noContent: "HTTP/1.1 204 No Content"
        case .notModified: "HTTP/1.1 304 Not Modified"
        }
        let lines = [message.isResponse ? status : "POST / HTTP/1.1"] + message.fields
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                WireLine(bytes: line + "\r\n") { _ in WireInk(tint: i == 0 ? HTTPInk.startLine : HTTPInk.field) }
            }
        }
        .frame(minHeight: 100 * scale.figureScale, alignment: .top)
    }

    private var path: some View {
        let asked = message.path.asked
        return VStack(alignment: .leading, spacing: 5) {
            ForEach(BodyLength.Question.allCases, id: \.self) { question in
                let answer = asked.first { $0.question == question }?.yes
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Text(verbatim: "\(question.rawValue + 1)")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold))
                        .foregroundStyle(answer == nil ? Theme.tertiary : TokenPalette.identifier)
                    FigureNote(text(question), color: answer == nil ? Theme.tertiary : Theme.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(answer.map { $0 ? lang.t("yes", "sim") : lang.t("no", "não") } ?? "–")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
                        .foregroundStyle(answer == nil ? Theme.tertiary : answer == true ? Theme.pass : Theme.secondary)
                        .frame(width: 27 * scale.figureScale, alignment: .trailing)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .inkBox(asked.last?.question == question ? TokenPalette.identifier : Theme.tertiary, lit: answer != nil)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: 520)
    }

    private func text(_ question: BodyLength.Question) -> String {
        switch question {
        case .neverHasBody: lang.t("A response to `HEAD`, or a 1xx, 204, or 304?", "É resposta a um `HEAD`, ou 1xx, 204 ou 304?")
        case .chunked: lang.t("Is there a `Transfer-Encoding: chunked`?", "Tem `Transfer-Encoding: chunked`?")
        case .length: lang.t("Is there a `Content-Length`?", "Tem `Content-Length`?")
        case .validLength: lang.t("Is it a single, valid number?", "É um número só, e válido?")
        case .response: lang.t("Is it a response?", "É uma resposta?")
        }
    }

    private func text(_ verdict: BodyLength.Verdict) -> String {
        switch verdict {
        case .noBody: lang.t("**No body.** The message ends at the empty line.", "**Sem corpo.** A mensagem acaba na linha vazia.")
        case .untilZeroChunk:
            // Num pedido, os dois campos juntos dão `refuse`, então só uma resposta chega aqui com os dois.
            if message.length == .none {
                lang.t("**Up to the zero-size chunk.** It says the body is over.", "**Até o pedaço de tamanho zero.** Ele diz que o corpo acabou.")
            } else {
                lang.t("**Up to the zero-size chunk.** In a response, the `Content-Length` is ignored.", "**Até o pedaço de tamanho zero.** Numa resposta, o `Content-Length` é ignorado.")
            }
        case .bytes(let count): lang.t("**Exactly \(lang.many(count, "byte", "bytes", "byte", "bytes")).**", "**Exatamente \(lang.many(count, "byte", "bytes", "byte", "bytes")).**")
        case .untilClose: lang.t("**Until the connection closes.** Only a response can end this way.", "**Até a conexão fechar.** Só uma resposta pode acabar assim.")
        case .refuse where message.chunked:
            lang.t("**400, and close.** A request with both fields is an error: each program could stop at a different byte.",
                   "**400, e fecha.** Um pedido com os dois campos é um erro: cada programa poderia parar num byte diferente.")
        case .refuse: lang.t("**400, and close.** Nobody knows where the next request starts.", "**400, e fecha.** Ninguém sabe onde começa o próximo pedido.")
        case .broken: lang.t("**The client throws the response away** and closes.", "**O cliente joga a resposta fora** e fecha.")
        }
    }

    private func symbol(_ verdict: BodyLength.Verdict) -> String {
        switch verdict {
        case .refuse, .broken: "xmark.octagon.fill"
        case .untilClose: "exclamationmark.triangle.fill"
        default: "checkmark.circle.fill"
        }
    }

    private func tint(_ verdict: BodyLength.Verdict) -> Color {
        switch verdict {
        case .refuse, .broken: Theme.fail
        case .untilClose: Theme.warn
        default: Theme.pass
        }
    }
}
