import LearnCore
import LearnUI
import SwiftUI

enum StreamFigures: String, FigureGroup {
    case fdTable = "fd-table"
    case pipelineLive = "pipeline-live"

    var body: some View {
        switch self {
        case .fdTable: DescriptorFigure()
        case .pipelineLive: PipelineFigure()
        }
    }
}

// MARK: A tabela de descritores

/// Dois redirecionamentos aplicados da esquerda para a direita, e onde cai o que o `ls` escreve. O teste
/// roda as três linhas e compara a tela e o arquivo, byte a byte.
nonisolated struct DescriptorSketch: Sendable {
    enum Order: String, CaseIterable, Sendable { case fileFirst = "> f 2>&1", copyFirst = "2>&1 > f", twice = "> f 2> f" }

    /// Um arquivo aberto. O nulo da figura é o Terminal.
    struct Opening: Equatable, Sendable { var position = 0 }
    struct State: Equatable, Sendable {
        /// Para que abertura cada número aponta; nulo é o Terminal.
        var targets: [Int?] = [nil, nil, nil]
        var openings: [Opening] = []
        var file: [UInt8]?
        var screen = ""
        /// O trecho do arquivo escrito neste passo.
        var written: Range<Int>?
        var lost = 0
        /// O número que o passo mexe ou por onde ele escreve.
        var active: Int?
    }

    let order: Order
    let lang: AppLanguage
    let states: [State]

    static let names = (pt: ("notas.txt", "nao-existe.txt", "tudo.txt"), en: ("grades.txt", "missing.txt", "all.txt"))
    static func names(_ lang: AppLanguage) -> (here: String, missing: String, output: String) {
        let names = lang == .pt ? Self.names.pt : Self.names.en
        return (names.0, names.1, names.2)
    }
    static func list(_ lang: AppLanguage) -> String { names(lang).here + "\n" }
    static func complaint(_ lang: AppLanguage) -> String { "ls: \(names(lang).missing): No such file or directory\n" }

    static func redirections(_ order: Order, _ lang: AppLanguage) -> [String] {
        let file = names(lang).output
        return switch order {
        case .fileFirst: ["> \(file)", "2>&1"]
        case .copyFirst: ["2>&1", "> \(file)"]
        case .twice: ["> \(file)", "2> \(file)"]
        }
    }

    static func command(_ order: Order, _ lang: AppLanguage) -> String {
        (["ls \(names(lang).here) \(names(lang).missing)"] + redirections(order, lang)).joined(separator: " ")
    }

    /// Os passos: herdou, primeiro redirecionamento, segundo, a queixa, a lista.
    init(_ order: Order, _ lang: AppLanguage) {
        self.order = order
        self.lang = lang
        var state = State(), states = [state]
        func open(_ number: Int) {
            state.openings.append(Opening())
            state.targets[number] = state.openings.count - 1
            state.file = []
            state.active = number
        }
        func copy() {
            state.targets[2] = state.targets[1]
            state.active = 2
        }
        func write(_ text: String, _ number: Int) {
            state.active = number
            state.written = nil
            guard let target = state.targets[number] else {
                state.screen += text
                return
            }
            let bytes = Array(text.utf8), start = state.openings[target].position
            var file = state.file ?? []
            state.lost += max(min(file.count, start + bytes.count) - start, 0)
            file.replaceSubrange(start..<max(min(file.count, start + bytes.count), start), with: bytes)
            state.file = file
            state.openings[target].position += bytes.count
            state.written = start..<start + bytes.count
        }
        for step in 0..<2 {
            switch (order, step) {
            case (.fileFirst, 0), (.twice, 0), (.copyFirst, 1): open(1)
            case (.twice, _): open(2)
            default: copy()
            }
            states.append(state)
        }
        write(Self.complaint(lang), 2)
        states.append(state)
        write(Self.list(lang), 1)
        states.append(state)
        self.states = states
    }
}

private struct DescriptorFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var order = DescriptorSketch.Order.fileFirst
    @State private var step = 0

    var body: some View {
        let sketch = DescriptorSketch(order, lang)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Redirections", "Redirecionamentos"), selection: $order, options: DescriptorSketch.Order.allCases.map { ($0, $0.rawValue) })
            SteppedFigure(step: $step, notes: notes(sketch), pace: .milliseconds(2300)) { step in
                VStack(spacing: 14) {
                    command(sketch, step)
                    WithWidth { width in DescriptorBoard(state: sketch.states[step], lang: lang, width: width) }
                        .moves(order)
                    outputs(sketch, sketch.states[step])
                }
            }
        }
    }

    /// O comando, com o redirecionamento da vez aceso.
    private func command(_ sketch: DescriptorSketch, _ step: Int) -> some View {
        FlowLayout(spacing: 6) {
            ScriptText("ls \(DescriptorSketch.names(lang).here) \(DescriptorSketch.names(lang).missing)", size: 12.5).fixedSize().padding(.vertical, 4)
            ForEach(Array(DescriptorSketch.redirections(order, lang).enumerated()), id: \.offset) { index, text in
                Mono(text, color: step == index + 1 ? Theme.text : Theme.secondary, weight: .semibold)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .inkBox(step == index + 1 ? ShellInk.now : Theme.tertiary, lit: step == index + 1)
            }
        }
    }

    private func outputs(_ sketch: DescriptorSketch, _ state: DescriptorSketch.State) -> some View {
        let whole = DescriptorSketch.complaint(lang) + DescriptorSketch.list(lang)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 14) {
                panel(lang.t("on the screen", "na tela"), AttributedString(state.screen), whole)
                panel(DescriptorSketch.names(lang).output, file(state), whole)
            }
            VStack(spacing: 10) {
                panel(lang.t("on the screen", "na tela"), AttributedString(state.screen), whole)
                panel(DescriptorSketch.names(lang).output, file(state), whole)
            }
        }
    }

    private func panel(_ title: String, _ text: AttributedString, _ reserving: String) -> some View {
        VStack(spacing: 4) {
            SmallText(title)
            ZStack(alignment: .topLeading) {
                Text(verbatim: reserving.trimmingCharacters(in: .newlines)).hidden().accessibilityHidden(true)
                Text(text)
            }
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.25, design: .monospaced))
            .foregroundStyle(Theme.text)
            .fixedSize()
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline))
        }
        .accessibilityElement(children: .combine)
    }

    /// O que está no arquivo, com o que este passo escreveu aceso.
    private func file(_ state: DescriptorSketch.State) -> AttributedString {
        guard let file = state.file else { return AttributedString(lang.t("(not created yet)", "(ainda não existe)"), attributes: AttributeContainer().foregroundColor(Theme.tertiary)) }
        if file.isEmpty { return AttributedString(lang.t("(empty)", "(vazio)"), attributes: AttributeContainer().foregroundColor(Theme.tertiary)) }
        // A última quebra de linha abriria uma linha vazia no painel.
        return (file.last == 10 ? file.dropLast() : file).enumerated().reduce(into: AttributedString()) { all, byte in
            var letter = AttributedString(String(UnicodeScalar(byte.element)))
            if state.written?.contains(byte.offset) == true { letter.backgroundColor = ShellInk.now.opacity(0.3) }
            all += letter
        }
    }

    private func notes(_ sketch: DescriptorSketch) -> [String] {
        let file = DescriptorSketch.names(lang).output
        let first = lang.t("The process that will become `ls` is born with a copy of the shell's table: the three numbers point at the Terminal.",
                           "O processo que vai virar o `ls` nasce com uma cópia da tabela do shell: os três números apontam para o Terminal.")
        return switch order {
        case .fileFirst: [
            first,
            lang.t("`> \(file)` opens the file and puts it on row 1. Row 2 did not move.", "`> \(file)` abre o arquivo e o põe na linha 1. A linha 2 não se mexeu."),
            lang.t("`2>&1` copies row 1 onto row 2. Row 1 is already the file, so both now point at the same opening.", "`2>&1` copia a linha 1 para a linha 2. A linha 1 já é o arquivo, e agora as duas apontam para a mesma abertura."),
            lang.t("`ls` runs and complains through 2. The position moves on with what was written.", "O `ls` roda e reclama pelo 2. A posição avança com o que foi escrito."),
            lang.t("The list goes out through 1, and starts where the complaint ended: there is a single position. The file has everything.", "A lista sai pelo 1 e começa onde a queixa terminou: a posição é uma só. O arquivo ficou com tudo."),
        ]
        case .copyFirst: [
            first,
            lang.t("`2>&1` copies row 1 onto row 2. Row 1 is still the Terminal, so nothing changes place.", "`2>&1` copia a linha 1 para a linha 2. A linha 1 ainda é o Terminal, e nada muda de lugar."),
            lang.t("`> \(file)` puts the file on row 1. Row 2 does not go along: it copied the target, it is not tied to row 1.", "`> \(file)` põe o arquivo na linha 1. A linha 2 não vai atrás: ela copiou o destino, não ficou presa à linha 1."),
            lang.t("`ls` runs and complains through 2, which is still the Terminal.", "O `ls` roda e reclama pelo 2, que ainda é o Terminal."),
            lang.t("The list goes out through 1, to the file. The complaint stayed on the screen.", "A lista sai pelo 1, para o arquivo. A queixa ficou na tela."),
        ]
        case .twice: [
            first,
            lang.t("`> \(file)` opens the file and puts it on row 1, with the position at zero.", "`> \(file)` abre o arquivo e o põe na linha 1, com a posição no zero."),
            lang.t("`2> \(file)` opens the **same file again**. It is another opening, with a position of its own, also at zero.", "`2> \(file)` abre o **mesmo arquivo outra vez**. É outra abertura, com uma posição só dela, também no zero."),
            lang.t("`ls` complains through 2: \(DescriptorSketch.complaint(lang).utf8.count) bytes. Only that opening's position moves on.", "O `ls` reclama pelo 2: \(DescriptorSketch.complaint(lang).utf8.count) bytes. Só a posição dessa abertura avança."),
            lang.t("The list goes out through 1, whose position is still zero, and covers the first \(sketch.states[4].lost) bytes of the complaint. Text was lost, with no warning.", "A lista sai pelo 1, que ainda está no zero, e cobre os primeiros \(sketch.states[4].lost) bytes da queixa. Perdeu-se texto, sem nenhum aviso."),
        ]
        }
    }
}

/// À esquerda os três números, à direita o que está aberto, e um fio de cada número até o alvo dele.
private struct DescriptorBoard: View {
    @Environment(\.textScale) private var scale
    let state: DescriptorSketch.State
    let lang: AppLanguage
    let width: CGFloat

    var body: some View {
        let unit = scale.figureScale
        let wide = min(width, 500 * unit), left = min(150 * unit, wide * 0.36), right = min(200 * unit, wide * 0.42)
        let row = 34 * unit, tall = 3 * row + 20 * unit
        // O Terminal em cima, as aberturas embaixo.
        let places = [CGRect(x: wide - right, y: 6 * unit, width: right, height: 30 * unit)]
            + (0..<2).map { CGRect(x: wide - right, y: (44 + 42 * CGFloat($0)) * unit, width: right, height: 36 * unit) }
        PinBoard(wide, tall + 8 * unit) {
            VStack(spacing: 0) {
                SmallText(lang.t("the table of ls", "a tabela do ls")).frame(height: 18 * unit)
                ForEach(0..<3, id: \.self) { number in descriptor(number).frame(height: row) }
            }
            .frame(width: left)
            .pin(0, 0)
            target(lang.t("Terminal", "Terminal"), detail: nil, tint: Theme.secondary).pin(places[0])
            ForEach(state.openings.indices, id: \.self) { index in
                target(DescriptorSketch.names(lang).output, detail: lang.t("position \(state.openings[index].position)", "posição \(state.openings[index].position)"), tint: ShellInk.glob)
                    .transition(.opacity)
                    .pin(places[index + 1])
            }
            ForEach(0..<3, id: \.self) { number in
                let place = places[state.targets[number].map { $0 + 1 } ?? 0]
                let offset = CGFloat(number - 1) * (state.targets[number] == nil ? 6 : 5) * unit
                WireArrow(from: CGPoint(x: left + 2, y: 18 * unit + row * (CGFloat(number) + 0.5)), to: CGPoint(x: place.minX - 3, y: place.midY + offset), bend: (wide - left - right) * 0.45)
                    .stroke(tint(number), style: StrokeStyle(lineWidth: state.active == number ? 2.5 : 1.5, lineCap: .round))
                    .frame(width: wide, height: tall)
                    .pin(0, 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((0..<3).map { number in "\(number): " + (state.targets[number].map { lang.t("file, opening \($0 + 1), position \(state.openings[$0].position)", "arquivo, abertura \($0 + 1), posição \(state.openings[$0].position)") } ?? "Terminal") }.joined(separator: "; "))
    }

    private func tint(_ number: Int) -> Color { [Theme.secondary, ShellInk.program, ShellInk.error][number] }

    private func descriptor(_ number: Int) -> some View {
        HStack(spacing: 7) {
            Mono("\(number)", color: tint(number), size: 14, weight: .bold)
            SmallText([lang.t("input", "entrada"), lang.t("output", "saída"), lang.t("errors", "erros")][number], color: Theme.text)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 9)
        .frame(maxHeight: .infinity)
        .inkBox(tint(number), lit: state.active == number)
        .padding(.vertical, 2)
    }

    private func target(_ name: String, detail: String?, tint: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: detail == nil ? "display" : "doc")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                .foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 0) {
                Mono(name, size: 11.5, weight: .medium)
                if let detail { SmallText(detail) }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .inkBox(tint)
    }
}

// MARK: Dentro do cano

/// Dois processos e o cano entre eles, em blocos de 16 KiB: cabem quatro. O teste roda os quatro pipelines
/// e confere o `PIPESTATUS`, a saída e o tamanho.
nonisolated struct PipeSketch: Sendable {
    enum Scenario: Int, CaseIterable, Sendable { case slowReader, readerLeaves, fits, waitsForTheEnd }
    enum Writer: Equatable, Sendable { case running, blocked, ended, killed }
    enum Reader: Equatable, Sendable { case running, waiting, ended }

    struct State: Equatable, Sendable {
        var writer = Writer.running
        var reader = Reader.waiting
        var written = 0
        var read = 0
        var output = ""
        var inside: Int { written - read }
    }

    static let capacity = 4
    static let blockBytes = 16384

    let scenario: Scenario
    let states: [State]
    /// Quantos blocos o escritor tem para escrever.
    let total: Int

    var commands: (writer: String, reader: String) {
        switch scenario {
        case .slowReader: ("seq 1 20000", "while read n; …")
        case .readerLeaves: ("seq 1 40000", "head -n 1")
        case .fits: ("seq 1 100", "head -n 1")
        case .waitsForTheEnd: ("seq 1 100", "wc -l")
        }
    }

    var pipeline: String {
        switch scenario {
        case .slowReader: "seq 1 20000 | while read n; do :; done"
        default: "\(commands.writer) | \(commands.reader)"
        }
    }

    var status: String { scenario == .readerLeaves ? "141 0" : "0 0" }

    init(_ scenario: Scenario) {
        self.scenario = scenario
        let total = switch scenario {
        case .slowReader: 7
        // Mais que dois canos cheios: o `head` pode ler um inteiro antes de sair, e com menos o `seq` às vezes acabava com 0.
        case .readerLeaves: 14
        case .fits, .waitsForTheEnd: 1
        }
        self.total = total
        var state = State(), states = [state]
        func frame(_ change: () -> Void) {
            change()
            states.append(state)
        }
        func write(_ blocks: Int) {
            state.written += blocks
            state.writer = state.written == total ? .ended : state.inside == Self.capacity ? .blocked : .running
        }
        switch scenario {
        case .slowReader:
            frame { write(2); state.reader = .running }
            frame { write(2) }
            frame { state.read += 1; state.writer = .running }
            frame { write(1) }
            frame { state.read += 2; write(2) }
            frame { state.read = total }
            frame { state.reader = .ended }
        case .readerLeaves:
            frame { write(2); state.reader = .running }
            frame { state.read += 1; state.output = "1"; write(1) }
            frame { state.reader = .ended }
            frame { state.writer = .killed }
        case .fits:
            frame { write(1) }
            frame { state.read = 1; state.reader = .running; state.output = "1" }
            frame { state.reader = .ended }
        case .waitsForTheEnd:
            frame { write(1) }
            frame { state.read = 1; state.reader = .running }
            frame { state.reader = .ended; state.output = "100" }
        }
        self.states = states
    }
}

private struct PipelineFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var scenario = PipeSketch.Scenario.slowReader

    var body: some View {
        let sketch = PipeSketch(scenario)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Scenario", "Cenário"), selection: $scenario, options: [
                (.slowReader, lang.t("slow reader", "leitor lento")), (.readerLeaves, lang.t("reader leaves", "leitor vai embora")),
                (.fits, lang.t("little output", "pouca saída")), (.waitsForTheEnd, lang.t("waiting for the end", "à espera do fim")),
            ])
            ScriptText(sketch.pipeline, size: 13)
            FigureSteps(notes: notes, pace: .milliseconds(2100)) { step in
                VStack(spacing: 14) {
                    WithWidth { width in PipeBoard(sketch: sketch, state: sketch.states[step], width: width) }
                    FlowLayout(spacing: 8) {
                        ValueChip(name: lang.t("screen", "tela"), value: sketch.states[step].output.isEmpty ? lang.t("(nothing)", "(nada)") : sketch.states[step].output, tint: Theme.secondary)
                        ValueChip(name: "PIPESTATUS", value: step == sketch.states.count - 1 ? sketch.status : "…", tint: step < sketch.states.count - 1 ? Theme.secondary : sketch.status == "0 0" ? Theme.pass : ShellInk.error)
                    }
                }
            }
            .id(scenario)
        }
    }

    private var notes: [String] {
        switch scenario {
        case .slowReader: [
            lang.t("Both start together. Each block is worth 16 KiB, and the pipe holds four: 64 KiB. The drawing is schematic, the sizes are real.", "Os dois começam juntos. Cada bloco vale 16 KiB, e no cano cabem quatro: 64 KiB. O desenho é esquemático, os tamanhos são os de verdade."),
            lang.t("`seq` writes, and the reader is already at work on the first lines. Nobody waited for `seq` to finish.", "O `seq` escreve, e o leitor já trabalha nas primeiras linhas. Ninguém esperou o `seq` terminar."),
            lang.t("The pipe is full. The system puts `seq` on hold in the middle of a write, until there is room.", "O cano encheu. O sistema segura o `seq` no meio de uma escrita, até haver espaço."),
            lang.t("The reader takes a block. There is room, and `seq` is woken up.", "O leitor tira um bloco. Há espaço, e o `seq` é acordado."),
            lang.t("It writes one more and stops again. The slower side sets the pace.", "Ele escreve mais um e para de novo. Quem dita o ritmo é o lado mais lento."),
            lang.t("With the last two blocks delivered, `seq` ends with 0 and closes its end of the pipe.", "Com os dois últimos blocos entregues, o `seq` termina com 0 e fecha a ponta dele do cano."),
            lang.t("What was in the pipe is still there. The reader takes it all.", "O que estava no cano continua lá. O leitor tira tudo."),
            lang.t("Empty pipe, nobody writing: the next `read` gets the end of the input, and the loop ends.", "Cano vazio e ninguém escrevendo: o próximo `read` recebe o fim da entrada, e o laço acaba."),
        ]
        case .readerLeaves: [
            lang.t("A `seq` twice as long, with 14 blocks to write. The reader only wants one line.", "Um `seq` com o dobro, 14 blocos para escrever. O leitor só quer uma linha."),
            lang.t("`seq` writes the first blocks.", "O `seq` escreve os primeiros blocos."),
            lang.t("`head` takes a block, finds its line and prints it. `seq` keeps writing.", "O `head` tira um bloco, acha a linha dele e a imprime. O `seq` continua escrevendo."),
            lang.t("`head` ends with 0. The pipe has nobody left to read it.", "O `head` termina com 0. O cano ficou sem ninguém para ler."),
            lang.t("At its next write, `seq` gets SIGPIPE and dies: 128 + 13 = 141. What was in the pipe is thrown away.", "Na escrita seguinte, o `seq` recebe o SIGPIPE e morre: 128 + 13 = 141. O que havia no cano é jogado fora."),
        ]
        case .fits: [
            lang.t("Now `seq` has only 292 bytes to write.", "Agora o `seq` só tem 292 bytes para escrever."),
            lang.t("They all fit in the pipe. `seq` ends with 0 before anyone reads.", "Todos cabem no cano. O `seq` termina com 0 antes de alguém ler."),
            lang.t("`head` takes what is there and prints its line.", "O `head` tira o que está lá e imprime a linha dele."),
            lang.t("`head` ends. `seq` was already gone, so nobody dies: `0 0`. Same command as before, less output.", "O `head` termina. O `seq` já tinha ido embora, e ninguém morre: `0 0`. É o comando do cenário anterior, com menos saída."),
        ]
        case .waitsForTheEnd: [
            lang.t("`wc -l` counts lines, and only knows the answer at the end.", "O `wc -l` conta linhas, e só sabe a resposta no fim."),
            lang.t("`seq` writes everything, ends with 0 and closes its end.", "O `seq` escreve tudo, termina com 0 e fecha a ponta dele."),
            lang.t("`wc` has read the 100 lines, but does not know they were the last ones. It asks for more.", "O `wc` já leu as 100 linhas, mas não sabe que eram as últimas. Ele pede mais."),
            lang.t("Empty pipe and no writer left: that is the end of the input. Only now does `wc` print.", "Cano vazio e nenhum escritor: isto é o fim da entrada. Só agora o `wc` imprime."),
        ]
        }
    }
}

private struct PipeBoard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let sketch: PipeSketch
    let state: PipeSketch.State
    let width: CGFloat

    var body: some View {
        let unit = scale.figureScale
        let wide = min(width, 640 * unit), stacked = wide < 480 * unit
        let box = CGSize(width: stacked ? min(wide, 250 * unit) : 172 * unit, height: 66 * unit)
        let pipeWide = stacked ? min(wide, 210 * unit) : wide - box.width * 2 - 34 * unit, pipeTall = 40 * unit
        let writer = CGRect(origin: CGPoint(x: stacked ? (wide - box.width) / 2 : 0, y: 0), size: box)
        let pipe = stacked ? CGRect(x: (wide - pipeWide) / 2, y: box.height + 34 * unit, width: pipeWide, height: pipeTall) : CGRect(x: box.width + 17 * unit, y: (box.height - pipeTall) / 2, width: pipeWide, height: pipeTall)
        let reader = CGRect(origin: CGPoint(x: stacked ? (wide - box.width) / 2 : wide - box.width, y: stacked ? pipe.maxY + 16 * unit : 0), size: box)
        let slot = (pipe.width - 10 * unit) / CGFloat(PipeSketch.capacity)
        PinBoard(wide, stacked ? reader.maxY : box.height + 22 * unit) {
            process(sketch.commands.writer, writerWord, writerTint, lang.t("\(sketch.total - state.written) to go", "faltam \(sketch.total - state.written)")).pin(writer)
            process(sketch.commands.reader, readerWord, readerTint, nil).pin(reader)
            RoundedRectangle(cornerRadius: pipeTall / 2, style: .continuous)
                .fill(Theme.fill)
                .overlay(RoundedRectangle(cornerRadius: pipeTall / 2, style: .continuous).strokeBorder(state.writer == .blocked ? ShellInk.now : Theme.tertiary.opacity(0.6), lineWidth: 1.5))
                .pin(pipe)
            SmallText(lang.t("pipe: \(state.inside) of 4", "cano: \(state.inside) de 4"), color: state.writer == .blocked ? ShellInk.now : Theme.secondary, strong: state.writer == .blocked)
                .pin(pipe.midX, stacked ? pipe.minY - 4 * unit : pipe.maxY + 4 * unit, stacked ? .bottom : .top)
            ForEach(0..<sketch.total, id: \.self) { block in
                let place = spot(block, writer: writer, reader: reader, pipe: pipe, slot: slot, unit: unit)
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(ShellInk.value.opacity(0.85))
                    .frame(width: max(min(slot - 6 * unit, 30 * unit), 8), height: pipeTall - 16 * unit)
                    .opacity(place.shown ? 1 : 0)
                    .pin(place.point.x, place.point.y, .center)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(sketch.commands.writer): \(writerWord). " + lang.t("Pipe: \(state.inside) of 4. ", "Cano: \(state.inside) de 4. ") + "\(sketch.commands.reader): \(readerWord)")
    }

    /// Os blocos entram pela ponta do escritor e se juntam do lado do leitor.
    private func spot(_ block: Int, writer: CGRect, reader: CGRect, pipe: CGRect, slot: CGFloat, unit: CGFloat) -> (point: CGPoint, shown: Bool) {
        if block >= state.written { return (CGPoint(x: writer.midX, y: writer.midY), false) }
        if block < state.read { return (CGPoint(x: reader.midX, y: reader.midY), false) }
        return (CGPoint(x: pipe.maxX - 5 * unit - slot * (CGFloat(block - state.read) + 0.5), y: pipe.midY), true)
    }

    private func process(_ command: String, _ word: String, _ tint: Color, _ left: String?) -> some View {
        VStack(spacing: 4) {
            Mono(command, size: 12.5, weight: .semibold)
            HStack(spacing: 6) {
                SmallText(word, color: tint, strong: true)
                if let left { SmallText("· " + left) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .inkBox(tint, radius: Theme.innerRadius)
    }

    private var writerWord: String {
        switch state.writer {
        case .running: lang.t("running", "rodando")
        case .blocked: lang.t("waiting for room", "esperando espaço")
        case .ended: lang.t("ended: 0", "terminou: 0")
        case .killed: lang.t("killed: 141", "morto: 141")
        }
    }

    private var readerWord: String {
        switch state.reader {
        case .running: lang.t("running", "rodando")
        case .waiting: lang.t("waiting for data", "esperando dados")
        case .ended: lang.t("ended: 0", "terminou: 0")
        }
    }

    private var writerTint: Color {
        switch state.writer {
        case .running: ShellInk.program
        case .blocked: ShellInk.now
        case .ended: Theme.pass
        case .killed: ShellInk.error
        }
    }

    private var readerTint: Color {
        switch state.reader {
        case .running: ShellInk.program
        case .waiting: ShellInk.now
        case .ended: Theme.pass
        }
    }
}
