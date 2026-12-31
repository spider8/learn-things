import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// What it costs to read a file, and what is left of it when something stops midway.
enum FileFigures: String, FigureGroup {
    case buffered = "buffered-reader"
    case save = "safe-save"

    var body: some View {
        switch self {
        case .buffered: BufferedFigure()
        case .save: SafeSaveFigure()
        }
    }
}

// MARK: The buffer

/// A three-line file read with `read_line`, through a buffer of the chosen size.
nonisolated struct BufferedRead: Sendable {
    struct Step: Sendable {
        /// How far the file has been read.
        var read = 0
        /// The part of the file that is in the buffer, and how far it has been handed out.
        var buffer = 0..<0
        var taken = 0
        /// The part of the file that is in the `String`.
        var line = 0..<0
        var calls = 0
        /// The request this step made to the system.
        var asked: (size: Int, got: Int)?
        var gives = false
        let note: String
    }

    static let sizes = [1, 8, 16, 32]

    static func text(_ lang: AppLanguage) -> String {
        lang.t("theme=dark\nlang=en\nfont=14\n", "theme=escuro\nlang=pt\nfont=14\n")
    }

    let bytes: [UInt8]
    let steps: [Step]
    /// What each `read` asked for and received, in order.
    let requests: [(size: Int, got: Int)]

    init(capacity: Int, _ lang: AppLanguage) {
        let bytes = Array(Self.text(lang).utf8)
        var state = Step(note: ""), steps: [Step] = [], requests: [(size: Int, got: Int)] = []
        func add(asked: (size: Int, got: Int)? = nil, gives: Bool = false, _ note: String) {
            steps.append(Step(read: state.read, buffer: state.buffer, taken: state.taken, line: state.line, calls: requests.count, asked: asked, gives: gives, note: note))
        }
        func refill() -> Int {
            let got = min(capacity, bytes.count - state.read)
            requests.append((capacity, got))
            state.buffer = state.read..<(state.read + got)
            state.taken = state.read
            state.read += got
            return got
        }
        add(lang.t("The `BufReader` was created, and nothing has been read.", "O `BufReader` foi criado, e nada foi lido."))
        var number = 1
        reading: while true {
            state.line = state.taken..<state.taken
            let before = requests.count
            while true {
                if state.taken == state.buffer.upperBound {
                    let got = refill()
                    if got == 0 {
                        add(asked: (capacity, 0), lang.t("The buffer is empty, and the system answers 0: the file is over. In all, \(lang.many(requests.count, "call", "calls", "chamada", "chamadas")).", "O buffer está vazio, e o sistema responde 0: o arquivo acabou. Ao todo, \(lang.many(requests.count, "call", "calls", "chamada", "chamadas"))."))
                        break reading
                    }
                    if capacity > 1 {
                        add(asked: (capacity, got), got < capacity
                            ? lang.t("The buffer ran out. It asks for \(capacity) bytes and gets \(got == 1 ? "the one that was" : "the \(got) that were") left.", "O buffer esvaziou. Ele pede \(capacity) bytes e recebe \(got == 1 ? "o único que restava" : "os \(got) que restavam").")
                            : lang.t("The buffer has nothing left to give. It asks the system for \(capacity) bytes, all at once.", "O buffer não tem mais o que dar. Ele pede \(capacity) bytes ao sistema, de uma vez."))
                    }
                }
                let rest = state.taken..<state.buffer.upperBound
                let newline = bytes[rest].firstIndex(of: 10)
                let end = newline.map { $0 + 1 } ?? rest.upperBound
                state.line = state.line.lowerBound..<end
                state.taken = end
                let left = state.buffer.upperBound - end
                if newline != nil {
                    let own = requests.count - before
                    add(asked: capacity == 1 ? (1, 1) : nil, gives: true, capacity == 1
                        ? lang.t("Line \(number) is ready, and \(own == 1 ? "its only byte" : "each of its \(own) bytes") was a trip to the system.", "A linha \(number) está pronta, e \(own == 1 ? "o único byte" : "cada um dos \(own) bytes") dela foi uma ida ao sistema.")
                        : own == 0
                            ? lang.t("Line \(number) was already in memory: no call at all.", "A linha \(number) já estava na memória: nenhuma chamada.")
                            : left > 0
                                ? lang.t("Line \(number) is ready. \(lang.many(left, "byte is", "bytes are", "byte", "bytes")) left over in the buffer for the next one.", "A linha \(number) está pronta. \(left == 1 ? "Sobra" : "Sobram") \(lang.many(left, "byte", "bytes", "byte", "bytes")) no buffer para a próxima.")
                                : lang.t("Line \(number) is ready, and the buffer is empty.", "A linha \(number) está pronta, e o buffer ficou vazio."))
                    break
                }
                if capacity > 1 { add(gives: true, lang.t("The buffer gives what it has, and there is no end of line in it. Line \(number) is still incomplete.", "O buffer entrega o que tem, e não há fim de linha ali. A linha \(number) ainda está pela metade.")) }
            }
            number += 1
        }
        self.bytes = bytes
        self.steps = steps
        self.requests = requests
    }
}

private struct BufferedFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var capacity = 16

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Buffer size", "Tamanho do buffer"), selection: $capacity, options: BufferedRead.sizes.map { size in
                (size, lang.many(size, "byte", "bytes", "byte", "bytes"))
            })
            SameHeight(capacity, among: BufferedRead.sizes) { capacity in
                let run = BufferedRead(capacity: capacity, lang)
                FigureSteps(notes: run.steps.map(\.note)) { BufferedStage(run: run, capacity: capacity, step: run.steps[$0]) }
            }
        }
    }
}

private struct BufferedStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    let run: BufferedRead
    let capacity: Int
    let step: BufferedRead.Step

    private static let perRow = 16

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline) {
                Caption(lang.t("file on disk, \(run.bytes.count) bytes", "arquivo no disco, \(run.bytes.count) bytes"))
                Spacer(minLength: 8)
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Mono("\(step.calls)", size: 18, color: accent, weight: .bold).contentTransition(.numericText())
                    Caption(lang.t("system calls", "chamadas ao sistema"))
                }
                .accessibilityElement(children: .combine)
            }
            cells(0..<run.bytes.count, slots: run.bytes.count) { $0 < step.read ? (step.buffer.contains($0) && $0 >= step.taken ? .waiting : .gone) : .fresh }
            arrow(step.asked.map { "read(\($0.size)) = \($0.got)" } ?? "read", lit: step.asked != nil)
            Caption(lang.t("buffer in memory", "buffer na memória"))
            cells(step.buffer, slots: capacity) { $0 >= step.taken ? .waiting : .gone }
            arrow("read_line", lit: step.gives)
            Caption("String")
            cells(step.line, slots: Self.perRow) { _ in .line }
        }
        .frame(width: width)
    }

    private var side: CGFloat { 19 * scale.figureScale }
    private var width: CGFloat { side * CGFloat(Self.perRow) + 2 * CGFloat(Self.perRow - 1) }

    private enum Look { case fresh, waiting, gone, line }

    /// The bytes of a part of the file, sixteen per row, in `slots` places.
    private func cells(_ range: Range<Int>, slots: Int, look: @escaping (Int) -> Look) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(0..<((slots + Self.perRow - 1) / Self.perRow), id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach((row * Self.perRow)..<min(slots, (row + 1) * Self.perRow), id: \.self) { slot in
                        let index = range.lowerBound + slot
                        cell(index < range.upperBound ? index : nil, look: index < range.upperBound ? look(index) : .gone)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(range.isEmpty ? lang.t("empty", "vazio") : String(decoding: run.bytes[range], as: UTF8.self))
    }

    private func cell(_ index: Int?, look: Look) -> some View {
        let tint = switch look {
        case .fresh: RoleInk.value
        case .waiting: accent
        case .line: Theme.pass
        case .gone: Theme.tertiary
        }
        let filled = index != nil && look != .gone
        return Mono(index.map { run.bytes[$0] == 10 ? "↵" : String(UnicodeScalar(run.bytes[$0])) } ?? " ", size: 11.5, color: filled ? tint : Theme.tertiary, weight: filled ? .semibold : .regular)
            .frame(width: side, height: side * 1.1)
            .background(tint.opacity(filled ? 0.16 : 0), in: RoundedRectangle(cornerRadius: 3))
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(tint.opacity(filled ? 0.6 : 0.3), style: StrokeStyle(lineWidth: 1, dash: index == nil ? [2, 2] : [])))
    }

    private func arrow(_ text: String, lit: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.down").font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold)).accessibilityHidden(true)
            Mono(text, size: 12, color: lit ? accent : Theme.tertiary, weight: .semibold)
        }
        .foregroundStyle(lit ? accent : Theme.tertiary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 1)
    }
}

// MARK: Saving without breaking things

/// The folder after each step of a save, and what would be left if everything stopped there.
nonisolated struct SafeSave: Sendable {
    enum Mode: String, CaseIterable, Sendable { case direct, swap, synced }
    /// What the configuration file would contain afterwards.
    enum Remains: Sendable { case old, new, either, broken, maybeBroken }

    struct Step: Sendable {
        let config: String
        let temporary: String?
        /// The program stops: what it has already written stays with the system.
        let crash: Remains
        /// The power goes out: whatever hasn't reached the disk is lost.
        let power: Remains
        let call: String
        let note: String
    }

    static func old(_ lang: AppLanguage) -> String { lang.t("{\"theme\":\"light\"}", "{\"theme\":\"claro\"}") }
    static func new(_ lang: AppLanguage) -> String { lang.t("{\"theme\":\"dark\"}", "{\"theme\":\"escuro\"}") }
    static func half(_ lang: AppLanguage) -> String { String(new(lang).prefix(12)) }

    let steps: [Step]

    init(_ mode: Mode, _ lang: AppLanguage) {
        let old = Self.old(lang), new = Self.new(lang), half = Self.half(lang)
        let start = Step(config: old, temporary: nil, crash: .old, power: .old, call: "", note: lang.t("The folder before saving. The old configuration is whole and on disk.", "A pasta antes de gravar. A configuração antiga está inteira e no disco."))
        guard mode != .direct else {
            steps = [
                start,
                Step(config: "", temporary: nil, crash: .broken, power: .maybeBroken, call: "File::create", note: lang.t("Opening the file to write empties it. From here until the end, there is no whole configuration anywhere.", "Abrir o arquivo para gravar já o esvazia. Daqui até o fim, não há configuração inteira em lugar nenhum.")),
                Step(config: half, temporary: nil, crash: .broken, power: .maybeBroken, call: "write_all", note: lang.t("Halfway through the write. If the program stops now, the file stays cut like this.", "No meio da escrita. Se o programa parar agora, o arquivo fica cortado assim.")),
                Step(config: new, temporary: nil, crash: .new, power: .maybeBroken, call: "write_all", note: lang.t("Written. But the data may still be only in the system's memory, on its way to the disk.", "Gravado. Mas os dados podem estar só na memória do sistema, a caminho do disco.")),
            ]
            return
        }
        let synced = mode == .synced
        steps = [
            start,
            Step(config: old, temporary: "", crash: .old, power: .old, call: "File::create", note: lang.t("The new version goes into another file in the same folder. Nobody touched the old one.", "A versão nova vai para outro arquivo, na mesma pasta. Ninguém mexeu no antigo.")),
            Step(config: old, temporary: half, crash: .old, power: .old, call: "write_all", note: lang.t("Halfway through. Stopping here leaves a cut temporary file, and the configuration is whole.", "No meio da escrita. Parar aqui deixa um temporário cortado, e a configuração está inteira.")),
            Step(config: old, temporary: new, crash: .old, power: .old, call: "write_all", note: lang.t("The temporary file is complete. Its data may still be only in the system's memory.", "O temporário está completo. Os dados dele podem estar só na memória do sistema.")),
        ] + (synced ? [
            Step(config: old, temporary: new, crash: .old, power: .old, call: "sync_all", note: lang.t("`sync_all` only returns once the data is on the disk. It is the slow step, and the one that matters.", "O `sync_all` só devolve quando os dados estão no disco. É o passo demorado, e é o que importa.")),
        ] : []) + [
            Step(config: new, temporary: nil, crash: .new, power: synced ? .either : .maybeBroken, call: "fs::rename", note: synced
                ? lang.t("The name switches at once, and what it points to is already on disk. After a power cut you get one version or the other, always whole.", "O nome troca de uma vez, e aquilo para onde ele aponta já está no disco. Depois de uma queda de energia fica uma versão ou a outra, sempre inteira.")
                : lang.t("The name switches at once. But the switch can reach the disk before the data does, and the new name points to an empty file.", "O nome troca de uma vez. Mas a troca pode chegar ao disco antes dos dados, e o nome novo aponta para um arquivo vazio.")),
        ]
    }
}

private struct SafeSaveFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var mode = SafeSave.Mode.direct

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("How to save", "Como gravar"), selection: $mode, options: [
                (.direct, lang.t("Straight into the file", "Direto no arquivo")), (.swap, lang.t("Temporary, then rename", "Temporário e rename")),
                (.synced, lang.t("With sync_all before", "Com sync_all antes")),
            ])
            SameHeight(mode, among: SafeSave.Mode.allCases) { mode in
                let run = SafeSave(mode, lang)
                FigureSteps(notes: run.steps.map(\.note)) { SafeSaveStage(step: run.steps[$0]) }
            }
        }
    }
}

private struct SafeSaveStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    let step: SafeSave.Step

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 12) {
            Mono(step.call.isEmpty ? " " : step.call, size: 13, color: accent, weight: .semibold)
            HStack(spacing: 10) {
                file("config.json", step.config, exists: true)
                file("config.json.tmp", step.temporary ?? "", exists: step.temporary != nil)
            }
            VStack(alignment: .leading, spacing: 6) {
                Caption(lang.t("If everything stopped here, the configuration would be", "Se tudo parasse aqui, a configuração seria"), size: 12)
                outcome("app.dashed", lang.t("the program crashed", "o programa caiu"), step.crash)
                outcome("bolt.slash", lang.t("the power went out", "faltou energia"), step.power)
            }
            .frame(width: 306 * s, alignment: .leading)
        }
    }

    private func file(_ name: String, _ text: String, exists: Bool) -> some View {
        NamedBox(name, tint: exists ? RoleInk.shared : nil, dashed: !exists) {
            Mono(exists ? (text.isEmpty ? lang.t("(empty)", "(vazio)") : text) : " ", size: 11.5, color: text.isEmpty ? Theme.secondary : Theme.text)
                .frame(width: 128 * scale.figureScale, height: 20 * scale.figureScale, alignment: .leading)
        }
        .opacity(exists ? 1 : 0.5)
        .accessibilityElement(children: .combine)
        .accessibilityHidden(!exists)
    }

    private func outcome(_ icon: String, _ cause: String, _ remains: SafeSave.Remains) -> some View {
        let (text, mark, tint) = switch remains {
        case .old: (lang.t("the old one, whole", "a antiga, inteira"), "checkmark.circle.fill", Theme.pass)
        case .new: (lang.t("the new one, whole", "a nova, inteira"), "checkmark.circle.fill", Theme.pass)
        case .either: (lang.t("one of the two, whole", "uma das duas, inteira"), "checkmark.circle.fill", Theme.pass)
        case .broken: (lang.t("empty or cut", "vazia ou cortada"), "xmark.circle.fill", Theme.fail)
        case .maybeBroken: (lang.t("maybe empty or cut", "talvez vazia ou cortada"), "exclamationmark.triangle.fill", Theme.warn)
        }
        return HStack(spacing: 7) {
            Image(systemName: icon).foregroundStyle(Theme.secondary).frame(width: 18 * scale.figureScale).accessibilityHidden(true)
            Caption(cause, size: 12, color: Theme.text).frame(width: 118 * scale.figureScale, alignment: .leading)
            Image(systemName: mark).foregroundStyle(tint).accessibilityHidden(true)
            Caption(text, size: 12, color: tint, weight: .semibold)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .accessibilityElement(children: .combine)
    }
}
