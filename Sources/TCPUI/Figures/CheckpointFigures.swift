import LearnCore
import LearnUI
import SwiftUI
import TCPCore

/// The figures of the checkpoint readings: they fit in the right-hand panel, and show the rule the
/// piece has to follow.
enum CheckpointFigures: String, FigureGroup {
    case reassembler = "reassembler-tape"
    case prefix = "prefix-match"
    case sender = "sender-window"

    var body: some View {
        switch self {
        case .reassembler: ReassemblerFigure()
        case .prefix: PrefixFigure()
        case .sender: SenderFigure()
        }
    }
}

/// A tape of equal cells, with a frame that moves over it.
private struct FramedTape<Cell: View>: View {
    @Environment(\.textScale) private var scale
    let count: Int
    let frame: Range<Int>
    @ViewBuilder let cell: (Int) -> Cell

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<count, id: \.self) { index in
                VStack(spacing: 5) {
                    cell(index).frame(maxWidth: .infinity).frame(height: 26 * scale.figureScale)
                    Text("\(index)").font(Theme.scaled(10, scale: scale, maxFactor: 1.4, design: .monospaced)).foregroundStyle(Theme.secondary).fixedSize()
                }
            }
        }
        .overlay {
            GeometryReader { proxy in
                let one = (proxy.size.width + 2) / CGFloat(count), left = min(frame.lowerBound, count), right = min(frame.upperBound, count)
                RoundedRectangle(cornerRadius: Theme.chipRadius + 1, style: .continuous)
                    .strokeBorder(Theme.text, lineWidth: 1.5)
                    .frame(width: max(CGFloat(right - left) * one - 2, 0) + 6, height: 26 * scale.figureScale + 6)
                    .offset(x: CGFloat(left) * one - 3, y: -3)
                    .opacity(right > left ? 1 : 0)
            }
            .allowsHitTesting(false)
        }
        .padding(.horizontal, 3)
    }
}

private struct TapeCell: View {
    @Environment(\.textScale) private var scale
    let text: String
    let tint: Color
    var hollow = false
    var faded = false

    var body: some View {
        Text(verbatim: text)
            .font(Theme.scaled(text.count > 1 ? 10 : 12, scale: scale, maxFactor: 1.3, weight: .semibold, design: .monospaced))
            .foregroundStyle(hollow ? Theme.secondary : tint)
            .lineLimit(1)
            .fixedSize()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { Swatch(tint: tint, hollow: hollow, radius: 4) }
            .opacity(faded ? 0.45 : 1)
    }
}

// MARK: reassembler-tape

private struct ReassemblerFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.figureStep) private var photographed
    @State private var tape = ReassemblyTape()

    var body: some View {
        VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 9) {
                FramedTape(count: ReassemblyTape.text.count, frame: tape.popped..<tape.limit) { index in cell(index) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spoken)
                FigureNote(lang.t("The frame is what fits: \(ReassemblyTape.capacity) bytes from the first unread one.", "A moldura é o que cabe: \(ReassemblyTape.capacity) bytes, a partir do primeiro não lido."))
            }
            FlowLayout(spacing: 6) {
                ForEach(ReassemblyTape.pieces, id: \.self) { piece in Button(call(piece)) { tape.insert(piece) } }
                Button(lang.t("app reads", "app lê")) { tape.read() }.disabled(tape.bytesPushed == tape.popped)
                Button { tape = ReassemblyTape() } label: { Image(systemName: "arrow.counterclockwise") }
                    .accessibilityLabel(lang.t("Start over", "Recomeçar"))
            }
            .figureControls()
            fates
            VStack(spacing: 4) {
                count("bytesPushed()", "\(tape.bytesPushed)")
                count("bytesPending()", "\(tape.bytesPending)")
                count("isClosed()", "\(tape.closed)")
            }
        }
        .animation(still || photographed != nil ? nil : .smooth(duration: 0.35), value: tape)
        .onAppear { (0..<(photographed ?? 0)).forEach(rehearse) }
    }

    private func cell(_ index: Int) -> some View {
        let text = ReassemblyTape.text[index]
        return switch tape.cell(index) {
        case .read: TapeCell(text: text, tint: Theme.tertiary, faded: true)
        case .queued: TapeCell(text: text, tint: tint(.queued))
        case .held: TapeCell(text: text, tint: tint(.held))
        case .empty: TapeCell(text: tape.fates[index] == .outside ? text : "", tint: tape.fates[index] == .outside ? tint(.outside) : Theme.tertiary, hollow: tape.fates[index] != .outside)
        }
    }

    /// The fate of each byte of the last `insert`: it's the color legend and the result at once.
    private var fates: some View {
        VStack(alignment: .leading, spacing: 4) {
            code(tape.inserted.map { "insert(\($0.bytes.lowerBound), '\(letters($0.bytes))', \($0.last))" } ?? "insert(…)", Theme.text)
            ForEach(ReassemblyTape.Fate.allCases, id: \.self) { fate in
                let bytes = tape.fates.filter { $0.value == fate }.keys.sorted()
                HStack(spacing: 6) {
                    Swatch(tint: tint(fate), hollow: fate == .known).frame(width: 12, height: 12)
                    FigureNote(name(fate), color: bytes.isEmpty ? Theme.secondary : Theme.text)
                    Spacer(minLength: 4)
                    code(bytes.map { ReassemblyTape.text[$0] }.joined(), fate == .known ? Theme.text : tint(fate))
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func count(_ name: String, _ value: String) -> some View {
        HStack {
            code(name, Theme.secondary)
            Spacer(minLength: 4)
            code(value, Theme.text)
        }
        .accessibilityElement(children: .combine)
    }

    private func code(_ text: String, _ tint: Color) -> some View {
        Text(verbatim: text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(tint)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    private func name(_ fate: ReassemblyTape.Fate) -> String {
        switch fate {
        case .known: lang.t("already had it, ignored", "já tinha, ignorado")
        case .queued: lang.t("goes to the queue", "vai para a fila")
        case .held: lang.t("held after a hole", "guardado após o buraco")
        case .outside: lang.t("does not fit, dropped", "não cabe, descartado")
        }
    }

    private func tint(_ fate: ReassemblyTape.Fate) -> Color {
        switch fate {
        case .known: Theme.tertiary
        case .queued: SegmentPalette.color(.ack)
        case .held: SegmentPalette.retransmit
        case .outside: SegmentPalette.lost
        }
    }

    private func letters(_ bytes: Range<Int>) -> String { bytes.map { ReassemblyTape.text[$0] }.joined() }

    private func call(_ piece: ReassemblyTape.Piece) -> String {
        "\(piece.bytes.lowerBound): \(letters(piece.bytes))" + (piece.last ? lang.t(", last", ", último") : "")
    }

    private var spoken: String {
        lang.t("\(lang.many(tape.bytesPushed, "byte", "bytes", "byte", "bytes")) in order, \(tape.popped) already read, \(tape.bytesPending) held after a hole", "\(lang.many(tape.bytesPushed, "byte", "bytes", "byte", "bytes")) em ordem, \(tape.popped) já \(tape.popped == 1 ? "lido" : "lidos"), \(tape.bytesPending) \(tape.bytesPending == 1 ? "guardado" : "guardados") depois de um buraco")
    }

    /// For the screenshot: the start, the early end, a chunk that repeats two bytes, the one that
    /// fills the gap.
    private func rehearse(_ step: Int) {
        switch step {
        case 0: tape.insert(ReassemblyTape.pieces[0])
        case 1: tape.insert(ReassemblyTape.pieces[3])
        case 2: tape.insert(ReassemblyTape.pieces[1])
        case 3: tape.insert(ReassemblyTape.pieces[2])
        case 4: tape.read()
        default: tape.insert(ReassemblyTape.pieces[3])
        }
    }
}

// MARK: sender-window

private struct SenderFigure: View {
    private enum Event: Hashable {
        case start
        case sent(SendingTape.Segment)
        case blocked
        case acked
    }

    @Environment(\.appLanguage) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.figureStep) private var photographed
    @State private var tape = SendingTape()
    @State private var event = Event.start
    /// The window the next ack will bring.
    @State private var window = 4

    private static let cells = ["SYN"] + SendingTape.text.map { $0 == " " ? "␣" : String($0) } + ["FIN"]

    var body: some View {
        VStack(spacing: 12) {
            FramedTape(count: SendingTape.total, frame: tape.acked..<tape.edge) { index in
                let role = role(index)
                TapeCell(text: Self.cells[index], tint: role.tint, hollow: role.hollow)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(lang.t("acknowledged up to \(tape.acked), sent up to \(tape.next), window \(tape.window)", "confirmado até \(tape.acked), enviado até \(tape.next), janela \(tape.window)"))
            FigureLegend(entries: StreamTape.Role.allCases.map { .init($0.name(lang), $0.tint, hollow: $0.hollow) })
            FigureNote(note(event), reserving: reserved, lines: .center)
            HStack(spacing: 6) {
                Button("push()") { event = tape.push().map(Event.sent) ?? .blocked }
                Button(lang.t("ack arrives", "chega o ack")) { acknowledge() }.disabled(tape.acked == tape.next && tape.window == window)
                Button { (tape, event) = (SendingTape(), .start) } label: { Image(systemName: "arrow.counterclockwise") }
                    .accessibilityLabel(lang.t("Start over", "Recomeçar"))
            }
            .figureControls()
            HStack(spacing: 8) {
                FigureNote(lang.t("window in the ack", "janela no ack"))
                FigurePicker(label: lang.t("Window in the ack", "Janela no ack"), selection: $window, options: [0, 1, 3, 4, 8].map { ($0, "\($0)") })
            }
        }
        .animation(still || photographed != nil ? nil : .smooth(duration: 0.35), value: tape)
        .onAppear { (0..<(photographed ?? 0)).forEach { $0.isMultiple(of: 2) ? (event = tape.push().map(Event.sent) ?? .blocked) : acknowledge() } }
    }

    private func acknowledge() {
        tape.acknowledge(window: window)
        event = .acked
    }

    private func role(_ index: Int) -> StreamTape.Role {
        if index < tape.acked { return .confirmed }
        if index < tape.next { return .flying }
        return index < tape.edge ? .ready : .outside
    }

    private func note(_ event: Event) -> String {
        switch event {
        case .start: return lang.t("No ack yet, so the window counts as 1: only the SYN fits.", "Sem nenhum ack, a janela vale 1: só o SYN cabe.")
        case .acked where tape.next == SendingTape.total: return lang.t("The ack covers everything, FIN included. Nothing left on the list.", "O ack cobre tudo, o FIN inclusive. A lista ficou vazia.")
        case .acked where tape.window == 0: return lang.t("**Window 0.** The sender treats it as 1, and one byte may still leave.", "**Janela 0.** O emissor a trata como 1, e um byte ainda pode sair.")
        case .acked: return lang.t("ack \(tape.acked), window \(tape.window). The frame moves and lets more out.", "ack \(tape.acked), janela \(tape.window). A moldura anda e libera mais.")
        case .blocked where tape.next == SendingTape.total: return lang.t("Everything has left, FIN included. **push()** sends nothing.", "Tudo já saiu, o FIN inclusive. O **push()** não manda nada.")
        case .blocked: return lang.t("The whole window is in flight. **push()** sends nothing until an ack comes.", "A janela inteira está em voo. O **push()** não manda nada até vir um ack.")
        case .sent(let segment): return sent(segment)
        }
    }

    private func sent(_ segment: SendingTape.Segment) -> String {
        let parts = [segment.syn ? "SYN" : nil, segment.payload.isEmpty ? nil : "“\(segment.payload)”", segment.fin ? "FIN" : nil].compactMap(\.self).joined(separator: " + ")
        let left = "**\(parts)**, seq \(segment.seq). "
        if segment.syn { return left + lang.t("It takes a number of its own, though it carries no byte.", "Ele ocupa um número, mesmo sem levar byte nenhum.") }
        if tape.window == 0 { return left + lang.t("It is the probe: its ack will bring the window again.", "É a sondagem: o ack dela vai trazer a janela de novo.") }
        if segment.fin, segment.payload.isEmpty { return left + lang.t("The data had already left, and the FIN goes alone.", "Os dados já tinham saído, e o FIN vai sozinho.") }
        if segment.fin { return left + lang.t("There was a number to spare, and the FIN went along.", "Sobrou um número na janela, e o FIN foi junto.") }
        if tape.next == SendingTape.total - 1 { return left + lang.t("The data is over, but the FIN needs one more number.", "Os dados acabaram, mas o FIN precisa de mais um número.") }
        return left + lang.t("The window ran out before the data.", "A janela acabou antes dos dados.")
    }

    private var reserved: [String] {
        [lang.t("**“GET /a”**, seq 1. The data is over, but the FIN needs one more number.", "**“GET /a”**, seq 1. Os dados acabaram, mas o FIN precisa de mais um número.")]
    }
}

// MARK: prefix-match

private struct PrefixFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.figureStep) private var photographed
    @State private var destination = "192.168.7.10"
    @State private var length = 24.0

    private static let prefix = "192.168.7.0"

    var body: some View {
        let n = photographed.map { [24, 16, 0, 30][$0 % 4] } ?? Int(length), check = PrefixCheck(destination, against: Self.prefix, length: n)
        VStack(alignment: .leading, spacing: 10) {
            FigurePicker(label: lang.t("Destination", "Destino"), selection: $destination, options: ["192.168.7.10", "192.168.4.1", "8.8.8.8"].map { ($0, $0) })
                .frame(maxWidth: .infinity)
            row(lang.t("destination", "destino"), destination) { BitStrip(bits: check.destination, fixed: n, tint: SegmentPalette.color(.data)) }
            row(lang.t("route", "rota"), "\(Self.prefix)/\(n)") { BitStrip(bits: check.prefix, fixed: n, tint: SegmentPalette.color(.ack)) }
            row(lang.t("XOR: 1 where they differ", "XOR: 1 onde diferem"), "") { BitStrip(bits: check.difference, fixed: n, tint: SegmentPalette.lost) }
            row(">>> (32 − \(n))", "= \(check.result)", tint: check.result == 0 ? Theme.pass : Theme.fail) { BitStrip(bits: check.difference, fixed: n, shift: check.shift, tint: SegmentPalette.lost) }
            FigureNote(note(check), reserving: reserved)
            HStack(spacing: 8) {
                FigureNote("n")
                Slider(value: $length, in: 0...32, step: 1).accessibilityLabel(lang.t("Prefix length", "Tamanho do prefixo"))
                Text("/\(n)").font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).frame(width: 30 * scale.figureScale, alignment: .leading)
            }
            .figureControls()
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: check)
    }

    private func row(_ name: String, _ value: String, tint: Color = Theme.text, @ViewBuilder strip: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                FigureNote(name)
                Spacer(minLength: 0)
                FigureTitle(value, color: tint, mono: true)
            }
            strip()
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ check: PrefixCheck) -> String {
        if check.length == 0 {
            return lang.t("The /0 must match everything, but in JavaScript shifting by 32 is not shifting at all. **It needs its own case.**", "A /0 tem de casar com tudo, mas em JavaScript deslocar 32 é não deslocar. **Ela precisa de um caso à parte.**")
        }
        let one = check.length == 1
        return check.matches
            ? lang.t("The shift threw the free bits away, and nothing is left: \(one ? "the first one is equal" : "the first \(check.length) are equal"). **It matches.**", "O deslocamento jogou fora os bits livres, e não sobrou nada: \(one ? "o primeiro é igual" : "os \(check.length) primeiros são iguais"). **Casa.**")
            : lang.t("A 1 is left, so \(one ? "the first bit" : "one of the first \(check.length) bits") differs. **It does not match.**", "Sobrou algum 1: \(one ? "o primeiro bit" : "um dos \(check.length) primeiros bits") difere. **Não casa.**")
    }

    private var reserved: [String] { [0, 24].map { note(PrefixCheck(Self.prefix, against: Self.prefix, length: $0)) } }
}

/// 32 bits in little squares, a gap between octets. The free ones are more faded; with `shift`, the
/// row moves to the right.
private struct BitStrip: View {
    @Environment(\.textScale) private var scale
    let bits: UInt32
    let fixed: Int
    var shift = 0
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            let one = (proxy.size.width - 9) / 32, side = proxy.size.height
            func x(_ place: Int) -> CGFloat { CGFloat(place) * one + CGFloat(min(place / 8, 3)) * 3 }
            return ZStack(alignment: .topLeading) {
                ForEach(0..<32, id: \.self) { bit in
                    RoundedRectangle(cornerRadius: 1.5).fill(Theme.text.opacity(0.06)).frame(width: one - 1, height: side).offset(x: x(bit))
                }
                ForEach(0..<32, id: \.self) { bit in
                    let on = bits >> (31 - bit) & 1 == 1
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(tint.opacity(on ? (bit < fixed ? 0.95 : 0.4) : 0.14))
                        .frame(width: one - 1, height: side)
                        .offset(x: x(bit + shift) + (bit + shift > 31 ? 12 : 0))
                        .opacity(bit + shift > 31 ? 0 : 1)
                }
            }
        }
        .frame(height: 13 * scale.figureScale)
        .clipped()
        .accessibilityHidden(true)
    }
}
