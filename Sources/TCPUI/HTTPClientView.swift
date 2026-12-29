import AppKit
import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

/// HTTP Client: ana sends a request to web through the pocket network, and the screen shows the
/// bytes that went and came back, then the response as a client reads it.
struct HTTPClientView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.pane) private var pane
    @Environment(\.textScale) private var scale

    var body: some View {
        let http = app.httpLab
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(
                    title: app.t("HTTP Client", "Cliente HTTP"),
                    subtitle: app.lab.summary(of: http.scenario),
                    reserving: NetworkLab.Scenario.http.map(app.lab.summary),
                    stacksBelow: 700
                ) { PiecesSwitch() }
                RequestBar()
                if let problem = http.problem {
                    ProblemBox(message: problem)
                } else if let exchange = http.exchange, let crash = exchange.simulation.crash {
                    CrashBox(crash: crash)
                }
                exchangeCards
                if let exchange = http.exchange, exchange.simulation.crash == nil {
                    NetworkFacts(exchange: exchange)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 20)
            .frame(maxWidth: Theme.labMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .task {
            // Back from editing a piece, the last exchange no longer matches "Who served it".
            let unsent = http.exchange == nil && http.problem == nil && http.scenario != .httpCustom
            if unsent || http.isStale { await http.send() }
        }
    }

    /// The request, the response bytes, and the response as ana reads it: three columns in a wide
    /// window, the first two side by side in a medium one, stacked in a narrow column.
    @ViewBuilder private var exchangeCards: some View {
        let http = app.httpLab
        let width = pane.width(upTo: Theme.labMaxWidth, margins: 48)
        let request = RequestCard()
        let response = RawCard(
            title: app.t("Response", "Resposta"),
            raw: http.exchange?.raw.response,
            empty: http.running ? app.t("Waiting for web…", "Esperando web…") : emptyResponse
        )
        let read = http.exchange.flatMap { $0.simulation.crash == nil ? ResponseCard(exchange: $0) : nil }
        if width >= 1100 * scale {
            HStack(alignment: .top, spacing: 14) {
                request.frame(width: width * 0.27)
                response
                if let read {
                    read
                } else if http.exchange == nil {
                    // Holds the place of the third card, so the first two don't shrink when it arrives.
                    Color.clear
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            if width >= 772 {
                HStack(alignment: .top, spacing: 14) { request; response }
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                request
                response
            }
            read
        }
    }

    private var emptyResponse: String {
        guard let exchange = app.httpLab.exchange else {
            return app.t("Send the request to see what comes back.", "Mande o pedido para ver o que volta.")
        }
        if let missing = exchange.request.missingPart(language: app.language) {
            return app.t("Nothing came back: ", "Nada voltou: ") + missing
        }
        if app.httpLab.sentFiles?.isEmpty == false {
            return app.t(
                "Nothing came back before the scenario's time ran out. With My pieces on, one of yours may be stuck: open it and run its tests, or switch to Reference to compare.",
                "Nada voltou antes de o tempo do cenário acabar. Com Minhas peças, uma das suas pode ter travado: abra a peça e rode os testes, ou troque para Referência para comparar."
            )
        }
        return app.t(
            "Nothing came back before the scenario's time ran out.",
            "Nada voltou antes de o tempo do cenário acabar."
        )
    }
}

/// Reference or the student's pieces, the same switch as the Pocket Network.
private struct PiecesSwitch: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.headerIsStacked) private var stacked

    var body: some View {
        @Bindable var lab = app.lab
        Picker(app.t("Pieces", "Peças"), selection: Binding(get: { lab.myPieces }, set: { mine in
            lab.myPieces = mine
            Task { await app.httpLab.send() }
        })) {
            Text(app.t("Reference", "Referência")).tag(false)
            Text(app.t("My pieces", "Minhas peças")).tag(true)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .figureControls(from: stacked ? .small : .regular, rebuilt: true)
        .help(app.t(
            "Run web and the network with the reference pieces or with the ones you wrote",
            "Rodar web e a rede com as peças de referência ou com as que você escreveu"
        ))
    }
}

/// Which request to send, and the Send button.
private struct RequestBar: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                picker
                send
                spinner
                Spacer(minLength: 0)
                viewInNetwork
            }
            VStack(alignment: .leading, spacing: 8) {
                picker
                HStack(spacing: 10) { send; viewInNetwork; spinner }
            }
        }
    }

    private var picker: some View {
        let http = app.httpLab
        return Picker(app.t("Request", "Pedido"), selection: Binding(get: { http.scenario }, set: { http.choose($0) })) {
            ForEach(NetworkLab.Scenario.http) { Text(app.lab.title(of: $0)).tag($0) }
        }
        .fixedSize()
    }

    private var send: some View {
        let http = app.httpLab
        return Button { Task { await http.send() } } label: {
            Label {
                HStack(spacing: 6) {
                    Text(app.t("Send", "Mandar"))
                    KeyHint(keys: "⌘↩")
                }
            } icon: {
                Image(systemName: "paperplane.fill")
            }
        }
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.return, modifiers: .command)
        .disabled(http.running)
        .fixedSize()
    }

    /// Always in place: the bar must not switch arrangement while a request runs.
    private var spinner: some View {
        ProgressView().controlSize(.small)
            .accessibilityLabel(app.t("Sending", "Mandando"))
            .opacity(app.httpLab.running ? 1 : 0)
            .accessibilityHidden(!app.httpLab.running)
    }

    private var viewInNetwork: some View {
        Button { app.httpLab.showInNetwork(); app.route = .network } label: {
            Label(app.t("View in network", "Ver na rede"), systemImage: "point.3.connected.trianglepath.dotted")
        }
        .help(app.t(
            "Follow this request frame by frame in the Pocket Network",
            "Seguir este pedido quadro a quadro na Rede de bolso"
        ))
        .fixedSize()
    }
}

/// The request bytes; for "Your request", an editor where Return becomes CRLF.
private struct RequestCard: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale

    var body: some View {
        let http = app.httpLab
        if http.scenario == .httpCustom {
            @Bindable var http = http
            VStack(alignment: .leading, spacing: 10) {
                CardTitle(title: app.t("Request", "Pedido"), bytes: http.wireRequest.unicodeScalars.count)
                TextEditor(text: $http.draft)
                    .font(.system(size: 13 * scale, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .autocorrectionDisabled()
                    .frame(minHeight: 150)
                    .padding(6)
                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Theme.hairline))
                    .accessibilityLabel(app.t("Request text", "Texto do pedido"))
                Text(app.texts.httpClient.requestHint)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .card()
        } else {
            RawCard(
                title: app.t("Request", "Pedido"),
                raw: http.exchange?.raw.request,
                empty: app.t("Sending…", "Mandando…")
            )
        }
    }
}

private struct CardTitle: View {
    @Environment(\.appLanguage) private var lang
    let title: String
    let bytes: Int?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            LabelText(title)
            Spacer()
            if let bytes {
                Text(lang.many(bytes, "byte", "bytes", "byte", "bytes"))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Theme.secondary)
            }
        }
        // As tall as the status pill in the card beside it.
        .frame(minHeight: 20)
    }
}

/// Raw bytes as they crossed the wire: CR and LF drawn as ␍␊, other bytes outside printable
/// ASCII as \xNN, so the UTF-8 of an accent and the bytes of a PNG are visible as such.
private struct RawCard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let title: String
    let raw: String?
    let empty: String

    static let limit = 3000

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CardTitle(title: title, bytes: raw?.unicodeScalars.count)
            if let raw, !raw.isEmpty {
                Text(Self.render(raw, size: 13 * scale))
                    .lineSpacing(2)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if raw.unicodeScalars.prefix(Self.limit).contains(where: { $0.value > 126 }) {
                    Text(lang.t(
                        "Each \\xNN is one byte outside ASCII, in hexadecimal. In UTF-8 an accented letter takes two, such as \\xC3\\xA1.",
                        "Cada \\xNN é um byte fora do ASCII, em hexadecimal. Em UTF-8 uma letra com acento ocupa dois, como \\xC3\\xA1."
                    ))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
                let extra = raw.unicodeScalars.count - Self.limit
                if extra > 0 {
                    Text(lang.t("… and \(lang.many(extra, "more byte", "more bytes", "byte", "bytes"))",
                                "… e mais \(lang.many(extra, "more byte", "more bytes", "byte", "bytes"))"))
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondary)
                }
            } else {
                Text(empty)
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
    }

    static func render(_ raw: String, size: CGFloat) -> AttributedString {
        var out = AttributedString()
        var plain = ""
        let font = Font.system(size: size, design: .monospaced)

        func flush() {
            guard !plain.isEmpty else { return }
            var run = AttributedString(plain)
            run.font = font
            run.foregroundColor = Theme.text
            out += run
            plain = ""
        }
        func mark(_ text: String) {
            flush()
            var run = AttributedString(text)
            run.font = font
            run.foregroundColor = Theme.tertiary
            out += run
        }

        let scalars = Array(raw.unicodeScalars.prefix(limit))
        var i = 0
        while i < scalars.count {
            let v = scalars[i].value
            if v == 13, i + 1 < scalars.count, scalars[i + 1].value == 10 {
                mark("␍␊")
                plain += "\n"
                i += 2
                continue
            }
            switch v {
            case 10: mark("␊"); plain += "\n"
            case 13: mark("␍")
            case 9: mark("␉")
            case 32..<127: plain.unicodeScalars.append(scalars[i])
            default: mark(String(format: "\\x%02X", v))
            }
            i += 1
        }
        flush()
        return out
    }
}

/// The response as a client reads it: status, fields, and the body by its type.
private struct ResponseCard: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let exchange: HTTPLab.Exchange

    var body: some View {
        let response = exchange.response
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                LabelText(app.t("Read by ana", "Lido por ana"))
                Spacer()
                if let code = response.statusCode {
                    Pill(text: "\(code) \(response.reason)", color: Self.color(code))
                }
            }
            if !response.fields.isEmpty { fields(response.fields) }
            if let problem = response.problem {
                problemLine(problem)
            } else if exchange.request.method == "HEAD" {
                Text(app.t(
                    "No body: a response to HEAD carries the fields GET would get, Content-Length included, and ends at the blank line.",
                    "Sem corpo: a resposta a HEAD traz os campos que GET receberia, Content-Length inclusive, e termina na linha vazia."
                ))
                .font(.callout)
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            if let remark = exchange.request.remark(on: response, language: app.language) {
                Text(remark).font(.callout).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            }
            bodyView(response)
            if !response.trailers.isEmpty {
                LabelText(app.t("Trailers", "Trailers"))
                fields(response.trailers)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
    }

    static func color(_ code: Int) -> Color {
        switch code {
        case 200..<300: Theme.pass
        case 400..<500: Theme.warn
        case 500...: Theme.fail
        default: Theme.secondary
        }
    }

    private func fields(_ list: [HTTPMessage.Field]) -> some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 14, verticalSpacing: 5) {
            ForEach(Array(list.enumerated()), id: \.offset) { _, field in
                GridRow {
                    Text(field.name).foregroundStyle(Theme.secondary)
                    Text(field.value).foregroundStyle(Theme.text).textSelection(.enabled)
                }
            }
        }
        .font(.system(size: 13 * scale, design: .monospaced))
    }

    private func problemLine(_ problem: HTTPMessage.Problem) -> some View {
        let text: String = switch problem {
        case .empty: app.t("No response arrived.", "Nenhuma resposta chegou.")
        case .noEndOfHeaders: app.t("The headers never ended with a blank line.", "Os cabeçalhos não terminaram numa linha vazia.")
        case .shortBody(let expected, let got):
            app.t("The body has \(got) of the \(expected) bytes in Content-Length.", "O corpo tem \(got) dos \(expected) bytes do Content-Length.")
        case .longBody(let expected, let got):
            app.t("\(app.language.many(got, "byte", "bytes", "byte", "bytes")) after the headers, but Content-Length says \(expected).", "\(app.language.many(got, "byte", "bytes", "byte", "bytes")) depois dos cabeçalhos, mas o Content-Length diz \(expected).")
        case .badChunk: app.t("A chunk size is not a hexadecimal number.", "O tamanho de um pedaço não é um número hexadecimal.")
        case .unfinishedChunks: app.t("The chunked body stopped before the zero-size chunk.", "O corpo chunked parou antes do pedaço de tamanho zero.")
        case .bodyAfterHead(let got):
            app.t("A response to HEAD has no body, but \(app.language.many(got, "byte", "bytes", "byte", "bytes")) came after the headers.", "Resposta a HEAD não tem corpo, mas \(got == 1 ? "veio" : "vieram") \(app.language.many(got, "byte", "bytes", "byte", "bytes")) depois dos cabeçalhos.")
        }
        return Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.callout)
            .foregroundStyle(Theme.fail)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func bodyView(_ response: HTTPMessage) -> some View {
        let type = response.field("content-type") ?? ""
        if response.body.isEmpty && response.chunks == nil {
            EmptyView()
        } else if type.hasPrefix("image/"), let image = NSImage(data: response.bodyData) {
            HStack(alignment: .center, spacing: 14) {
                Image(nsImage: image)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 96, height: 96)
                    .accessibilityLabel(app.t("The image web sent", "A imagem que web mandou"))
                Text(app.t(
                    "\(Int(image.size.width)) × \(Int(image.size.height)) px, decoded from the \(response.bodyData.count) bytes of the body.",
                    "\(Int(image.size.width)) × \(Int(image.size.height)) px, decodificada dos \(response.bodyData.count) bytes do corpo."
                ))
                .font(.callout)
                .foregroundStyle(Theme.secondary)
            }
        } else if let chunks = response.chunks {
            VStack(alignment: .leading, spacing: 6) {
                LabelText(app.language.many(chunks.count, "chunk", "chunks", "pedaço", "pedaços"))
                ForEach(Array(chunks.enumerated()), id: \.offset) { _, chunk in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(chunk.sizeLine)
                            .foregroundStyle(Theme.link)
                            .frame(minWidth: 28, alignment: .trailing)
                            .help(app.language.many(chunk.data.unicodeScalars.count, "byte", "bytes", "byte", "bytes"))
                        Text(chunk.data.trimmingCharacters(in: .newlines)).foregroundStyle(Theme.text)
                    }
                    .font(.system(size: 13 * scale, design: .monospaced))
                }
            }
        } else {
            Text(response.bodyText)
                .font(.system(size: 13 * scale, design: .monospaced))
                .foregroundStyle(Theme.text)
                .lineSpacing(2)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        }
    }
}

/// What the exchange cost the network underneath.
private struct NetworkFacts: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let exchange: HTTPLab.Exchange

    var body: some View {
        let sim = exchange.simulation
        let sent = sim.events.filter { $0.kind == .send && ($0.node == "ana" || $0.node == "web") }
            .compactMap { $0.frame.map { sim.frames[$0] } }
        let data = sent.filter { ($0.tcp?.len ?? 0) > 0 }
        let fromWeb = data.filter { $0.ip?.src == "192.168.7.10" && $0.tcp?.retransmit == false }.count
        let retransmitted = data.filter { $0.tcp?.retransmit == true }.count
        let lost = sim.events.filter { $0.kind == .drop }.count
        Label {
            Text(app.t(
                "Underneath: \(sent.count) segments from ana and web, \(fromWeb) of them carrying the response, \(lost) lost, \(retransmitted) retransmitted, \(Numbers.ms(sim.endedAt, language: app.language)) in all.",
                "Por baixo: \(sent.count) segmentos de ana e de web, \(fromWeb) deles com a resposta, \(lost) \(lost == 1 ? "perdido" : "perdidos"), \(retransmitted) \(retransmitted == 1 ? "retransmitido" : "retransmitidos"), \(Numbers.ms(sim.endedAt, language: app.language)) ao todo."
            ))
        } icon: {
            Image(systemName: "point.3.connected.trianglepath.dotted")
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4).monospacedDigit())
        .foregroundStyle(Theme.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// A piece of the student's threw: where, and what.
private struct CrashBox: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let crash: Crash

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(lang.t("A piece threw an exception", "Uma peça lançou uma exceção"), systemImage: "exclamationmark.triangle.fill")
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(Theme.fail)
            Text("\(crash.name): \(crash.message)")
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                .foregroundStyle(Theme.text)
                .textSelection(.enabled)
            if let at = crash.at {
                Text(lang.t("\(at.file).ts, line \(at.line)", "\(at.file).ts, linha \(at.line)") + (at.function.map { " · \($0)" } ?? ""))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(fill: Theme.fail.opacity(0.1))
    }
}

/// HTTP Client inspector: whose pieces served the request, and the application events.
struct HTTPClientInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale

    private static let pieces = ["parseRequestLine", "Headers", "RequestParser", "ResponseWriter", "ChunkedBody", "HTTPConnection"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                LabelText(app.t("HTTP from scratch", "HTTP do zero"))
                Text(app.t("HTTP Client", "Cliente HTTP")).font(Theme.panelTitle(scale))
                MarkdownText(text: app.texts.httpClient.guide, size: 13)
                section(app.t("Who served it", "Quem atendeu")) {
                    ForEach(Self.pieces, id: \.self) { pieceRow($0) }
                    let tcp = app.lab.myPieces ? app.lab.passing.filter { $0.part == Part.tcp.rawValue }.count : 0
                    Text(app.t(
                        "TCP stack underneath: \(tcp) of \(app.book.checkpoints.count) pieces yours.",
                        "Pilha TCP por baixo: \(tcp) de \(app.book.checkpoints.count) peças suas."
                    ))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospacedDigit())
                    .foregroundStyle(Theme.secondary)
                    .padding(.top, 2)
                }
                if let exchange = app.httpLab.exchange {
                    section(app.t("Application events", "Eventos da aplicação")) {
                        ForEach(Array(exchange.simulation.events.filter { $0.kind == .app }.enumerated()), id: \.offset) { _, event in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(Numbers.ms(event.t, language: app.language))
                                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospacedDigit())
                                    .foregroundStyle(Theme.secondary)
                                    .frame(width: 52, alignment: .trailing)
                                Text("\(event.node ?? "") \(event.text ?? "")")
                                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            LabelText(title)
            content()
        }
        .padding(.top, 6)
    }

    private func pieceRow(_ piece: String) -> some View {
        let mine = app.lab.isMine(piece)
        return HStack(spacing: 8) {
            Image(systemName: mine ? "person.crop.circle.fill" : "shippingbox")
                .foregroundStyle(mine ? Theme.link : Theme.tertiary)
                .frame(width: 18)
                .accessibilityHidden(true)
            Text(piece).font(Theme.scaled(12, scale: scale, maxFactor: 1.35, design: .monospaced))
            Spacer()
            Text(mine ? app.t("yours", "sua") : app.t("reference", "referência"))
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                .foregroundStyle(mine ? Theme.link : Theme.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
