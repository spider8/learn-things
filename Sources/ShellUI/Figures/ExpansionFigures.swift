import LearnCore
import LearnUI
import SwiftUI

enum ExpansionFigures: String, FigureGroup {
    case trimEnds = "trim-ends"
    case globMatch = "glob-match"
    case expansionOrder = "expansion-order"

    var body: some View {
        switch self {
        case .trimEnds: TrimEndsFigure()
        case .globMatch: GlobMatchFigure()
        case .expansionOrder: ExpansionOrderFigure()
        }
    }
}

// MARK: Cortar as pontas

private struct TrimEndsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var op = TrimSketch.Operator.shortEnd
    @State private var value = 0
    @State private var slash = false
    @State private var typed: String?

    static func values(_ lang: AppLanguage) -> [String] {
        ["backup.2026.tar.gz", lang == .pt ? "relatorios/2026/vendas.final.csv" : "reports/2026/sales.final.csv", lang == .pt ? "semponto" : "nodot"]
    }

    var body: some View {
        let values = Self.values(lang)
        let sample = op.fromStart ? "*" + (slash ? "/" : ".") : (slash ? "/" : ".") + "*"
        let pattern = typed ?? sample
        let unknown = pattern.first { TrimSketch.unknown.contains($0) }
        // Sem saber ler o padrão, a figura não corta nada.
        let sketch = TrimSketch(values[value], op, unknown == nil ? pattern : "")
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Value", "Valor"), selection: Binding { value } set: { value = $0; typed = nil }, options: values.enumerated().map { ($0, $1) })
            FlowLayout(spacing: 12) {
                FigurePicker(label: lang.t("Operator", "Operador"), selection: $op, options: TrimSketch.Operator.allCases.map { ($0, $0.rawValue) })
                    .frame(width: 190 * scale.figureScale)
                FigurePicker(label: lang.t("Up to", "Até"), selection: Binding { typed == nil ? slash : nil } set: { slash = $0 ?? slash; typed = nil },
                             options: [(false, lang.t("the dot", "o ponto")), (true, lang.t("the slash", "a barra"))] + (typed == nil ? [] : [(nil, lang.t("yours", "o seu"))]))
                    .frame(width: (typed == nil ? 170 : 220) * scale.figureScale)
            }
            HStack(spacing: 2) {
                Mono("${" + lang.t("name", "nome"), color: Theme.secondary, size: 14)
                Mono(op.rawValue, color: TokenPalette.keyword, size: 14, weight: .bold)
                SketchField(label: lang.t("Pattern", "Padrão"), text: Binding { pattern } set: { typed = $0 == sample ? nil : $0 }, limit: 12, width: 110)
                Mono("}", color: Theme.secondary, size: 14)
            }
            WithWidth { width in TrimBoard(sketch: sketch, op: op, width: width) }
            FigureNote(unknown.map(beyond) ?? note(sketch), color: unknown == nil ? Theme.secondary : Theme.warn, reserving: [String(repeating: "a", count: 100)], lines: .center)
        }
        .moves([op.rawValue, pattern, values[value]])
    }

    private func beyond(_ char: Character) -> String {
        lang.t("This drawing does not know what \(charCode(char)) does in a pattern. It knows letters, `*`, `?` and `[ ]`.", "Este desenho não sabe o que o \(charCode(char)) faz num padrão. Ele conhece letras, `*`, `?` e `[ ]`.")
    }

    private func note(_ sketch: TrimSketch) -> String {
        let end = op.fromStart ? lang.t("start", "começo") : lang.t("end", "fim")
        if sketch.candidates.filter({ $0 > 0 }).isEmpty { return lang.t("Nothing matches from the \(end), so nothing was cut: the whole value comes back.", "Nada casa a partir do \(end), e nada foi cortado: o valor volta inteiro.") }
        if sketch.cut == 0 { return lang.t("The pattern also matches nothing at all, and the smallest cut is an empty one.", "O padrão casa até com nada, e o menor corte é um corte vazio.") }
        if sketch.candidates.count == 1 { return lang.t("From the \(end) there is a single cut that matches: one symbol or two, the same result.", "A partir do \(end) só há um corte que casa: com um símbolo ou com dois, dá no mesmo.") }
        return op.longest
            ? lang.t("From the \(end), \(sketch.candidates.count) cuts match. Two symbols take the largest.", "A partir do \(end), \(sketch.candidates.count) cortes casam. Dois símbolos ficam com o maior.")
            : lang.t("From the \(end), \(sketch.candidates.count) cuts match. One symbol takes the smallest.", "A partir do \(end), \(sketch.candidates.count) cortes casam. Um símbolo fica com o menor.")
    }
}

/// O valor em caracteres, os cortes que casam marcados embaixo, e o que sobra.
private struct TrimBoard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let sketch: TrimSketch
    let op: TrimSketch.Operator
    let width: CGFloat

    var body: some View {
        let chars = Array(sketch.value), unit = scale.figureScale
        let perRow = max(min(chars.count, Int(width / (11.5 * unit))), 1)
        let cell = min(17 * unit, width / CGFloat(perRow)), tall = 27 * unit, row = tall + 22 * unit
        let rows = (chars.count - 1) / perRow + 1, bottom = row * CGFloat(rows) + 22 * unit
        let left = (width - cell * CGFloat(perRow)) / 2
        let spot = { (index: Int) in CGPoint(x: left + cell * CGFloat(index % perRow), y: row * CGFloat(index / perRow)) }
        let gone = op.fromStart ? 0..<sketch.cut : chars.count - sketch.cut..<chars.count
        let kept = chars.indices.filter { !gone.contains($0) }
        let keptLeft = (width - cell * CGFloat(min(kept.count, perRow))) / 2
        PinBoard(width, bottom + (tall + 3) * CGFloat(rows)) {
            ForEach(chars.indices, id: \.self) { index in
                letter(chars[index], cell, tall, lost: gone.contains(index)).pin(spot(index).x, spot(index).y)
            }
            ForEach(sketch.candidates.filter { $0 > 0 }, id: \.self) { size in
                // A marca fica na borda de dentro do corte.
                let index = op.fromStart ? size - 1 : chars.count - size
                let chosen = size == sketch.cut
                Image(systemName: chosen ? "scissors" : "circle.fill")
                    .font(.system(size: chosen ? 13 * unit : 5 * unit, weight: .bold))
                    .foregroundStyle(chosen ? Theme.fail : Theme.secondary)
                    .frame(width: cell, height: 18 * unit)
                    .pin(spot(index).x, spot(index).y + tall + 1)
            }
            SmallText(lang.t("what is left", "o que sobra")).pin(width / 2, bottom - 4, .bottom)
            ForEach(chars.indices, id: \.self) { index in
                let place = kept.firstIndex(of: index)
                letter(chars[index], cell, tall, lost: false, tint: ShellInk.value)
                    .opacity(place == nil ? 0 : 1)
                    .pin(place.map { keptLeft + cell * CGFloat($0 % perRow) } ?? spot(index).x, place.map { bottom + (tall + 3) * CGFloat($0 / perRow) } ?? spot(index).y)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("\(sketch.value) becomes \(sketch.result)", "\(sketch.value) vira \(sketch.result)"))
    }

    private func letter(_ char: Character, _ cell: CGFloat, _ tall: CGFloat, lost: Bool, tint: Color = Theme.secondary) -> some View {
        Text(verbatim: String(char))
            .font(.system(size: max(min(cell * 0.95, 15 * scale.figureScale), Theme.minimumSize), weight: .medium, design: .monospaced))
            .foregroundStyle(lost ? Theme.fail : Theme.text)
            .fixedSize()
            .frame(width: max(cell - 1, 1), height: tall)
            .background((lost ? Theme.fail : tint).opacity(lost ? 0.2 : 0.13), in: RoundedRectangle(cornerRadius: 3, style: .continuous))
            .overlay {
                if lost { Rectangle().fill(Theme.fail).frame(height: 1.5) }
            }
            .frame(width: cell)
    }
}

// MARK: Globs

nonisolated enum GlobExample {
    static func files(_ lang: AppLanguage) -> [String] { ["a1.jpg", "a2.jpg", "b1.jpg", "b10.jpg", "c1.png", lang == .pt ? ".oculta.jpg" : ".hidden.jpg"] }
    static let patterns = ["*.jpg", "?1.*", "[ab]1.jpg", "[!a]*", ".*.jpg"]
}

/// O que o `echo` recebe de um texto qualquer escrito depois dele, na pasta da figura. É o motor da figura das cinco
/// fases; o teste compara com o bash e com o zsh.
nonisolated struct GlobSketch: Sendable {
    let words: [ExpansionSketch.Word]
    /// O texto tem chaves que o shell copiou antes de olhar a pasta.
    let hasBraces: Bool
    let patterns: [GlobPattern]
    /// Um padrão que não achou nada fica como foi escrito.
    let hasLeftover: Bool
    let unknown: Character?
    private let files: [String]

    init(_ text: String, _ lang: AppLanguage) {
        files = GlobExample.files(lang)
        let sketch = ExpansionSketch("echo " + text, variables: [:], files: files)
        let slashes = text.reversed().prefix { $0 == "\\" }.count
        // Não há variável nenhuma nesta figura, e uma `\` no fim da linha emendaria a de baixo.
        unknown = if text.contains("$") { "$" } else if slashes % 2 == 1 { "\\" } else {
            switch sketch.problem {
            case .beyond(let char): char
            case .openQuote: text.first { $0 == "'" || $0 == "\"" }
            case .emptyCommand: ";"
            case nil: nil
            }
        }
        let known = unknown == nil, phases = sketch.phases
        let words = known ? Array(phases[ExpansionSketch.Phase.quotes.rawValue].dropFirst()) : []
        self.words = words
        hasBraces = known && phases[ExpansionSketch.Phase.braces.rawValue].map(\.text) != phases[ExpansionSketch.Phase.typed.rawValue].map(\.text)
        patterns = known ? sketch.patterns : []
        hasLeftover = patterns.contains { pattern in !words.contains { $0.origin == .file && pattern.matchesFile($0.text) } }
    }

    var argv: [String] { words.map(\.text) }
    /// A pasta atual e a de cima, que no bash 3.2 casam com `.*`.
    var hasDots: Bool { words.contains { $0.origin == .file && ($0.text == "." || $0.text == "..") } }
    /// O zsh reclama de um padrão que não acha nada, e nunca devolve `.` nem `..`.
    var zshDiffers: Bool { hasLeftover || hasDots || !byDictionary.isEmpty }
    /// Os nomes que só entram, ou só ficam de fora, porque o intervalo do bash segue a ordem do idioma.
    var byDictionary: [String] { files.filter { file in patterns.contains { $0.dependsOnOrder(file) } } }

    /// Para cada letra do nome, se um curinga a cobriu; nulo, se nenhum padrão achou o arquivo.
    func owners(of file: String) -> [Bool]? { patterns.first { $0.matchesFile(file) }?.owners(of: file) }
    /// O arquivo só ficou de fora por causa do ponto do começo.
    func missesTheDot(_ file: String) -> Bool { file.hasPrefix(".") && owners(of: file) == nil && patterns.contains { $0.owners(of: file) != nil } }
}

private struct GlobMatchFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var choice = 0
    @State private var typed: String?

    var body: some View {
        let pattern = typed ?? GlobExample.patterns[choice]
        let sketch = GlobSketch(pattern, lang)
        VStack(spacing: 14) {
            SamplePicker(label: lang.t("Pattern", "Padrão"), titles: GlobExample.patterns, choice: $choice, typed: $typed)
            HStack(spacing: 8) {
                Mono("echo", color: ShellInk.program, size: 14, weight: .semibold)
                SketchField(label: lang.t("Pattern", "Padrão"), text: Binding { pattern } set: { typed = $0 }, limit: 14, width: 150)
            }
            FlowLayout(spacing: 7) {
                ForEach(GlobExample.files(lang), id: \.self) { file in tile(file, sketch).frame(width: 105 * scale.figureScale) }
            }
            VStack(spacing: 6) {
                SmallText(lang.t("what echo receives", "o que o echo recebe"))
                ArgvBoxes(sketch.words.enumerated().map { ArgBox($1.text, id: "\($0) \($1.text)", tint: $1.origin == .file ? ShellInk.glob : ShellInk.argument) }, first: 1, counts: sketch.unknown == nil)
                    .opacity(sketch.unknown == nil ? 1 : 0.4)
            }
            FigureNote(note(pattern, sketch), color: sketch.unknown == nil ? Theme.secondary : Theme.warn,
                       reserving: (GlobExample.patterns + ["{a,b}1.jpg", "{a,b}*", ".*", "z*", "[A-Z]*"]).map { note($0, GlobSketch($0, lang)) }, lines: .center)
        }
        .moves(pattern)
    }

    private func tile(_ file: String, _ sketch: GlobSketch) -> some View {
        let owners = sketch.owners(of: file), lit = owners != nil, hidden = sketch.missesTheDot(file)
        return VStack(spacing: 2) {
            Text(zip(file, lit ? owners ?? [] : Array(repeating: false, count: file.count)).reduce(into: AttributedString()) { all, piece in
                var letter = AttributedString(String(piece.0))
                letter.foregroundColor = !lit ? Theme.secondary : piece.1 ? ShellInk.glob : Theme.text
                all += letter
            })
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .fixedSize()
            SmallText(hidden ? lang.t("starts with a dot", "começa com ponto") : lit ? lang.t("matches", "casa") : lang.t("no", "não"), color: lit ? ShellInk.glob : hidden ? Theme.warn : Theme.tertiary)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .inkBox(lit ? ShellInk.glob : Theme.tertiary, lit: lit)
        .accessibilityElement(children: .combine)
    }

    private func note(_ pattern: String, _ sketch: GlobSketch) -> String {
        if let unknown = sketch.unknown { return lang.t("This drawing does not know what \(charCode(unknown)) does here. It knows braces, quotes, `*`, `?` and `[ ]`.", "Este desenho não sabe o que o \(charCode(unknown)) faz aqui. Ele conhece chaves, aspas, `*`, `?` e `[ ]`.") }
        if sketch.patterns.isEmpty {
            return sketch.hasBraces
                ? lang.t("Braces copy text and do not look at the folder: every item comes out, whether the file exists or not.", "As chaves copiam texto e não olham a pasta: sai cada item, exista o arquivo ou não.")
                : lang.t("With no `*`, `?` or `[` outside quotes, this is not a pattern, and the shell does not look at the folder.", "Sem `*`, `?` nem `[` fora de aspas, isto não é um padrão, e o shell nem olha a pasta.")
        }
        if sketch.hasDots { return lang.t("In bash 3.2, `.*` also matches `.` and `..`, the current folder and the one above. `zsh` leaves those two out. For the hidden files alone, write `.[!.]*`.", "No bash 3.2, o `.*` pega também `.` e `..`, a pasta atual e a de cima. O `zsh` deixa os dois de fora. Para pegar só os ocultos, escreva `.[!.]*`.") }
        if !sketch.byDictionary.isEmpty { return lang.t("In the bash of macOS, a range follows the language, `aAbBcC…`: `[A-Z]` starts after the `a` and takes the `b`. For uppercase only, write `[[:upper:]]`. `zsh` goes by the code of each letter.", "No bash do macOS, o intervalo segue a ordem do idioma, `aAbBcC…`: o `[A-Z]` começa depois do `a` e pega o `b`. Para só maiúsculas, escreva `[[:upper:]]`. O `zsh` vai pelo código de cada letra.") }
        if sketch.hasLeftover { return lang.t("A pattern that matches nothing stays as it was written, and that is what the command receives. `zsh` stops instead, with `no matches found`.", "Um padrão que não casa com nada fica como foi escrito, e é isso que o comando recebe. O `zsh`, em vez disso, para com `no matches found`.") }
        if sketch.hasBraces { return lang.t("The braces go first and copy the text. Each copy is then a pattern of its own, and looks at the folder by itself.", "As chaves vêm primeiro e copiam o texto. Depois, cada cópia é um padrão à parte, e procura na pasta sozinha.") }
        return switch pattern {
        case "*.jpg": lang.t("`*` covers any stretch, even an empty one. The hidden file stays out: `*` does not take a leading dot.", "O `*` cobre qualquer trecho, até um vazio. O arquivo oculto fica de fora: o `*` não pega um ponto no começo do nome.")
        case "?1.*": lang.t("`?` is exactly one character, so `b10.jpg` does not fit: after the `1` there should be a dot.", "O `?` é exatamente um caractere, e `b10.jpg` não serve: depois do `1` devia vir o ponto.")
        case "[ab]1.jpg": lang.t("The brackets are one character, picked from the list.", "Os colchetes são um caractere, escolhido na lista.")
        case "[!a]*": lang.t("Any first character but `a`. The dot at the start does not count here either: it has to be written.", "Qualquer primeiro caractere menos o `a`. O ponto do começo também não entra aqui: ele precisa estar escrito.")
        case ".*.jpg": lang.t("With the dot written in the pattern, the hidden file shows up, and only it.", "Com o ponto escrito no padrão, o arquivo oculto aparece, e só ele.")
        default: lang.t("The coloured letters are the ones a wildcard covered.", "As letras coloridas são as que um curinga cobriu.")
        }
    }
}

// MARK: A ordem das expansões

nonisolated enum OrderExample {
    static func variables(_ lang: AppLanguage) -> [(name: String, value: String)] {
        lang == .pt ? [("n", "2"), ("opcoes", "-p -v"), ("pasta", "minhas fotos"), ("p", "*.jpg")] : [("n", "2"), ("options", "-p -v"), ("folder", "my photos"), ("p", "*.jpg")]
    }

    static func files(_ lang: AppLanguage) -> [String] { ["1", "10", "2"].map { (lang == .pt ? "foto" : "photo") + $0 + ".jpg" } }
    static func folder(_ lang: AppLanguage) -> String { lang == .pt ? "minhas fotos" : "my photos" }

    static func lines(_ lang: AppLanguage) -> [String] {
        [lang == .pt ? "cp $opcoes foto{1,$n}*.jpg \"$pasta\"/" : "cp $options photo{1,$n}*.jpg \"$folder\"/", "echo {1..$n}", "echo $n{a,b}", "echo $p \"$p\""]
    }

    static func sketch(_ line: String, _ lang: AppLanguage) -> ExpansionSketch {
        ExpansionSketch(line, variables: Dictionary(uniqueKeysWithValues: variables(lang).map { ($0.name, $0.value) }), files: files(lang), folders: [folder(lang)])
    }
}

private struct ExpansionOrderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var choice = 0
    @State private var typed: String?
    @State private var step = 0

    var body: some View {
        let lines = OrderExample.lines(lang)
        let line = typed ?? lines[choice]
        let sketch = OrderExample.sketch(line, lang)
        VStack(spacing: 14) {
            SamplePicker(label: lang.t("Line", "Linha"), titles: ["cp …", "echo {1..$n}", "echo $n{a,b}", "echo $p \"$p\""], choice: $choice, typed: $typed)
                .onChange(of: choice) { step = 0 }
            SketchField(label: lang.t("Type a line", "Digite uma linha"), text: Binding { line } set: { typed = $0 }, limit: 44, width: 370)
            VStack(spacing: 6) {
                shelf(lang.t("variables:", "variáveis:"), OrderExample.variables(lang).map { "\($0.name)='\($0.value)'" }, ShellInk.value)
                shelf(lang.t("the folder:", "a pasta:"), OrderExample.files(lang) + [OrderExample.folder(lang) + "/"], ShellInk.glob)
            }
            SteppedFigure(step: $step, notes: notes(sketch), pace: .milliseconds(2200), controlsFirst: true) { step in
                WithWidth { width in
                    VStack(spacing: 6) {
                        ForEach(ExpansionSketch.Phase.allCases, id: \.self) { row(sketch, $0, step, width) }
                    }
                }
            }
        }
    }

    private func shelf(_ title: String, _ items: [String], _ tint: Color) -> some View {
        FlowLayout(spacing: 6) {
            SmallText(title).padding(.vertical, 4)
            ForEach(items, id: \.self) { item in
                Mono(item, color: tint, size: 11)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .inkBox(tint, lit: false)
            }
        }
    }

    private func name(_ phase: ExpansionSketch.Phase) -> String {
        switch phase {
        case .typed: lang.t("as typed", "como foi digitada")
        case .braces: lang.t("1. braces", "1. chaves")
        case .variables: lang.t("2. variables", "2. variáveis")
        case .splitting: lang.t("3. splitting", "3. divisão")
        case .globs: lang.t("4. file names", "4. nomes de arquivo")
        case .quotes: lang.t("5. quotes go", "5. as aspas somem")
        }
    }

    private func row(_ sketch: ExpansionSketch, _ phase: ExpansionSketch.Phase, _ step: Int, _ width: CGFloat) -> some View {
        let words = sketch.phases[phase.rawValue], seen = phase.rawValue <= step, now = phase.rawValue == step
        let changed = phase != .typed && words.map(\.text) != sketch.phases[phase.rawValue - 1].map(\.text)
        let side = width >= 620 * scale.figureScale
        let title = 128 * scale.figureScale, count = 66 * scale.figureScale
        let head = SmallText(name(phase), color: now ? Theme.text : Theme.secondary, strong: now)
        let tail = SmallText(lang.many(words.count, "word", "words", "palavra", "palavras"), color: now && changed ? ShellInk.now : Theme.secondary, strong: now && changed)
        return Button { self.step = phase.rawValue } label: {
            Group {
                if side {
                    HStack(spacing: 8) {
                        head.frame(width: title, alignment: .leading)
                        board(words, width - title - count - 36, phase).frame(maxWidth: .infinity).opacity(seen ? 1 : 0)
                        tail.frame(width: count, alignment: .trailing).opacity(seen ? 1 : 0)
                    }
                } else {
                    VStack(spacing: 3) {
                        HStack {
                            head
                            Spacer()
                            tail.opacity(seen ? 1 : 0)
                        }
                        board(words, width - 20, phase).opacity(seen ? 1 : 0)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(ShellInk.now.opacity(now ? 0.1 : 0), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(ShellInk.now.opacity(now ? 0.5 : 0)))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(now ? .isSelected : [])
    }

    private func board(_ words: [ExpansionSketch.Word], _ width: CGFloat, _ phase: ExpansionSketch.Phase) -> some View {
        WordBoard(words, width: max(width, 60), size: 12, shield: phase != .quotes)
    }

    private func notes(_ sketch: ExpansionSketch) -> [String] {
        if let problem = sketch.problem {
            let text: String = if case .beyond(let char) = problem {
                lang.t("This drawing does not know what \(MarkdownText.code("\(char)")) does here. It knows braces, `$name`, quotes, `*`, `?` and `[ ]`.", "Este desenho não sabe o que o \(MarkdownText.code("\(char)")) faz aqui. Ele conhece chaves, `$nome`, aspas, `*`, `?` e `[ ]`.")
            } else {
                lang.t("A quote was opened and not closed.", "Uma aspa abriu e não fechou.")
            }
            return Array(repeating: text, count: 6)
        }
        let phases = sketch.phases
        let texts = phases.map { $0.map(\.text) }
        func has(_ phase: Int, _ chars: String) -> Bool { phases[phase].contains { $0.marks.contains { $0.isBare && chars.contains($0.char) } } }
        let shielded = phases[2].contains { $0.marks.contains { $0.origin == .value && $0.protected && $0.char == " " } }
        return [
            lang.t("The line cut into words, on the spaces outside quotes. Click a phase to go to it.", "A linha cortada em palavras, nos espaços fora das aspas. Clique numa fase para ir até ela."),
            texts[1] != texts[0]
                ? lang.t("Braces come first and only copy text. Nobody knows yet what the variables hold.", "As chaves vêm primeiro e só copiam texto. Ninguém sabe ainda o que as variáveis guardam.")
                : has(0, "{")
                ? lang.t("Braces come first. `$n` is not a number yet, so bash sees no sequence here and lets the text through.", "As chaves vêm primeiro. O `$n` ainda não é um número, e o bash não vê sequência nenhuma aqui: deixa o texto passar.")
                : lang.t("Braces come first. There are none on this line.", "As chaves vêm primeiro. Não há nenhuma nesta linha."),
            texts[2] != texts[1]
                ? texts[2].contains("")
                    ? lang.t("Each `$name` becomes its value. A name that does not exist becomes nothing, and the word is left empty.", "Cada `$nome` vira o valor dele. Um nome que não existe vira nada, e a palavra fica vazia.")
                    : lang.t("Each `$name` becomes its value. What came from a variable is in orange. The braces do not come back to look at it.", "Cada `$nome` vira o valor dele. O que veio de uma variável está em laranja. As chaves não voltam para olhar.")
                : lang.t("Variables. There is no `$name` to replace.", "Variáveis. Não há nenhum `$nome` para trocar."),
            texts[3] != texts[2]
                ? texts[2].contains("")
                    ? lang.t("Splitting: an empty word with no quotes is thrown away.", "Divisão: uma palavra vazia e sem aspas é jogada fora.")
                    : shielded
                    ? lang.t("Splitting: the orange text outside quotes is cut on its spaces. The one inside quotes also has a space, and stays whole.", "Divisão: o texto laranja fora das aspas é cortado nos espaços. O que está entre aspas também tem espaço, e fica inteiro.")
                    : lang.t("Splitting: the orange text outside quotes is cut on its spaces.", "Divisão: o texto laranja fora das aspas é cortado nos espaços.")
                : lang.t("Splitting: only orange text outside quotes, and there is no space to cut on.", "Divisão: só o texto laranja fora das aspas, e não há espaço onde cortar."),
            texts[4] != texts[3]
                ? lang.t("Each pattern outside quotes becomes the names in the folder, in alphabetical order.", "Cada padrão fora das aspas vira os nomes da pasta, em ordem alfabética.")
                : lang.t("File names: no pattern outside quotes matches anything.", "Nomes de arquivo: nenhum padrão fora das aspas casa com nada."),
            lang.t("The quotes go away, and this is the list the command receives: \(lang.many(texts[5].count, "item", "items", "item", "itens")), counting its name.", "As aspas vão embora, e esta é a lista que o comando recebe: \(lang.many(texts[5].count, "item", "items", "item", "itens")), contando o nome dele."),
        ]
    }
}
