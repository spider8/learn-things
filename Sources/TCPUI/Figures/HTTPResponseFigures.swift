import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

/// The figures of "Responses and status", and the panel one of the `chunked` checkpoint, which is
/// the same, smaller.
enum HTTPResponseFigures: String, FigureGroup {
    case responseEnd = "response-end"
    case chunkedStream = "chunked-stream"
    case chunkedPanel = "chunked-panel"
    case keepAlive = "keep-alive"

    var body: some View {
        switch self {
        case .responseEnd: ResponseEndFigure()
        case .chunkedStream: ChunkedFigure(sizes: [5, 26, 255])
        case .chunkedPanel: ChunkedFigure(sizes: [5, 26])
        case .keepAlive: KeepAliveFigure()
        }
    }
}

// MARK: Where the response ends

/// The same response in the three ways, and the connection that drops wherever the learner wants.
private struct ResponseEndFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    /// From 0 to 12, the body bytes that arrived before the drop; 13 is the whole response, with no drop.
    @State private var point = 7

    var body: some View {
        let whole = point > 12, got = min(point, 12)
        VStack(spacing: 14) {
            HTTPSlider(label: lang.t("the connection drops after", "a conexão cai depois de"), value: $point, range: 0...13,
                       text: whole ? lang.t("everything: it closes normally", "tudo: fecha normal") : lang.t("\(got) of 12", "\(got) de 12"),
                       widest: lang.t("everything: it closes normally", "tudo: fecha normal"))
            VStack(spacing: 10) {
                ForEach(ResponseTape.allCases, id: \.self) { tape in row(tape, got: got, whole: whole) }
            }
        }
        .animation(still ? nil : .smooth(duration: 0.25), value: point)
    }

    private func row(_ tape: ResponseTape, got: Int, whole: Bool) -> some View {
        let verdict = tape.verdict(got: got, whole: whole)
        let arrived = tape.arrived(got: got, whole: whole)
        return FigureTile(tint: tint(verdict)) {
            VStack(alignment: .leading, spacing: 8) {
                FigureTitle(tape.fields, color: HTTPInk.field, mono: true)
                WireLine(bytes: tape.wire, cuts: whole ? [] : [arrived]) { position in
                    position < arrived
                        ? WireInk(tint: isBody(position, tape) ? HTTPInk.body : HTTPInk.lineEnd)
                        : WireInk(faint: true)
                }
                Verdict(symbol: symbol(verdict), text: text(verdict), tint: tint(verdict), reserving: allTexts)
            }
        }
    }

    private func isBody(_ position: Int, _ tape: ResponseTape) -> Bool {
        var at = 0
        for part in tape.parts {
            at += part.bytes.utf8.count
            if position < at { return part.isBody }
        }
        return false
    }

    private func text(_ verdict: ResponseTape.Verdict) -> String {
        switch verdict {
        case .complete: lang.t("The client: \"complete\", and it is right.", "O cliente: \"completa\", e está certo.")
        case .short(let got, let total): lang.t("The client: \"I got \(got) of \(total): incomplete\".", "O cliente: \"recebi \(got) de \(total): incompleta\".")
        case .unfinished: lang.t("The client: \"the zero chunk is missing: incomplete\". How much is missing, it cannot tell.",
                                 "O cliente: \"faltou o pedaço zero: incompleta\". Quanto falta, ele não sabe.")
        case .deceived(let got): lang.t("The client: \"it closed, so it is complete\". It is wrong: \(lang.many(12 - got, "byte is", "bytes are", "byte", "bytes")) missing.",
                                        "O cliente: \"fechou, então está completa\". Está errado: \(got == 11 ? "falta" : "faltam") \(lang.many(12 - got, "byte", "bytes", "byte", "bytes")).")
        }
    }

    private var allTexts: [String] { [ResponseTape.Verdict.complete, .short(got: 11, of: 12), .unfinished, .deceived(got: 1)].map(text) }

    private func symbol(_ verdict: ResponseTape.Verdict) -> String {
        switch verdict {
        case .complete: "checkmark.circle.fill"
        case .short, .unfinished: "exclamationmark.circle.fill"
        case .deceived: "xmark.octagon.fill"
        }
    }

    private func tint(_ verdict: ResponseTape.Verdict) -> Color {
        switch verdict {
        case .complete: Theme.pass
        case .short, .unfinished: Theme.warn
        case .deceived: Theme.fail
        }
    }
}

// MARK: Chunked

/// The chunks the learner sends, each with its size in hexadecimal in front.
private struct ChunkedFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var sizes: [Int]
    @State private var ended = false
    private static let limit = 5

    init(sizes: [Int]) { _sizes = State(initialValue: sizes) }

    var body: some View {
        let tape = ChunkTape(sizes, ended: ended)
        VStack(spacing: 14) {
            FlowLayout(spacing: 7) {
                ForEach([5, 26, 255, 256, 0], id: \.self) { size in
                    Button("write(\(size))") { sizes.append(size) }
                        .disabled(ended || sizes.count >= Self.limit)
                        .accessibilityLabel(lang.t("Write a chunk of \(lang.many(size, "byte", "bytes", "byte", "bytes"))", "Escrever um pedaço de \(lang.many(size, "byte", "bytes", "byte", "bytes"))"))
                }
                Button("end()") { ended = true }.disabled(ended)
                Button(lang.t("Start over", "Recomeçar")) { (sizes, ended) = ([], false) }
                    .disabled(sizes.isEmpty && !ended)
            }
            .figureControls()
            VStack(alignment: .leading, spacing: 6) {
                ForEach(tape.chunks) { chunk in
                    row(size: chunk.hex, bytes: chunk.size, dead: chunk.orphan)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                if ended { row(size: "0", bytes: nil, dead: false).transition(.opacity) }
            }
            // Five chunks and the end: the figure starts out with the height of all of them.
            .frame(maxWidth: 460, minHeight: CGFloat(Self.limit + 1) * 32 * scale.figureScale, alignment: .topLeading)
            FlowLayout(spacing: 6) {
                ValueChip(name: lang.t("body received", "corpo recebido"), value: "\(tape.received)", tint: HTTPInk.body)
                ValueChip(name: lang.t("on the wire", "no fio"), value: "\(tape.wire)", tint: HTTPInk.lineEnd)
            }
            FigureNote(sizes.isEmpty && !ended ? empty : note(tape), reserving: [empty, waiting, early, done], lines: .center)
                .frame(maxWidth: 520)
        }
        .animation(still ? nil : .smooth(duration: 0.3), value: sizes)
        .animation(still ? nil : .smooth(duration: 0.3), value: ended)
    }

    private var empty: String {
        lang.t("The headers are already gone, without a `Content-Length`. Write the first chunk.",
               "Os cabeçalhos já saíram, sem `Content-Length`. Escreva o primeiro pedaço.")
    }

    private var waiting: String {
        lang.t("The client can already show what arrived, and does not know how much is left. Neither does the server.",
               "O cliente já pode mostrar o que chegou, e não sabe quanto falta. O servidor também não.")
    }

    private var early: String {
        lang.t("A chunk of size 0 is the end: the client stopped there. That is why `ChunkedBody` never writes an empty chunk.",
               "Um pedaço de tamanho 0 é o fim: o cliente parou ali. É por isso que o `ChunkedBody` nunca escreve um pedaço vazio.")
    }

    private var done: String {
        lang.t("The zero chunk and an empty line: now the client knows it got everything.",
               "O pedaço zero e uma linha vazia: agora o cliente sabe que recebeu tudo.")
    }

    private func note(_ tape: ChunkTape) -> String { sizes.contains(0) ? early : tape.ended ? done : waiting }

    /// Size, CRLF, data, CRLF. The data bar grows with the square root of the size: 5 and 256 fit together.
    private func row(size: String, bytes: Int?, dead: Bool) -> some View {
        HStack(spacing: 5) {
            WireLine(bytes: size + "\r\n") { _ in WireInk(tint: HTTPInk.lineEnd, strong: true) }
                .frame(width: 68 * scale.figureScale, alignment: .trailing)
            if let bytes, bytes > 0 {
                let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                Text(lang.many(bytes, "byte", "bytes", "byte", "bytes"))
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 6)
                    // The full width doesn't fit in the panel: the box shrinks, and the size is
                    // written in it.
                    .frame(maxWidth: (56 + 5.5 * Double(bytes).squareRoot()) * scale.figureScale)
                    .frame(height: 22 * scale.figureScale)
                    .background(HTTPInk.body.opacity(0.2), in: shape)
                    .overlay(shape.strokeBorder(HTTPInk.body.opacity(0.55)))
            }
            WireLine(bytes: "\r\n") { _ in WireInk(tint: HTTPInk.lineEnd) }.fixedSize()
        }
        .frame(height: 26 * scale.figureScale)
        .opacity(dead ? 0.4 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(dead ? lang.t("\(size), ignored: the body had ended", "\(size), ignorado: o corpo já tinha acabado") : "\(size) CR LF, \(lang.many(bytes ?? 0, "byte", "bytes", "byte", "bytes")), CR LF")
    }
}

// MARK: Connections that stay open

/// The four ways of fetching the same resources. The bars on top compare the totals and pick the
/// way; below, each resource's wait, on the same scale.
private struct KeepAliveFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var mode = ConnectionPlan.Mode.keeps
    @State private var count = 6
    @State private var rtt = 42
    @State private var slow = false
    /// How far time has moved, from 0 to 1.
    @State private var played: CGFloat = 1

    var body: some View {
        // A single scale for all four, and never less than half a second: with a 5 ms RTT, the bars
        // are really small.
        let axis = max(plan(.closes).total, 500)
        VStack(spacing: 16) {
            controls
            VStack(alignment: .leading, spacing: 6) {
                ForEach(ConnectionPlan.Mode.allCases, id: \.self) { total($0, axis: axis) }
            }
            waterfall(plan(mode), axis: axis)
            FlowLayout(spacing: 12) {
                InkKey(name: lang.t("handshake", "aperto de mãos"), tint: tint(.handshake))
                InkKey(name: lang.t("request and response", "pedido e resposta"), tint: tint(.exchange))
                InkKey(name: lang.t("server working", "servidor trabalhando"), tint: tint(.thinking))
                InkKey(name: lang.t("ready, but behind another", "pronta, mas atrás de outra"), tint: tint(.blocked), dashed: true)
            }
            FigureNote(plan(mode).note(mode, lang), reserving: ConnectionPlan.Mode.allCases.map { plan($0).note($0, lang) }, lines: .center)
                .frame(maxWidth: 580)
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: mode)
        .animation(still ? nil : .smooth(duration: 0.35), value: slow)
        .animation(still ? nil : .smooth(duration: 0.35), value: count)
    }

    private func plan(_ mode: ConnectionPlan.Mode) -> ConnectionPlan { ConnectionPlan(mode, count: count, rtt: rtt, slow: slow ? 200 : 0) }

    private var controls: some View {
        FlowLayout(spacing: 14) {
            HTTPSlider(label: "RTT", value: $rtt, range: 5...200, text: "\(rtt) ms", widest: "200 ms").frame(maxWidth: 260)
            HTTPSlider(label: lang.t("resources", "recursos"), value: $count, range: 1...12, text: "\(count)", widest: "12").frame(maxWidth: 240)
            Toggle(lang.t("the first takes 200 ms more", "a primeira demora mais 200 ms"), isOn: $slow)
                .toggleStyle(.checkbox)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        }
    }

    private func total(_ item: ConnectionPlan.Mode, axis: Int) -> some View {
        let plan = plan(item), lit = item == mode
        return Button { mode = item; play(plan.total) } label: {
            HStack(spacing: 10) {
                FigureTitle(name(item), color: lit ? Theme.text : Theme.secondary)
                    .frame(width: 128 * scale.figureScale, alignment: .leading)
                GeometryReader { box in
                    Capsule().fill(TokenPalette.identifier.opacity(lit ? 0.85 : 0.35))
                        .frame(width: max(box.size.width * CGFloat(plan.total) / CGFloat(axis), 3))
                        .frame(maxHeight: .infinity)
                }
                .frame(height: 9)
                Text(verbatim: Numbers.ms(plan.total, language: lang))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                    .foregroundStyle(lit ? Theme.text : Theme.secondary)
                    .frame(width: 66 * scale.figureScale, alignment: .trailing)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(lit ? Theme.selection : .clear, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(name(item)), \(Numbers.ms(plan.total, language: lang))")
        .accessibilityAddTraits(lit ? .isSelected : [])
    }

    /// One row per resource; the strip on the left says which connection it came over.
    private func waterfall(_ plan: ConnectionPlan, axis: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                FigureNote(lang.many(plan.connections, "connection", "connections", "conexão", "conexões"))
                Spacer()
                Button { play(plan.total) } label: { Label(lang.t("Play", "Reproduzir"), systemImage: "play.fill") }.figureControls()
            }
            ForEach(plan.rows) { row in
                HStack(spacing: 8) {
                    Text(verbatim: "c\(row.connection + 1)")
                        .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 26 * scale.figureScale, alignment: .trailing)
                    GeometryReader { box in
                        let unit = box.size.width / CGFloat(axis)
                        ZStack(alignment: .leading) {
                            Rectangle().fill(Theme.hairline).frame(height: 1).frame(maxHeight: .infinity)
                            ForEach(Array(row.spans.enumerated()), id: \.offset) { _, span in
                                bar(span.phase)
                                    .frame(width: max(CGFloat(span.end - span.start) * unit - 1, 1.5))
                                    .offset(x: CGFloat(span.start) * unit)
                            }
                        }
                        // Time uncovers the bars: it passes over all of them at the same time.
                        .mask(alignment: .leading) { Rectangle().frame(width: played >= 1 ? box.size.width : CGFloat(plan.total) * unit * played) }
                    }
                    .frame(height: 13 * scale.figureScale)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(lang.t("Resource \(row.id + 1), connection \(row.connection + 1): ready at \(Numbers.ms(row.end, language: lang))", "Recurso \(row.id + 1), conexão \(row.connection + 1): pronto em \(Numbers.ms(row.end, language: lang))"))
            }
        }
    }

    private func bar(_ phase: ConnectionPlan.Phase) -> some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        return shape.fill(tint(phase).opacity(phase == .blocked ? 0.12 : 0.75))
            .overlay { if phase == .blocked { shape.strokeBorder(tint(phase), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3])) } }
    }

    private func play(_ total: Int) {
        guard !still else { return }
        played = 0
        // Five times slower than the network, so the eye can follow.
        withAnimation(.linear(duration: Double(max(total, 100)) / 200)) { played = 1 }
    }

    private func tint(_ phase: ConnectionPlan.Phase) -> Color {
        switch phase {
        case .handshake: SegmentPalette.color(.syn)
        case .exchange: TokenPalette.identifier
        case .thinking: TokenPalette.keyword
        case .blocked: Theme.fail
        }
    }

    private func name(_ mode: ConnectionPlan.Mode) -> String {
        switch mode {
        case .closes: lang.t("closes each time", "fecha a cada uma")
        case .keeps: lang.t("keeps one open", "mantém uma aberta")
        case .pipelines: "pipelining"
        case .six: lang.t("six connections", "seis conexões")
        }
    }
}

extension ConnectionPlan {
    /// What the way costs. With fewer than six resources, the six-connection one doesn't open all six.
    func note(_ mode: Mode, _ lang: AppLanguage) -> String {
        switch mode {
        case .closes: lang.t("Every resource pays a handshake before it can ask: two round trips each.",
                             "Cada recurso paga um aperto de mãos antes de poder pedir: duas idas e voltas por recurso.")
        case .keeps: lang.t("One handshake for all of them, and then one round trip each. A slow response pushes back everything after it.",
                            "Um aperto de mãos para todos e, depois, uma ida e volta por recurso. Uma resposta lenta empurra tudo o que vem depois.")
        case .pipelines: lang.t("All the requests leave together, but the responses come back in order: a slow one holds the ones that are ready.",
                                "Todos os pedidos saem juntos, mas as respostas voltam na ordem: uma lenta segura as que já estão prontas.")
        case .six: connections == 6
            ? lang.t("The slow one holds only its own connection. The price is six handshakes and six connections on the server.",
                     "A lenta só segura a conexão dela. O preço são seis apertos de mãos e seis conexões no servidor.")
            : lang.t("With \(lang.many(connections, "resource", "resources", "recurso", "recursos")), only \(connections) of the six \(connections == 1 ? "opens" : "open"). Each one pays its own handshake.",
                     "Com \(lang.many(connections, "resource", "resources", "recurso", "recursos")), só \(connections) das seis \(connections == 1 ? "se abre" : "se abrem"). Cada uma paga o próprio aperto de mãos.")
        }
    }
}
