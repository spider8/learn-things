import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

/// The figures of "What HTTP is" and "A stream, not messages".
enum HTTPFigures: String, FigureGroup {
    case grammar = "http-message-grammar"
    case boundaries = "tcp-udp-boundaries"
    case requestLine = "request-line-bytes"

    var body: some View {
        switch self {
        case .grammar: GrammarFigure()
        case .boundaries: BoundariesFigure()
        case .requestLine: RequestFeedFigure()
        }
    }
}

// MARK: The grammar

/// The response shown by the `curl -v` at the start of the reading.
enum SampleResponse {
    static let start = "HTTP/1.1 200 OK"
    static func fields(_ lang: AppLanguage) -> [String] {
        ["content-length: \(lang.t("231", "226"))", "connection: close", "content-type: text/html; charset=utf-8"]
    }
}

/// The messages of the grammar figure, in parts in the rule's order.
enum GrammarSample: CaseIterable {
    case request, response, withBody

    enum Part: CaseIterable { case start, fields, empty, body }

    var start: String {
        switch self {
        case .request: "GET / HTTP/1.1"
        case .response: SampleResponse.start
        case .withBody: "POST /echo HTTP/1.1"
        }
    }

    func fields(_ lang: AppLanguage) -> [String] {
        switch self {
        case .request: ["Host: 192.168.7.10", "User-Agent: curl/8.7.1", "Accept: */*"]
        case .response: SampleResponse.fields(lang)
        case .withBody: ["Host: 192.168.7.10", "Content-Length: 5"]
        }
    }

    /// In a response the body is the whole page, and only its start fits in the drawing.
    var content: String {
        switch self {
        case .request: ""
        case .response: "<html> ..."
        case .withBody: "hello"
        }
    }

    func lines(_ part: Part, _ lang: AppLanguage) -> [String] {
        switch part {
        case .start: [start + "\r\n"]
        case .fields: fields(lang).map { $0 + "\r\n" }
        case .empty: ["\r\n"]
        case .body: content.isEmpty ? [] : [content]
        }
    }

    func wire(_ lang: AppLanguage) -> String { Part.allCases.flatMap { lines($0, lang) }.joined() }
}

/// The rule on one side and the bytes on the other: tapping or clicking either one highlights the pair.
private struct GrammarFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var sample = GrammarSample.request
    @State private var part = GrammarSample.Part.start

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Message", "Mensagem"), selection: $sample, options: [
                (.request, lang.t("Request", "Pedido")),
                (.response, lang.t("Response", "Resposta")),
                (.withBody, lang.t("Request with a body", "Pedido com corpo")),
            ])
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 22) {
                    VStack(alignment: .leading, spacing: 5) { rules }.fixedSize()
                    message.fixedSize()
                }
                VStack(spacing: 14) {
                    FlowLayout(spacing: 6) { rules }
                    message
                }
            }
            FigureNote(meaning(part), reserving: GrammarSample.Part.allCases.map(meaning) + [bodiless], lines: .center)
                .frame(maxWidth: 520)
        }
        .animation(still ? nil : .smooth(duration: 0.25), value: part)
    }

    @ViewBuilder private var rules: some View {
        ForEach(GrammarSample.Part.allCases, id: \.self) { item in
            Button { part = item } label: {
                FigureTitle(rule(item), color: item == part ? tint(item) : Theme.secondary, mono: true)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .inkBox(tint(item), lit: item == part)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(item == part ? .isSelected : [])
            .accessibilityHint(MarkdownText.plain(meaning(item)))
        }
    }

    /// The height of the tallest message is reserved, and the text below doesn't move.
    private var message: some View {
        ZStack(alignment: .topLeading) {
            ForEach(GrammarSample.allCases, id: \.self) { bytes($0).hidden().accessibilityHidden(true) }
            bytes(sample)
        }
    }

    private func bytes(_ sample: GrammarSample) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(GrammarSample.Part.allCases, id: \.self) { item in
                ForEach(Array(sample.lines(item, lang).enumerated()), id: \.offset) { _, line in
                    WireLine(bytes: line) { _ in WireInk(tint: tint(item), strong: item == part) } onCut: { _ in part = item }
                }
            }
        }
    }

    private func rule(_ part: GrammarSample.Part) -> String {
        switch part {
        case .start: "start-line CRLF"
        case .fields: "*( field-line CRLF )"
        case .empty: "CRLF"
        case .body: "[ message-body ]"
        }
    }

    private func tint(_ part: GrammarSample.Part) -> Color {
        switch part {
        case .start: HTTPInk.startLine
        case .fields: HTTPInk.field
        case .empty: HTTPInk.lineEnd
        case .body: HTTPInk.body
        }
    }

    private var bodiless: String {
        lang.t("**Maybe a body.** This request has none: it ends at the empty line.", "**Talvez um corpo.** Este pedido não tem: ele acaba na linha vazia.")
    }

    private func meaning(_ part: GrammarSample.Part) -> String {
        switch part {
        case .start: lang.t("**One start line.** It is the only part with a different form: a request says what it wants, and a response says how it went.",
                            "**Uma linha inicial.** É a única parte que muda de forma: um pedido diz o que quer, e uma resposta diz como foi.")
        case .fields: lang.t("**Zero or more field lines**, each one closed by its own CR LF.",
                             "**Zero ou mais linhas de campo**, cada uma fechada pelo seu CR LF.")
        case .empty: lang.t("**An empty line**: a CR LF with nothing before it. The headers end here.",
                            "**Uma linha vazia**: um CR LF sem nada antes. Os cabeçalhos acabam aqui.")
        case .body where sample.lines(.body, lang).isEmpty: bodiless
        case .body: lang.t("**Maybe a body.** Nothing marks its end: some field has to say how long it is.",
                           "**Talvez um corpo.** Nada marca o fim dele: algum campo tem de dizer o tamanho.")
        }
    }
}

// MARK: Boundaries in TCP and UDP

/// The same three `send` calls over the two transports, with the `recv` and the mishap the learner picks.
private struct BoundariesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var size = 4
    @State private var mishap = SocketReads.Mishap.none

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigureTitle(lang.t("ana calls send three times", "ana chama send três vezes"))
                FlowLayout(spacing: 10) {
                    ForEach(SocketReads.sends.indices, id: \.self) { Packet(SocketReads.sends[$0], label: "send \($0 + 1)") }
                }
            }
            VStack(spacing: 8) {
                LabeledControl(label: lang.t("web reads with", "web lê com")) {
                    FigurePicker(label: "recv", selection: $size, options: [4, 8, 16, 64].map { ($0, "recv(\($0))") })
                }
                LabeledControl(label: lang.t("on the way", "no caminho")) {
                    FigurePicker(label: lang.t("What happens on the way", "O que acontece no caminho"), selection: $mishap, options: [
                        (.none, lang.t("all is well", "tudo certo")),
                        (.lost, lang.t("BB is lost", "BB se perde")),
                        (.swapped, lang.t("BB arrives last", "BB chega por último")),
                    ])
                }
            }
            TileGrid(minimum: 300) {
                tile(lang.t("What web reads over TCP", "O que web lê pelo TCP"), note: tcpNote, notes: [tcpNote]) {
                    tcp(size)
                } tallest: {
                    tcp(4)
                }
                tile(lang.t("What web reads over UDP", "O que web lê pelo UDP"), note: udpNote(size, mishap), notes: udpNotes) {
                    udp(size, mishap)
                } tallest: {
                    udp(4, .none)
                }
            }
        }
        .animation(still ? nil : .smooth(duration: 0.3), value: size)
        .animation(still ? nil : .smooth(duration: 0.3), value: mishap)
    }

    private func tcp(_ size: Int) -> some View {
        ForEach(Array(SocketReads.tcp(size: size).enumerated()), id: \.offset) { i, read in Packet(read.bytes, label: "recv \(i + 1)") }
    }

    @ViewBuilder
    private func udp(_ size: Int, _ mishap: SocketReads.Mishap) -> some View {
        ForEach(Array(SocketReads.udp(size: size, mishap).enumerated()), id: \.offset) { i, read in Packet(read.bytes, cut: read.cut, label: "recv \(i + 1)") }
        if mishap == .lost { Packet("BB", label: lang.t("lost", "perdido"), lost: true) }
    }

    private var tcpNote: String {
        lang.t("All 11 bytes, in order, whatever happened on the way. The edges of the sends are gone.",
               "Os 11 bytes, na ordem, aconteça o que acontecer no caminho. As bordas dos `send` sumiram.")
    }

    private func udpNote(_ size: Int, _ mishap: SocketReads.Mishap) -> String {
        let accident = switch mishap {
        case .none: lang.t("Each datagram arrives with its edge.", "Cada datagrama chega com a borda dele.")
        case .lost: lang.t("One datagram is missing, and nobody says so.", "Falta um datagrama, e ninguém avisa.")
        case .swapped: lang.t("Two datagrams traded places, and nobody says so.", "Dois datagramas trocaram de lugar, e ninguém avisa.")
        }
        let cut = size < 6 ? lang.t(" What did not fit in the `recv` was thrown away.", " O que não coube no `recv` foi jogado fora.") : ""
        return accident + cut
    }

    private var udpNotes: [String] { [4, 64].flatMap { size in SocketReads.Mishap.allCases.map { udpNote(size, $0) } } }

    private func tile(_ title: String, note: String, notes: [String], @ViewBuilder packets: () -> some View, @ViewBuilder tallest: () -> some View) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 9) {
                FigureTitle(title)
                ZStack(alignment: .topLeading) {
                    FlowLayout(spacing: 10) { tallest() }.hidden().accessibilityHidden(true)
                    FlowLayout(spacing: 10) { packets() }
                }
                FigureNote(note, reserving: notes)
            }
        }
    }
}

/// The bytes of a `send` or a `recv` in a box: the box is the boundary.
private struct Packet: View {
    let bytes: String
    /// The chunk that didn't fit in the `recv`.
    let cut: String
    let label: String
    let lost: Bool

    init(_ bytes: String, cut: String = "", label: String, lost: Bool = false) {
        self.bytes = bytes
        self.cut = cut
        self.label = label
        self.lost = lost
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                GlyphStrip(text: bytes, tint: { tint(Array(bytes)[$0]) }, side: 20)
                    .opacity(lost ? 0.45 : 1)
                    .padding(4)
                    .overlay(shape.strokeBorder(lost ? SegmentPalette.lost : Theme.secondary, style: StrokeStyle(lineWidth: 1.5, dash: lost ? [4, 3] : [])))
                if !cut.isEmpty {
                    GlyphStrip(text: cut, side: 20)
                        .opacity(0.6)
                        .overlay(Rectangle().fill(SegmentPalette.lost).frame(height: 1.5))
                }
            }
            FigureNote(label, color: lost ? SegmentPalette.lost : Theme.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(cut.isEmpty ? "\(label): \(bytes)" : "\(label): \(bytes), × \(cut)")
    }

    private func tint(_ byte: Character) -> Color {
        switch byte {
        case "A": TokenPalette.identifier
        case "B": TokenPalette.type
        default: TokenPalette.keyword
        }
    }
}

// MARK: The request in chunks

/// The 72 bytes of a request, cut wherever the learner wants, going through the buffer until they
/// become parts.
private struct RequestFeedFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var cuts: Set<Int> = Self.two
    private static let two: Set<Int> = [8, 18]
    private static let every = Set(1..<72)

    var body: some View {
        let single = cuts == Self.every
        let steps = RequestFeed.steps(cuts: cuts, merged: single)
        VStack(spacing: 14) {
            FlowLayout(spacing: 8) {
                preset(lang.t("Two cuts", "Dois cortes"), Self.two)
                preset(lang.t("No cuts", "Sem cortes"), [])
                preset(lang.t("One byte at a time", "Um byte por vez"), Self.every)
            }
            FigureSteps(notes: steps.indices.map { note(steps[$0]) }, pace: .milliseconds(single ? 160 : 1700)) { index in
                VStack(spacing: 14) {
                    tape(steps[index])
                    TileGrid(minimum: 210) {
                        piece(steps[index])
                        understood(steps[index])
                    }
                }
            }
            .id(cuts)
        }
    }

    private func preset(_ title: String, _ value: Set<Int>) -> some View {
        Button(title) { cuts = value }
            .figureControls()
            .disabled(cuts == value)
    }

    private func tape(_ step: RequestFeed.Step) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(RequestFeed.lines, id: \.lowerBound) { line in
                WireLine(bytes: text(line), start: line.lowerBound, cuts: cuts == Self.every ? [] : cuts) { position in
                    if position >= step.arrived { return WireInk(faint: true) }
                    if position >= step.consumed { return WireInk(tint: HTTPInk.waiting) }
                    return WireInk(tint: tint(line), strong: true)
                } onCut: { position in
                    guard (1..<72).contains(position) else { return }
                    if cuts == Self.every { cuts = [position] } else { cuts.formSymmetricDifference([position]) }
                }
            }
            FlowLayout(spacing: 12) {
                InkKey(name: lang.t("not here yet", "ainda não chegou"), tint: Theme.tertiary, dashed: true)
                InkKey(name: lang.t("in the buffer", "no buffer"), tint: HTTPInk.waiting)
                InkKey(name: lang.t("used: line", "usado: linha"), tint: HTTPInk.startLine)
                InkKey(name: lang.t("used: field", "usado: campo"), tint: HTTPInk.field)
            }
            .padding(.top, 4)
        }
        .help(lang.t("Click between two bytes to cut or join", "Clique entre dois bytes para cortar ou emendar"))
    }

    /// The piece whose turn it is, and what its last call returned.
    private func piece(_ step: RequestFeed.Step) -> some View {
        let before = step.consumed - (step.used ?? 0)
        return FigureTile(tint: step.used == nil ? nil : before == 0 ? HTTPInk.startLine : HTTPInk.field) {
            VStack(alignment: .leading, spacing: 7) {
                FigureNote(lang.t("the piece on duty", "a peça da vez"))
                FigureTitle(before == 0 ? "parseRequestLine" : "headers.parse", mono: true)
                FlowLayout(spacing: 6) {
                    ValueChip(name: lang.t("used", "usou"), value: step.used.map(String.init) ?? "…", tint: step.used == 0 ? HTTPInk.waiting : HTTPInk.startLine)
                    ValueChip(name: lang.t("left", "sobra"), value: "\(step.arrived - step.consumed)", tint: HTTPInk.waiting)
                }
            }
        }
    }

    /// The request as the application would see it if the reading stopped here.
    private func understood(_ step: RequestFeed.Step) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 4) {
                FigureNote(lang.t("understood so far", "entendido até aqui"))
                ForEach(Array(["GET  /  1.1", "host: 192.168.7.10", "user-agent: ana/1.0", "accept: */*"].enumerated()), id: \.offset) { i, text in
                    let known = step.consumed >= RequestFeed.lines[i].upperBound
                    FigureTitle(text, color: i == 0 ? HTTPInk.startLine : HTTPInk.field, mono: true)
                        .opacity(known ? 1 : 0)
                        .offset(x: known || still ? 0 : -8)
                        .accessibilityHidden(!known)
                }
            }
        }
    }

    private func note(_ step: RequestFeed.Step) -> String {
        let left = step.arrived - step.consumed
        let news = switch step.brought {
        case 0: ""
        case 1: lang.t("Byte \(step.arrived) arrived. ", "Chegou o byte \(step.arrived). ")
        default: lang.t("\(step.brought) \(step.brought == 1 ? "byte" : "bytes") arrived. ", step.brought == 1 ? "Chegou 1 byte. " : "Chegaram \(step.brought) bytes. ")
        }
        guard let used = step.used else {
            return news + lang.t("The buffer holds \(left).", "O buffer tem \(left).")
        }
        let name = step.consumed == used ? "`parseRequestLine`" : "`headers.parse`"
        if used == 0 {
            let piece = step.consumed == 0 ? "`parseRequestLine`" : "`headers.parse`"
            return news + lang.t("\(piece) finds no CR LF and uses 0. That is not an error: bytes are missing.",
                                 "\(piece) não acha um CR LF e usa 0. Não é erro: falta byte.")
        }
        if step.consumed == 72 {
            return news + lang.t("The empty line: \(name) uses 2 and says `done`. The request is whole, and it is the same with any cuts.",
                                 "A linha vazia: \(name) usa 2 e diz `done`. O pedido está inteiro, e é o mesmo com qualquer corte.")
        }
        let rest = switch left {
        case 0: lang.t("Nothing is left over.", "Não sobra nada.")
        case 1: lang.t("The 1 left over starts the next line.", "O que sobra, 1, é o começo da próxima linha.")
        default: lang.t("The \(left) left over start the next line.", "Os \(left) que sobram são o começo da próxima linha.")
        }
        return news + lang.t("\(name) finds the end of the line and uses \(used). ", "\(name) acha o fim da linha e usa \(used). ") + rest
    }

    private func text(_ line: Range<Int>) -> String { String(RequestFeed.request.utf8.dropFirst(line.lowerBound).prefix(line.count))! }

    private func tint(_ line: Range<Int>) -> Color { line.lowerBound == 0 ? HTTPInk.startLine : HTTPInk.field }
}
