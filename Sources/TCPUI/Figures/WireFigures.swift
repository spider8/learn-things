import LearnCore
import LearnUI
import SwiftUI
import TCPCore

enum WireFigures: String, FigureGroup {
    case frame = "frame-bytes"
    case name = "dns-name"

    var body: some View {
        switch self {
        case .frame: FrameBytesFigure()
        case .name: DNSNameFigure()
        }
    }
}

private struct FrameBytesFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var sample = FrameSample.http
    @State private var chosen: Int? = 12

    var body: some View {
        let frame = DecodedFrame(sample.bytes, language: lang)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Frame", "Quadro"), selection: $sample, options: FrameSample.allCases.map { ($0, $0.title(lang)) })
            FrameBytesView(frame: frame, chosen: $chosen)
            FigureLegend(entries: frame.legend(lang))
            FigureNote(frame.story(at: chosen, lang), color: Theme.text,
                       reserving: frame.layers.flatMap(\.fields).map { frame.story(at: $0.id, lang) }, lines: .center)
                .frame(maxWidth: 520)
        }
        .onChange(of: sample) { chosen = 12 }
    }
}

private struct DNSNameFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    private let walk = NameWalk(Array(FrameSample.dns.bytes[42...]))

    var body: some View {
        FigureSteps(notes: walk.steps.map(note)) { step in
            ViewThatFits(in: .horizontal) {
                grid(walk.steps[step], columns: 16)
                grid(walk.steps[step], columns: 8)
            }
            .figureDescription(note(walk.steps[step]))
        }
    }

    private func grid(_ step: NameWalk.Step, columns: Int) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(stride(from: 0, to: walk.message.count, by: columns)), id: \.self) { start in
                HStack(spacing: 2) {
                    Text(verbatim: "\(start)")
                        .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 22 * scale.figureScale, alignment: .trailing)
                        .padding(.trailing, 4)
                    ForEach(start..<min(start + columns, walk.message.count), id: \.self) { cell($0, step) }
                }
            }
        }
    }

    private func cell(_ at: Int, _ step: NameWalk.Step) -> some View {
        let here = step.bytes.contains(at), target = step.target?.contains(at) == true, passed = at < step.bytes.lowerBound
        let tint = here ? TokenPalette.number : target ? TokenPalette.type : Theme.tertiary
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Text(verbatim: glyph(at))
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: here ? .bold : .medium, design: .monospaced))
            .foregroundStyle(here || target ? Theme.text : Theme.secondary)
            .frame(width: 24 * scale.figureScale, height: 26 * scale.figureScale)
            .background(tint.opacity(here || target ? 0.3 : passed ? 0.14 : 0.04), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(here || target ? 0.9 : 0.3)))
    }

    /// The letters of the name as letters, and the rest in hexadecimal.
    private func glyph(_ at: Int) -> String {
        let isLetter = walk.steps.contains {
            if case .size = $0.stop { $0.bytes.dropFirst().contains(at) } else { false }
        }
        return isLetter ? String(UnicodeScalar(walk.message[at])) : String(format: "%02x", walk.message[at])
    }

    private func note(_ step: NameWalk.Step) -> String {
        switch step.stop {
        case .header: lang.t("Twelve bytes of header: the `id` of the question, the flags, and how many questions and answers follow.",
                             "Doze bytes de cabeçalho: o `id` da pergunta, as flags, e quantas perguntas e respostas vêm a seguir.")
        case .size(let size, let label): lang.t("A size, \(size), and then \(size) letters: **\(label)**.", "Um tamanho, \(size), e depois \(size) letras: **\(label)**.")
        case .end: lang.t("A size of zero: the name is over.", "Um tamanho zero: o nome acabou.")
        case .question: lang.t("Type 1 and class 1: an IPv4 address, on the internet. The question ends here.", "Tipo 1 e classe 1: um endereço IPv4, na internet. A pergunta acaba aqui.")
        case .pointer(let at): lang.t("`c0` has the two top bits on: it is not a size, it is a pointer. The name of this record is written at byte \(at). Whoever only wants the address skips these 2 bytes.",
                                      "`c0` tem os dois bits de cima ligados: não é um tamanho, é um ponteiro. O nome deste registro está escrito no byte \(at). Quem só quer o endereço pula estes 2 bytes.")
        case .record(let size): lang.t("Type, class, for how many seconds it is valid, and the size of the data: \(size) bytes.", "Tipo, classe, por quantos segundos vale, e o tamanho dos dados: \(size) bytes.")
        case .address(let ip): lang.t("The data: **\(ip)**.", "Os dados: **\(ip)**.")
        }
    }
}
