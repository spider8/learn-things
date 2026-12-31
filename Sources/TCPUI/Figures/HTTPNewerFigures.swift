import LearnCore
import LearnUI
import PieceUI
import SwiftUI
import TCPCore

/// The HTTP/2 and HTTP/3 figures.
enum HTTPNewerFigures: String, FigureGroup {
    case multiplexing = "h2-multiplexing"
    case headOfLine = "hol-blocking"

    var body: some View {
        switch self {
        case .multiplexing: MultiplexingFigure()
        case .headOfLine: HeadOfLineFigure()
        }
    }
}

private func streamName(_ id: Int, _ lang: AppLanguage) -> String {
    switch id {
    case 1: "html"
    case 3: "css"
    default: lang.t("image", "imagem")
    }
}

/// A frame on the wire, or the idle wire. It shrinks with the width: fifteen fit in a narrow chapter.
private struct FrameCell: View {
    @Environment(\.textScale) private var scale
    let frame: StreamFrame?
    var selected = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let tint = frame.map { HTTPInk.stream($0.stream) } ?? Theme.tertiary
        Text(verbatim: frame.map { "\($0.stream)" } ?? "")
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(tint)
            .frame(maxWidth: 40 * scale.figureScale)
            .frame(height: 30 * scale.figureScale)
            .background(tint.opacity(frame == nil ? 0 : selected ? 0.38 : 0.17), in: shape)
            .overlay {
                if frame == nil {
                    shape.strokeBorder(Theme.tertiary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                } else {
                    shape.strokeBorder(tint.opacity(selected ? 1 : 0.55), lineWidth: selected ? 2 : 1)
                }
            }
            // The last frame of each response closes the stream.
            .overlay(alignment: .trailing) { if frame?.isLast == true { Rectangle().fill(tint).frame(width: 3).padding(.vertical, 4) } }
    }
}

// MARK: Three responses on one wire

private struct MultiplexingFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var delay = 3
    @State private var urgent = false
    /// The HTTP/2 frame with its header open.
    @State private var opened = StreamFrame(stream: 3, index: 1, isLast: true)

    private struct Setup: Hashable { let delay: Int, urgent: Bool }

    var body: some View {
        let one = FrameSchedule.inOrder(delay: delay), two = FrameSchedule.interleaved(delay: delay, first: urgent ? 3 : nil)
        let count = max(one.count, two.count)
        VStack(spacing: 16) {
            FlowLayout(spacing: 14) {
                HTTPSlider(label: lang.t("the html takes", "o html demora"), value: $delay, range: 0...6,
                           text: lang.many(delay, "frame", "frames", "quadro", "quadros"), widest: lang.t("6 frames", "6 quadros"))
                    .frame(maxWidth: 330)
                Toggle(lang.t("css is urgent", "css urgente"), isOn: $urgent)
                    .toggleStyle(.checkbox)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            }
            FigureSteps(notes: (0...count).map { note($0, one, two) }, start: count, pace: .milliseconds(650)) { step in
                VStack(spacing: 14) {
                    wire(lang.t("HTTP/1.1, one connection", "HTTP/1.1, uma conexão"), one, count: count, step: step, tappable: false)
                    wire("HTTP/2", two, count: count, step: step, tappable: true)
                }
            }
            .id(Setup(delay: delay, urgent: urgent))
            header
        }
    }

    private func wire(_ title: String, _ frames: [StreamFrame?], count: Int, step: Int, tappable: Bool) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            FigureTitle(title)
            HStack(spacing: 3) {
                ForEach(0..<count, id: \.self) { i in
                    let frame = i < frames.count ? frames[i] : nil
                    let cell = FrameCell(frame: frame, selected: tappable && frame == opened)
                        .opacity(i >= frames.count ? 0 : i < step ? 1 : 0.12)
                        .scaleEffect(i < step || still ? 1 : 0.85)
                    if tappable, let frame {
                        Button { opened = frame } label: { cell }
                            .buttonStyle(.plain)
                            .accessibilityLabel(lang.t("Frame \(i + 1), stream \(frame.stream), \(streamName(frame.stream, lang))", "Quadro \(i + 1), fluxo \(frame.stream), \(streamName(frame.stream, lang))"))
                    } else {
                        cell.accessibilityHidden(frame == nil)
                    }
                }
            }
            FlowLayout(spacing: 6) {
                ForEach(FrameSchedule.streams, id: \.id) { stream in
                    let end = FrameSchedule.finish(stream.id, in: frames)
                    ValueChip(name: streamName(stream.id, lang), value: step >= end ? lang.t("done at \(end)", "pronto em \(end)") : lang.t("waiting", "esperando"),
                              tint: step >= end ? HTTPInk.stream(stream.id) : Theme.secondary)
                }
            }
        }
        .frame(maxWidth: 620, alignment: .leading)
    }

    /// The nine bytes of the chosen frame and the start of what comes after them.
    private var header: some View {
        let size = 5
        let bytes = FrameSchedule.header(length: size, endStream: opened.isLast, stream: opened.stream).map { ($0 < 16 ? "0" : "") + String($0, radix: 16, uppercase: true) }
        return VStack(spacing: 9) {
            FigureTitle(lang.t("The frame you tapped: 9 bytes of header", "O quadro que você tocou: 9 bytes de cabeçalho"))
            ByteStrip([
                ByteField(Array(bytes[0..<3]), name: lang.t("size", "tamanho"), note: "\(size)", tint: HTTPInk.lineEnd),
                ByteField([bytes[3]], name: lang.t("type", "tipo"), note: "DATA", tint: Theme.secondary),
                ByteField([bytes[4]], name: "flags", note: opened.isLast ? "END_STREAM" : lang.t("none", "nenhuma"), tint: opened.isLast ? TokenPalette.op : Theme.secondary),
                ByteField(Array(bytes[5..<9]), name: lang.t("stream", "fluxo"), note: "\(opened.stream), \(streamName(opened.stream, lang))", tint: HTTPInk.stream(opened.stream)),
                ByteField(["h", "e", "l", "l", "o"], name: lang.t("content", "conteúdo"), tint: HTTPInk.body),
            ], side: 24)
        }
    }

    private func note(_ step: Int, _ one: [StreamFrame?], _ two: [StreamFrame?]) -> String {
        guard step > 0 else {
            return lang.t("Three responses on one connection: html (3 frames), css (2), and an image (4). Each slot carries one frame.",
                          "Três respostas numa conexão: html (3 quadros), css (2) e uma imagem (4). Cada lugar leva um quadro.")
        }
        let old = FrameSchedule.finish(3, in: one), new = FrameSchedule.finish(3, in: two)
        if step >= max(one.count, two.count) {
            return old == new
                ? lang.t("The css ends at slot \(new) in both. Delay the html and see who has to wait for it.", "O css termina no lugar \(new) nos dois. Atrase o html e veja quem tem de esperar por ele.")
                : lang.t("The css ended at slot \(old) in HTTP/1.1 and at \(new) in HTTP/2. The number of frames is the same; what changed is the order.",
                         "O css terminou no lugar \(old) no HTTP/1.1 e no \(new) no HTTP/2. O número de quadros é o mesmo; o que mudou foi a ordem.")
        }
        let first = step <= one.count ? one[step - 1] : nil, second = step <= two.count ? two[step - 1] : nil
        func say(_ frame: StreamFrame?, over: Bool) -> String {
            if let frame { return lang.t("a frame of the \(streamName(frame.stream, lang))", "um quadro de \(streamName(frame.stream, lang))") }
            return over ? lang.t("nothing left to send", "nada mais a mandar") : lang.t("nothing: the html is not ready", "nada: o html não está pronto")
        }
        return lang.t("Slot \(step). In HTTP/1.1, \(say(first, over: step > one.count)); in HTTP/2, \(say(second, over: step > two.count)).",
                      "Lugar \(step). No HTTP/1.1, \(say(first, over: step > one.count)); no HTTP/2, \(say(second, over: step > two.count)).")
    }
}

// MARK: A packet that gets lost

private struct HeadOfLineFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var lost = 1

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 7) {
                FigureTitle(lang.t("Tap the packet that will be lost", "Toque no pacote que vai se perder"))
                HStack(spacing: 4) {
                    ForEach(HeadOfLine.frames.indices, id: \.self) { i in
                        Button { lost = i } label: {
                            VStack(spacing: 3) {
                                FrameCell(frame: HeadOfLine.frames[i], selected: i == lost)
                                number(i + 1, tint: i == lost ? Theme.fail : Theme.secondary)
                            }
                            .overlay(alignment: .top) { if i == lost { cross.padding(.top, 8 * scale.figureScale) } }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(lang.t("Packet \(i + 1), stream \(HeadOfLine.frames[i].stream)", "Pacote \(i + 1), fluxo \(HeadOfLine.frames[i].stream)"))
                        .accessibilityAddTraits(i == lost ? .isSelected : [])
                    }
                }
                .frame(maxWidth: 460)
            }
            FigureSteps(notes: (0...HeadOfLine.lastStep).map(note), start: HeadOfLine.frames.count, pace: .milliseconds(800)) { step in
                let run = HeadOfLine(lost: lost, step: step)
                TileGrid(minimum: 300) {
                    receiver(lang.t("TCP: one order for everything", "TCP: uma ordem para tudo"), run.tcp, run: run, resent: "\(lost + 1)")
                    receiver(lang.t("QUIC: one order per stream", "QUIC: uma ordem por fluxo"), run.quic, run: run, resent: "\(HeadOfLine.lastStep)")
                }
            }
            .id(lost)
        }
    }

    private var cross: some View {
        Image(systemName: "xmark")
            .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .bold))
            .foregroundStyle(Theme.fail)
            .accessibilityHidden(true)
    }

    private func number(_ value: Int, tint: Color) -> some View {
        Text(verbatim: "\(value)")
            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, design: .monospaced))
            .foregroundStyle(tint)
    }

    /// Two floors: on top what waits in the buffer, below what the application has read. A packet
    /// moves down when it is delivered.
    private func receiver(_ title: String, _ states: [HeadOfLine.Status], run: HeadOfLine, resent: String) -> some View {
        let s = scale.figureScale, floor = 72 * s
        let held = states.count { $0 == .held }
        return FigureTile {
            VStack(alignment: .leading, spacing: 9) {
                FigureTitle(title)
                FigureNote(lang.t("held in the buffer: **\(held)**", "presos no buffer: **\(held)**"), color: held > 0 ? Theme.warn : Theme.secondary)
                HStack(alignment: .top, spacing: 4) {
                    ForEach(states.indices, id: \.self) { i in
                        let state = states[i]
                        ZStack {
                            FrameCell(frame: state == .onTheWay || state == .lost ? nil : HeadOfLine.frames[i])
                            if state == .lost { cross }
                        }
                        .overlay(alignment: .bottom) {
                            if i == run.lost, run.resent { number(Int(resent)!, tint: Theme.text).offset(y: 15 * s) }
                        }
                        .offset(y: state == .delivered ? floor : 0)
                    }
                }
                .frame(height: floor + 48 * s, alignment: .top)
                .background(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 7 * s) {
                        Rectangle().fill(Theme.hairline).frame(height: 1)
                        FigureNote(lang.t("read by the application:", "lido pela aplicação:"))
                    }
                    .offset(y: 40 * s)
                }
                FlowLayout(spacing: 6) {
                    ForEach(FrameSchedule.streams, id: \.id) { stream in
                        let read = states.indices.count { states[$0] == .delivered && HeadOfLine.frames[$0].stream == stream.id }
                        ValueChip(name: streamName(stream.id, lang), value: "\(read)/\(stream.frames)", tint: read == stream.frames ? HTTPInk.stream(stream.id) : Theme.secondary)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ step: Int) -> String {
        let stream = streamName(HeadOfLine.frames[lost].stream, lang)
        if step == 0 {
            return lang.t("Nine packets on the way, one frame in each. Packet \(lost + 1) will not arrive.", "Nove pacotes a caminho, um quadro em cada. O pacote \(lost + 1) não vai chegar.")
        }
        if step == HeadOfLine.lastStep {
            return lang.t("It is sent again, and everything is released. TCP repeats the same sequence numbers; QUIC uses a new packet number, 10, and says inside which piece of the \(stream) it carries.",
                          "Ele é reenviado, e tudo se solta. O TCP repete os mesmos números de sequência; o QUIC usa um número de pacote novo, 10, e diz dentro dele que pedaço de \(stream) está levando.")
        }
        if step == lost + 1 {
            return lang.t("Packet \(step), from the \(stream), is lost. The receivers do not know yet.", "O pacote \(step), de \(stream), se perde. Quem recebe ainda não sabe.")
        }
        let run = HeadOfLine(lost: lost, step: step)
        let tcp = run.tcp.count { $0 == .held }, quic = run.quic.count { $0 == .held }
        if tcp == 0 { return lang.t("Packet \(step) arrives, and both deliver it.", "O pacote \(step) chega, e os dois o entregam.") }
        if quic == 0 {
            return lang.t("Packet \(step) arrives. TCP is holding \(tcp), because packet \(lost + 1) comes before them; QUIC is holding nothing.",
                          "O pacote \(step) chega. O TCP segura \(tcp), porque o pacote \(lost + 1) vem antes; o QUIC não segura nada.")
        }
        return lang.t("Packet \(step) arrives. TCP is holding \(tcp), because packet \(lost + 1) comes before them; QUIC is holding \(quic), only what belongs to the \(stream).",
                      "O pacote \(step) chega. O TCP segura \(tcp), porque o pacote \(lost + 1) vem antes; o QUIC segura \(quic), só o que é de \(stream).")
    }
}
