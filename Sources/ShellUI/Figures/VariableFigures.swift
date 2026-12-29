import CodeUI
import LearnCore
import LearnUI
import SwiftUI

enum VariableFigures: String, FigureGroup {
    case quotingThreeWays = "quoting-three-ways"
    case environmentCopy = "environment-copy"
    case readLine = "read-line"

    var body: some View {
        switch self {
        case .quotingThreeWays: QuotingFigure()
        case .environmentCopy: EnvironmentFigure()
        case .readLine: ReadLineFigure()
        }
    }
}

// MARK: Sem aspas, com aspas duplas, com aspas simples

nonisolated struct QuotingSketch: Sendable {
    enum Way: Int, CaseIterable, Sendable { case bare, double, single }

    static func variable(_ lang: AppLanguage) -> String { lang == .pt ? "nome" : "name" }
    static func files(_ lang: AppLanguage) -> [String] { ["a.txt", "b.txt", lang == .pt ? "minhas ferias.txt" : "summer trip.txt"] }
    static func values(_ lang: AppLanguage) -> [String] { [files(lang)[2], "a * b", "*.txt", ""] }

    static func line(_ way: Way, _ lang: AppLanguage) -> String {
        let name = "$" + variable(lang)
        return switch way {
        case .bare: "cat \(name)"
        case .double: "cat \"\(name)\""
        case .single: "cat '\(name)'"
        }
    }

    let ways: [ExpansionSketch]
    /// Uma `\` que vem de uma variável tem regras próprias, que a figura não desenha.
    let knows: Bool

    init(value: String, _ lang: AppLanguage) {
        knows = !value.contains("\\")
        ways = Way.allCases.map { ExpansionSketch(Self.line($0, lang), variables: [Self.variable(lang): value], files: Self.files(lang)) }
    }

    /// As fases que a figura mostra. As chaves ficam de fora: não há nenhuma nestas linhas.
    static let phases: [ExpansionSketch.Phase] = [.typed, .variables, .splitting, .globs, .quotes, .quotes]

    /// Os argumentos do `cat`, sem o nome dele.
    func words(_ way: Way, _ step: Int) -> [ExpansionSketch.Word] { Array(ways[way.rawValue].phases[Self.phases[knows ? step : 0].rawValue].dropFirst()) }
    func arguments(_ way: Way) -> [String] { Array(ways[way.rawValue].argv.dropFirst()) }
}

private struct QuotingFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var choice = 1
    @State private var typed: String?

    var body: some View {
        let values = QuotingSketch.values(lang)
        let value = typed ?? values[choice]
        let sketch = QuotingSketch(value: value, lang)
        VStack(spacing: 14) {
            SamplePicker(label: lang.t("Value", "Valor"), titles: values.map { $0.isEmpty ? lang.t("(empty)", "(vazio)") : $0 }, choice: $choice, typed: $typed)
            HStack(spacing: 8) {
                Mono(QuotingSketch.variable(lang) + "=", color: ShellInk.value, weight: .semibold)
                SketchField(label: lang.t("Value of the variable", "Valor da variável"), text: Binding { value } set: { typed = $0 }, limit: 22, width: 210)
            }
            FigureSteps(notes: notes(sketch, value), pace: .milliseconds(2100)) { step in
                let looks = step == 3 && sketch.words(.bare, 2).contains { $0.text.contains { "*?[".contains($0) } }
                VStack(spacing: 14) {
                    WithWidth { width in columns(sketch, step, width) }
                    FlowLayout(spacing: 6) {
                        SmallText(lang.t("the folder:", "a pasta:")).padding(.vertical, 4)
                        ForEach(QuotingSketch.files(lang), id: \.self) { file in
                            Mono(file, color: looks ? Theme.text : Theme.secondary, size: 11.5)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .inkBox(ShellInk.glob, lit: looks)
                        }
                    }
                }
            }
            .id(choice)
        }
    }

    @ViewBuilder private func columns(_ sketch: QuotingSketch, _ step: Int, _ width: CGFloat) -> some View {
        let gap: CGFloat = 12, wide = (width - gap * 2) / 3
        if wide >= 215 * scale.figureScale {
            HStack(alignment: .top, spacing: gap) {
                ForEach(QuotingSketch.Way.allCases, id: \.self) { column(sketch, $0, step, wide) }
            }
        } else {
            VStack(spacing: gap) {
                ForEach(QuotingSketch.Way.allCases, id: \.self) { column(sketch, $0, step, width) }
            }
        }
    }

    private func column(_ sketch: QuotingSketch, _ way: QuotingSketch.Way, _ step: Int, _ width: CGFloat) -> some View {
        let words = sketch.words(way, step)
        let idle = way != .bare && (step == 2 || step == 3) || way == .single && step == 1
        return VStack(spacing: 4) {
            HStack(spacing: 8) {
                ScriptText(QuotingSketch.line(way, lang), size: 13).fixedSize()
                if idle { SmallText(lang.t("nothing changes", "nada muda"), color: Theme.tertiary) }
            }
            WordBoard(words, reserving: QuotingSketch.phases.indices.map { sketch.words(way, $0) }, width: width - 20, first: step == 5 ? 1 : nil, shield: step < 4)
            SmallText(step == 5 ? ArgvBoxes.count(words.count, lang) : lang.t("words: \(words.count)", "palavras: \(words.count)"),
                      color: step == 5 ? Theme.text : Theme.secondary, strong: step == 5)
        }
        .padding(.vertical, 9)
        .frame(width: width)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .opacity(idle ? 0.55 : 1)
    }

    private func notes(_ sketch: QuotingSketch, _ value: String) -> [String] {
        let name = QuotingSketch.variable(lang)
        if !sketch.knows { return Array(repeating: lang.t("This drawing does not know what a `\\` inside the value does. Try the line in the Playground.", "Este desenho não sabe o que uma `\\` dentro do valor faz. Experimente a linha no Rascunho."), count: QuotingSketch.phases.count) }
        let before = sketch.words(.bare, 1), split = sketch.words(.bare, 2), globbed = sketch.words(.bare, 3)
        let counts = QuotingSketch.Way.allCases.map { sketch.arguments($0).count }
        let pattern = split.contains { $0.text.contains(where: { "*?[".contains($0) }) }
        return [
            lang.t("The same command written in three ways. The green background marks what the quotes protect.", "O mesmo comando escrito de três maneiras. O fundo verde marca o que as aspas protegem."),
            lang.t("`$\(name)` becomes the value, except inside single quotes, where `$` is a character like any other.", "O `$\(name)` vira o valor, menos dentro das aspas simples, onde o `$` é um caractere como os outros."),
            value.allSatisfy { $0 == " " }
                ? lang.t("Word splitting, only outside quotes. There is nothing in the value and no quotes to hold the place: the word disappears.", "Divisão em palavras, só fora das aspas. Não há nada no valor nem aspas para guardar o lugar: a palavra some.")
                : split.count > before.count
                ? lang.t("Word splitting, only outside quotes. The spaces of the value turn into cuts: \(split.count) words.", "Divisão em palavras, só fora das aspas. Os espaços do valor viram cortes: \(split.count) palavras.")
                : lang.t("Word splitting, only outside quotes. This value has no space in the middle, so it stays in one piece.", "Divisão em palavras, só fora das aspas. Este valor não tem espaço no meio e continua inteiro."),
            globbed != split
                ? lang.t("File names, only outside quotes. The pattern becomes the names in the folder, and a name with a space goes in whole: the splitting is already over.", "Nomes de arquivo, só fora das aspas. O padrão vira os nomes da pasta, e um nome com espaço entra inteiro: a divisão já passou.")
                : pattern
                ? lang.t("File names, only outside quotes. No file matches the pattern, so it stays as it is.", "Nomes de arquivo, só fora das aspas. Nenhum arquivo casa com o padrão, e ele fica como está.")
                : lang.t("File names, only outside quotes. No word has `*`, `?` or `[`, so nothing changes.", "Nomes de arquivo, só fora das aspas. Nenhuma palavra tem `*`, `?` ou `[`, e nada muda."),
            lang.t("The quotes are removed. They have done their job.", "As aspas são retiradas. Já fizeram o trabalho delas."),
            sketch.arguments(.bare) == [value]
                ? lang.t("What `cat` receives. This value had nothing to split or expand, and arrived the same with no quotes and with double quotes. The next one may not.", "O que o `cat` recebe. Este valor não tinha nada para dividir nem expandir, e chegou igual sem aspas e com aspas duplas. O próximo pode não chegar.")
                : lang.t("What `cat` receives: \(counts[0]), \(counts[1]) and \(counts[2]). Only the double quotes delivered the value, whole.", "O que o `cat` recebe: \(counts[0]), \(counts[1]) e \(counts[2]). Só as aspas duplas entregaram o valor, inteiro."),
        ]
    }
}

// MARK: O ambiente

/// O script da figura, e o que o pai e o filho têm em cada passo. O teste roda com e sem o `export`.
nonisolated struct EnvironmentSketch: Sendable {
    struct Variable: Sendable, Hashable { let name: String, value: String, exported: Bool }
    let exportsName: Bool
    let lang: AppLanguage

    var names: (String, String) { lang == .pt ? ("nome", "cidade") : ("name", "city") }
    var program: String {
        "\(exportsName ? "export " : "")\(names.0)=Ana\nexport \(names.1)=Recife\nbash -c '\(names.1)=Olinda'\necho \"$\(names.0) $\(names.1)\""
    }
    static let lines = [1, 2, 3, 3, 4]

    func parent(_ step: Int) -> [Variable] {
        [Variable(name: names.0, value: "Ana", exported: exportsName)] + (step >= 1 ? [Variable(name: names.1, value: "Recife", exported: true)] : [])
    }

    func child(_ step: Int) -> [Variable] {
        guard step == 2 || step == 3 else { return [] }
        return parent(1).filter(\.exported).map { $0.name == names.1 && step == 3 ? Variable(name: $0.name, value: "Olinda", exported: true) : $0 }
    }
}

private struct EnvironmentFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var exportsName = false

    var body: some View {
        let sketch = EnvironmentSketch(exportsName: exportsName, lang: lang)
        VStack(spacing: 14) {
            SmallSwitch(label: lang.t("export `name` too", "exportar `nome` também"), isOn: $exportsName)
            FigureSteps(notes: notes(sketch), pace: .milliseconds(1900)) { step in
                CodeStage(sketch.program, line: EnvironmentSketch.lines[step]) {
                    VStack(spacing: 12) {
                        board(sketch, step)
                        ScreenText(lang.t("on the screen", "na tela"), step == 4 ? "Ana Recife" : "", reserving: ["Ana Recife"])
                            .opacity(step == 4 ? 1 : 0.35)
                    }
                }
            }
        }
    }

    private func board(_ sketch: EnvironmentSketch, _ step: Int) -> some View {
        let unit = scale.figureScale
        let wide = 146 * unit, gap = 24 * unit, line = 32 * unit, top = 34 * unit, tall = top + line * 2 + 6
        let alive = step == 2 || step == 3
        return PinBoard(wide * 2 + gap, tall) {
            house(lang.t("your script", "seu script"), ShellInk.program, true).pin(CGRect(x: 0, y: 0, width: wide, height: tall))
            house(lang.t("child: bash -c", "filho: bash -c"), ShellInk.copy, alive).pin(CGRect(x: wide + gap, y: 0, width: wide, height: tall))
            ForEach(Array(sketch.parent(1).enumerated()), id: \.element.name) { row, variable in
                // A cópia nasce em cima da original e anda até o filho.
                if variable.exported, step >= 1, step <= 3 {
                    chip(sketch.child(step).first { $0.name == variable.name } ?? variable, copy: true)
                        .transition(.opacity)
                        .pin((alive ? wide + gap : 0) + 10, top + line * CGFloat(row))
                }
                if row == 0 || step >= 1 {
                    chip(variable, copy: false)
                        .transition(.opacity)
                        .pin(10, top + line * CGFloat(row))
                }
            }
        }
    }

    private func house(_ title: String, _ tint: Color, _ alive: Bool) -> some View {
        VStack(spacing: 0) {
            SmallText(title, color: tint, strong: true).padding(.top, 8)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .inkBox(tint, lit: false, dashed: !alive, radius: Theme.innerRadius)
        .opacity(alive ? 1 : 0.35)
    }

    private func chip(_ variable: EnvironmentSketch.Variable, copy: Bool) -> some View {
        HStack(spacing: 5) {
            Mono("\(variable.name)=\(variable.value)", color: Theme.text, size: 11.5, weight: .medium)
            if variable.exported, !copy {
                Image(systemName: "arrow.right.circle.fill")
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(ShellInk.copy)
                    .accessibilityLabel(lang.t("exported", "exportada"))
            }
        }
        .padding(.horizontal, 7)
        .frame(height: 25 * scale.figureScale)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .inkBox(copy ? ShellInk.copy : ShellInk.value)
    }

    private func notes(_ sketch: EnvironmentSketch) -> [String] {
        [
            exportsName ? lang.t("With `export`, the variable gets a mark: it goes to the children.", "Com o `export`, a variável ganha uma marca: ela vai para os filhos.")
                : lang.t("A plain variable lives in the shell that created it, and nowhere else.", "Uma variável comum mora no shell que a criou, e em mais nenhum lugar."),
            lang.t("`export` marks `city`. The arrow means: goes to the children.", "O `export` marca `cidade`. A seta quer dizer: vai para os filhos."),
            exportsName ? lang.t("A child is born with a copy of the two marked variables.", "O filho nasce com uma cópia das duas variáveis marcadas.")
                : lang.t("A child is born with a copy of what was marked. It has never heard of `name`.", "O filho nasce com uma cópia do que foi marcado. De `nome` ele nunca ouviu falar."),
            lang.t("The child changes `city`. It is the child's copy that changes.", "O filho muda `cidade`. É a cópia dele que muda."),
            lang.t("The child ends, and its memory goes with it. In the script, `city` is still `Recife`.", "O filho termina, e a memória dele vai junto. No script, `cidade` continua `Recife`."),
        ]
    }
}

// MARK: read

/// O que o `read` faz com uma linha: que caracteres chegam à variável.
nonisolated struct ReadSketch: Sendable {
    enum Fate: Sendable { case kept, trimmed, backslash }
    let text: String
    let raw: Bool
    let keepsEnds: Bool
    let fates: [Fate]

    var value: String { String(zip(text, fates).filter { $1 == .kept }.map(\.0)) }
    var command: String { (keepsEnds ? "IFS= " : "") + "read" + (raw ? " -r" : "") }

    init(_ text: String, raw: Bool, keepsEnds: Bool) {
        self.text = text
        self.raw = raw
        self.keepsEnds = keepsEnds
        let chars = Array(text)
        var fates = Array(repeating: Fate.kept, count: chars.count)
        var shielded = Set<Int>()
        if !raw {
            var index = 0
            while index < chars.count {
                if chars[index] == "\\" {
                    fates[index] = .backslash
                    shielded.insert(index + 1)
                    index += 1
                }
                index += 1
            }
        }
        if !keepsEnds {
            var start = 0, end = chars.count - 1
            while start < chars.count, chars[start] == " ", !shielded.contains(start) {
                fates[start] = .trimmed
                start += 1
            }
            while end > start, chars[end] == " ", !shielded.contains(end) {
                fates[end] = .trimmed
                end -= 1
            }
        }
        self.fates = fates
    }

    static func samples(_ lang: AppLanguage) -> [String] {
        lang == .pt ? ["   C:\\novo\\teste   ", "  - item da lista", "Ana  Souza"] : ["   C:\\new\\test   ", "  - list item", "Ana  Souza"]
    }
}

private struct ReadLineFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var raw = false
    @State private var keepsEnds = false
    @State private var sample = 0

    var body: some View {
        let sketch = ReadSketch(ReadSketch.samples(lang)[sample], raw: raw, keepsEnds: keepsEnds)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Line", "Linha"), selection: $sample, options: [
                (0, lang.t("with backslashes", "com barras")), (1, lang.t("indented", "recuada")), (2, lang.t("spaces inside", "espaços no meio")),
            ])
            HStack(spacing: 22) {
                SmallSwitch(label: "`-r`", isOn: $raw)
                SmallSwitch(label: "`IFS=`", isOn: $keepsEnds)
            }
            ScriptText(sketch.command + lang.t(" line", " linha"), size: 14)
            WithWidth { width in board(sketch, width) }
            Verdict(sketch.value == sketch.text ? .good : .warn, verdict(sketch), reserving: [
                lang.t("Lost: the spaces at the ends and the backslashes.", "Perdeu: os espaços das pontas e as barras."),
                lang.t("The line arrived exactly as it was.", "A linha chegou exatamente como estava."),
            ])
        }
    }

    private func board(_ sketch: ReadSketch, _ width: CGFloat) -> some View {
        let chars = Array(sketch.text), unit = scale.figureScale
        let cell = min(18 * unit, (width - 4) / CGFloat(chars.count)), tall = 26 * unit, second = 74 * unit
        let left = (width - cell * CGFloat(chars.count)) / 2
        let kept = chars.indices.filter { sketch.fates[$0] == .kept }
        return PinBoard(width, second + tall + 4) {
            SmallText(lang.t("the line in the input", "a linha na entrada")).pin(width / 2, 0, .top)
            SmallText(lang.t("the value in the variable", "o valor na variável")).pin(width / 2, second - 4, .bottom)
            ForEach(chars.indices, id: \.self) { index in
                let fate = sketch.fates[index]
                glyph(chars[index], cell, tall, tint: fate == .kept ? Theme.secondary : Theme.fail, lost: fate != .kept)
                    .pin(left + cell * CGFloat(index), 18 * unit)
            }
            ForEach(chars.indices, id: \.self) { index in
                let place = kept.firstIndex(of: index)
                glyph(chars[index], cell, tall, tint: ShellInk.value, lost: false)
                    .opacity(place == nil ? 0 : 1)
                    .pin(left + cell * CGFloat(place ?? kept.filter { $0 < index }.count), place == nil ? 18 * unit : second)
            }
        }
        .moves([sketch.raw, sketch.keepsEnds])
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("The value is: \(sketch.value)", "O valor é: \(sketch.value)"))
    }

    private func glyph(_ char: Character, _ cell: CGFloat, _ tall: CGFloat, tint: Color, lost: Bool) -> some View {
        Text(verbatim: visibleGlyph(char))
            .font(.system(size: max(min(cell * 0.86, 15 * scale.figureScale), Theme.minimumSize), weight: .medium, design: .monospaced))
            .foregroundStyle(lost ? Theme.fail : char == " " ? Theme.tertiary : Theme.text)
            .fixedSize()
            .frame(width: cell - 1.5, height: tall)
            .background(tint.opacity(lost ? 0.22 : 0.12), in: RoundedRectangle(cornerRadius: 3, style: .continuous))
            .overlay {
                if lost { Rectangle().fill(Theme.fail).frame(height: 1.5) }
            }
            .frame(width: cell)
    }

    private func verdict(_ sketch: ReadSketch) -> String {
        let ends = sketch.fates.contains(.trimmed), bars = sketch.fates.contains(.backslash)
        return switch (ends, bars) {
        case (true, true): lang.t("Lost: the spaces at the ends and the backslashes.", "Perdeu: os espaços das pontas e as barras.")
        case (true, false): lang.t("Lost: the spaces at the ends.", "Perdeu: os espaços das pontas.")
        case (false, true): lang.t("Lost: the backslashes.", "Perdeu: as barras.")
        case (false, false): lang.t("The line arrived exactly as it was.", "A linha chegou exatamente como estava.")
        }
    }
}
