import LearnCore
import LearnUI
import SwiftUI

enum CommandFigures: String, FigureGroup {
    case commandToArgv = "command-to-argv"
    case commandLookup = "command-lookup"
    case permissionBits = "permission-bits"

    var body: some View {
        switch self {
        case .commandToArgv: CommandToArgvFigure()
        case .commandLookup: CommandLookupFigure()
        case .permissionBits: PermissionBitsFigure()
        }
    }
}

// MARK: Da linha aos argumentos

private struct CommandToArgvFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var sample = 2
    @State private var typed: String?

    var body: some View {
        let samples = LineSketch.samples(lang)
        let line = typed ?? samples[sample]
        let sketch = LineSketch(line)
        VStack(spacing: 14) {
            SamplePicker(label: lang.t("Line", "Linha"), titles: [
                lang.t("no quotes", "sem aspas"), lang.t("with quotes", "com aspas"), lang.t("quotes in the middle", "aspas no meio"),
                lang.t("empty quotes", "aspas vazias"), lang.t("two commands", "dois comandos"),
            ], choice: $sample, typed: $typed)
            SketchField(label: lang.t("Type a line", "Digite uma linha"), text: Binding { line } set: { typed = $0 }, limit: 36)
            FigureSteps(notes: notes(sketch), pace: .milliseconds(1900)) { step in
                VStack(spacing: 14) {
                    WithWidth { width in LineBoard(sketch: sketch, step: step, width: width) }
                    ScreenText(lang.t("on the screen", "na tela"), step == 4 ? sketch.output ?? "" : "", reserving: [sketch.output ?? ""])
                        .opacity(sketch.output == nil ? 0 : step == 4 ? 1 : 0.35)
                        .accessibilityHidden(step < 4 || sketch.output == nil)
                }
            }
            .id(sample)
        }
    }

    private func notes(_ sketch: LineSketch) -> [String] {
        let first = lang.t("The line as typed: \(lang.many(sketch.glyphs.count, "character", "characters", "caractere", "caracteres")) in a row. A dot marks each space.",
                           "A linha como foi digitada: \(lang.many(sketch.glyphs.count, "character", "characters", "caractere", "caracteres")) em fila. O ponto marca cada espaço.")
        switch sketch.problem {
        case .openQuote:
            let note = lang.t("A quote was opened and not closed: bash would wait for the rest on the next line. Close it to go on.",
                              "Uma aspa abriu e não fechou: o bash esperaria o resto na linha de baixo. Feche-a para continuar.")
            return [first] + Array(repeating: note, count: 4)
        case .emptyCommand:
            let note = lang.t("There is a `;` with no command before it, and bash rejects the line.", "Há um `;` sem comando antes dele, e o bash recusa a linha.")
            return [first] + Array(repeating: note, count: 4)
        case .beyond(let char):
            let note = lang.t("\(MarkdownText.code("\(char)")) means something else to the shell, and this drawing only knows spaces, quotes, `\\` and `;`. The next chapters deal with it.",
                              "O \(MarkdownText.code("\(char)")) quer dizer outra coisa para o shell, e este desenho só conhece espaços, aspas, `\\` e `;`. Os próximos capítulos cuidam dele.")
            return [first] + Array(repeating: note, count: 4)
        case nil: break
        }
        let commands = sketch.commands.count, words = sketch.words.count
        return [
            first,
            sketch.has(.quote)
                ? lang.t("The shell reads from left to right, and a quote switches protection on and off. What has the green background is just text.",
                         "O shell lê da esquerda para a direita, e a aspa liga e desliga a proteção. O que ganhou o fundo verde é só texto.")
                : lang.t("The shell looks for quotes and finds none: nothing on this line is protected.", "O shell procura aspas e não acha: nada nesta linha está protegido."),
            sketch.has(.end)
                ? lang.t("The cuts fall on the unprotected spaces, and the `;` cuts with no space at all and ends the command: \(lang.many(words, "word", "words", "palavra", "palavras")), \(lang.many(commands, "command", "commands", "comando", "comandos")).",
                         "Os cortes caem nos espaços sem proteção, e o `;` corta mesmo sem espaço e encerra o comando: \(lang.many(words, "word", "words", "palavra", "palavras")), \(lang.many(commands, "command", "commands", "comando", "comandos")).")
                : sketch.has(.quote)
                ? lang.t("The cuts fall only on the spaces outside the green: \(lang.many(words, "word", "words", "palavra", "palavras")).", "Os cortes caem só nos espaços fora do verde: \(lang.many(words, "word", "words", "palavra", "palavras")).")
                : lang.t("The cuts fall on the spaces, and a run of spaces is a single cut: \(lang.many(words, "word", "words", "palavra", "palavras")).",
                         "Os cortes caem nos espaços, e vários espaços seguidos são um corte só: \(lang.many(words, "word", "words", "palavra", "palavras"))."),
            sketch.has(.quote)
                ? lang.t("The quotes have done their job and disappear. The pieces they joined stay joined.", "As aspas já fizeram o trabalho delas e somem. Os pedaços que elas juntaram continuam juntos.")
                : lang.t("There are no quotes to remove.", "Não há aspas para tirar."),
            lang.t("This is what the program gets: a list. Item 0 is the command's name. `echo` writes the others with one space between them.",
                   "É isto que o programa recebe: uma lista. O item 0 é o nome do comando. O `echo` escreve os outros com um espaço entre eles."),
        ]
    }
}

/// Os caracteres da linha, que andam até a caixa da palavra de que fazem parte.
private struct LineBoard: View {
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    let sketch: LineSketch
    let step: Int
    let width: CGFloat

    private struct Places {
        var glyphs: [CGPoint] = []
        var words: [CGRect] = []
        var height: CGFloat = 0
    }

    var body: some View {
        let cell = cell
        let shown = sketch.problem == nil ? step : min(step, 1)
        let all = (0...4).map { places($0, cell) }
        let now = all[shown]
        PinBoard(width, all.map(\.height).max() ?? 0) {
            ForEach(sketch.words.indices, id: \.self) { index in
                Color.clear.inkBox(tint(index), dashed: shown >= 3 && sketch.words[index].text.isEmpty)
                    .opacity(shown >= 2 ? 1 : 0)
                    .pin(now.words[index])
                SmallText("\(number(index))", color: number(index) == 0 ? ShellInk.program : Theme.secondary, strong: true)
                    .opacity(shown == 4 ? 1 : 0)
                    .pin(now.words[index].midX, now.words[index].minY - 2, .bottom)
                if sketch.words[index].text.isEmpty {
                    SmallText(lang.t("empty", "vazio"), color: ShellInk.argument)
                        .opacity(shown >= 3 ? 1 : 0)
                        .pin(now.words[index].midX, now.words[index].midY, .center)
                }
            }
            ForEach(sketch.glyphs.indices, id: \.self) { index in
                glyph(sketch.glyphs[index], shown, cell)
                    .pin(now.glyphs[index].x, now.glyphs[index].y)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(shown < 2 ? sketch.glyphs.map { String($0.char) }.joined() : sketch.commands.map { $0.joined(separator: ", ") }.joined(separator: "; "))
    }

    private func glyph(_ glyph: LineSketch.Glyph, _ step: Int, _ cell: CGFloat) -> some View {
        let gone = (glyph.role == .space || glyph.role == .end) && step >= 2 || glyph.role == .quote && step >= 3
        let green = step >= 1 && step < 4 && glyph.role == .protected
        let color = glyph.role == .quote || glyph.role == .end ? TokenPalette.op : glyph.char == " " ? Theme.tertiary : Theme.text
        return Text(verbatim: visibleGlyph(glyph.char))
            .font(.system(size: max(cell / 0.68, Theme.minimumSize), weight: glyph.role == .quote ? .bold : .medium, design: .monospaced))
            .foregroundStyle(color)
            .fixedSize()
            .frame(width: cell, height: cell * 1.75)
            .background(ShellInk.quoted.opacity(green ? 0.28 : 0))
            .opacity(gone ? 0 : 1)
    }

    private var cell: CGFloat { min(12 * scale.figureScale, width / 27) }

    private func number(_ word: Int) -> Int { word - (sketch.words.firstIndex { $0.command == sketch.words[word].command } ?? 0) }
    private func tint(_ word: Int) -> Color { number(word) == 0 ? ShellInk.program : ShellInk.argument }

    private func places(_ step: Int, _ cell: CGFloat) -> Places {
        let tall = cell * 1.75
        var places = Places(glyphs: Array(repeating: .zero, count: sketch.glyphs.count), words: Array(repeating: .zero, count: sketch.words.count))
        if step < 2 {
            let columns = max(Int(width / cell), 1), rows = (sketch.glyphs.count - 1) / columns + 1
            let left = (width - cell * CGFloat(min(sketch.glyphs.count, columns))) / 2
            for index in sketch.glyphs.indices {
                places.glyphs[index] = CGPoint(x: left + cell * CGFloat(index % columns), y: 16 * scale.figureScale + (tall + 4) * CGFloat(index / columns))
            }
            for index in sketch.words.indices {
                guard let start = sketch.glyphs.firstIndex(where: { $0.word == index }) else { continue }
                let count = sketch.glyphs.count { $0.word == index }
                places.words[index] = CGRect(origin: places.glyphs[start], size: CGSize(width: cell * CGFloat(count), height: tall))
            }
            places.height = 16 * scale.figureScale + (tall + 4) * CGFloat(max(rows, 1))
            return places
        }
        // As palavras enchem a linha uma a uma; um comando novo começa outra.
        let pad: CGFloat = 6, gap: CGFloat = 8, label = 16 * scale.figureScale, row = tall + 6 + label + 6
        var rows: [[(word: Int, width: CGFloat)]] = [], used: CGFloat = 0
        for index in sketch.words.indices {
            let count = sketch.glyphs.count { $0.word == index && !(step >= 3 && $0.role == .quote) }
            let wide = max(cell * CGFloat(count) + pad * 2, 50 * scale.figureScale)
            let fresh = index == 0 || sketch.words[index].command != sketch.words[index - 1].command
            if fresh || used + gap + wide > width {
                rows.append([(index, wide)])
                used = wide
            } else {
                rows[rows.count - 1].append((index, wide))
                used += gap + wide
            }
        }
        for (line, words) in rows.enumerated() {
            var x = (width - words.reduce(0) { $0 + $1.width } - gap * CGFloat(words.count - 1)) / 2
            let y = label + row * CGFloat(line)
            for (word, wide) in words {
                places.words[word] = CGRect(x: x, y: y, width: wide, height: tall + 6)
                let inside = sketch.glyphs.indices.filter { sketch.glyphs[$0].word == word }
                let kept = inside.count { !(step >= 3 && sketch.glyphs[$0].role == .quote) }
                var at = x + (wide - cell * CGFloat(kept)) / 2
                for index in inside {
                    places.glyphs[index] = CGPoint(x: at, y: y + 3)
                    if !(step >= 3 && sketch.glyphs[index].role == .quote) { at += cell }
                }
                x += wide + gap
            }
        }
        // O que separa cai no fim da palavra de antes, apagado.
        var last = CGPoint(x: 0, y: label)
        for index in sketch.glyphs.indices {
            if sketch.glyphs[index].word != nil { last = CGPoint(x: places.glyphs[index].x + cell, y: places.glyphs[index].y) } else { places.glyphs[index] = last }
        }
        places.height = row * CGFloat(max(rows.count, 1))
        return places
    }
}

// MARK: Quem é o comando

/// A busca de um comando na ordem do bash, com o `PATH` do curso. O teste pergunta ao bash com `type -t` e
/// roda cada um.
nonisolated struct CommandLookup: Sendable {
    enum Stop: Hashable, Sendable { case slash, function, builtin, folder(String), here }
    enum Name: String, CaseIterable, Sendable { case cd, ls, awk, typo = "ehco", script = "saudacao.sh", path = "./saudacao.sh" }

    static let path = ["/usr/bin", "/bin", "/usr/sbin", "/sbin"]
    static var stops: [Stop] { [.slash, .function, .builtin] + path.map { .folder($0) } }

    let name: Name
    let shadowed: Bool
    let executable: Bool
    /// As paradas em ordem; a última é onde a busca acabou.
    let visited: [Stop]
    let found: Bool
    /// O que o `type -t` responde: vazio se ninguém tem esse nome.
    let kind: String
    let status: Int

    /// - shadowed: o script definiu uma função `ls`.
    /// - executable: `saudacao.sh` tem o bit `x`.
    init(_ name: Name, shadowed: Bool = false, executable: Bool = false) {
        self.name = name
        self.shadowed = shadowed
        self.executable = executable
        func folders(through last: String? = nil) -> [Stop] {
            Self.path.prefix(last.flatMap { Self.path.firstIndex(of: $0) }.map { $0 + 1 } ?? Self.path.count).map { .folder($0) }
        }
        switch name {
        case .cd: (visited, found, kind, status) = ([.slash, .function, .builtin], true, "builtin", 0)
        case .ls where shadowed: (visited, found, kind, status) = ([.slash, .function], true, "function", 0)
        case .ls: (visited, found, kind, status) = ([.slash, .function, .builtin] + folders(through: "/bin"), true, "file", 0)
        case .awk: (visited, found, kind, status) = ([.slash, .function, .builtin] + folders(through: "/usr/bin"), true, "file", 0)
        case .typo, .script: (visited, found, kind, status) = ([.slash, .function, .builtin] + folders(), false, "", 127)
        case .path: (visited, found, kind, status) = ([.slash, .here], true, executable ? "file" : "", executable ? 0 : 126)
        }
    }

    func display(_ lang: AppLanguage) -> String { Self.display(name, lang) }
    static func display(_ name: Name, _ lang: AppLanguage) -> String {
        lang == .pt ? name.rawValue : name.rawValue.replacingOccurrences(of: "saudacao", with: "greeting")
    }
}

private struct CommandLookupFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var name = CommandLookup.Name.ls
    @State private var shadowed = false
    @State private var executable = false

    var body: some View {
        let lookup = CommandLookup(name, shadowed: shadowed, executable: executable)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Command", "Comando"), selection: $name, options: CommandLookup.Name.allCases.map { ($0, CommandLookup.display($0, lang)) })
            FlowLayout(spacing: 16) {
                SmallSwitch(label: lang.t("the script defines a function `ls`", "o script define uma função `ls`"), isOn: $shadowed)
                SmallSwitch(label: lang.t("`chmod +x` on the file", "`chmod +x` no arquivo"), isOn: $executable)
            }
            FigureSteps(notes: lookup.visited.map { note($0, lookup) } + [ending(lookup)], pace: .milliseconds(1300)) { step in
                LookupBoard(lookup: lookup, step: step)
                    .frame(maxWidth: 470 * scale.figureScale)
            }
            .id([name.rawValue, "\(shadowed)", "\(executable)"])
        }
    }

    private func note(_ stop: CommandLookup.Stop, _ lookup: CommandLookup) -> String {
        let last = stop == lookup.visited.last && lookup.found
        return switch stop {
        case .slash:
            lookup.name == .path
                ? lang.t("The name has a `/`, so it is already a path. The shell skips the search and goes straight to the file.", "O nome tem uma `/`, então já é um caminho. O shell pula a busca e vai direto ao arquivo.")
                : lang.t("Is there a `/` in the name? No: the shell has to look for it.", "O nome tem uma `/`? Não: o shell precisa procurar.")
        case .function:
            last ? lang.t("There is a function with this name, and it wins. The program `/bin/ls` still exists, but nobody gets to it.", "Há uma função com esse nome, e ela ganha. O programa `/bin/ls` continua existindo, mas ninguém chega até ele.")
                : lang.t("Did the script define a function with this name? No.", "O script definiu uma função com esse nome? Não.")
        case .builtin:
            last ? lang.t("`cd` is a builtin: the code is inside bash itself, and no program is started.", "O `cd` é um embutido: o código está dentro do próprio bash, e nenhum programa é criado.")
                : lang.t("Is it one of bash's builtins, such as `cd` and `read`? No.", "É um dos embutidos do bash, como `cd` e `read`? Não.")
        case .folder(let folder):
            last ? lang.t("`\(folder)` has a file with this name. The search stops here, even if another folder has one too.", "`\(folder)` tem um arquivo com esse nome. A busca para aqui, mesmo que outra pasta também tenha.")
                : lang.t("The next folder in `PATH`, from left to right: `\(folder)` does not have it.", "A próxima pasta do `PATH`, da esquerda para a direita: `\(folder)` não tem.")
        case .here:
            lookup.executable ? lang.t("The file is there and has the execute bit.", "O arquivo está ali e tem o bit de execução.")
                : lang.t("The file is there, but without the execute bit the system refuses to run it.", "O arquivo está ali, mas sem o bit de execução o sistema se recusa a rodá-lo.")
        }
    }

    private func ending(_ lookup: CommandLookup) -> String {
        switch lookup.name {
        case .cd: lang.t("`type cd` answers `cd is a shell builtin`. It has to be: a separate program would change its own folder, not the shell's.", "O `type cd` responde `cd is a shell builtin`. Tem de ser assim: um programa à parte mudaria a pasta dele, e não a do shell.")
        case .ls where lookup.shadowed: lang.t("`type ls` answers `ls is a function`. A function can hide a program, on purpose or by accident.", "O `type ls` responde `ls is a function`. Uma função pode esconder um programa, de propósito ou por acidente.")
        case .ls: lang.t("`type ls` answers `ls is /bin/ls`. Bash remembers the path, so the next `ls` skips the walk.", "O `type ls` responde `ls is /bin/ls`. O bash guarda o caminho, e o próximo `ls` pula a caminhada.")
        case .awk: lang.t("`type awk` answers `awk is /usr/bin/awk`.", "O `type awk` responde `awk is /usr/bin/awk`.")
        case .typo: lang.t("Nobody has a command called `ehco`: `command not found`, status 127.", "Ninguém tem um comando `ehco`: `command not found`, código 127.")
        case .script: lang.t("The file is right there in the current folder, but the current folder is not in `PATH`, and nobody looked: 127. That is why you write `./`.", "O arquivo está bem ali na pasta atual, mas a pasta atual não está no `PATH`, e ninguém olhou: 127. É por isso que se escreve `./`.")
        case .path: lookup.executable ? lang.t("The system reads the `#!` line and runs `/bin/bash ./greeting.sh`.", "O sistema lê a linha do `#!` e roda `/bin/bash ./saudacao.sh`.")
            : lang.t("`Permission denied`, status 126: found, but could not be executed. 127 means not found.", "`Permission denied`, código 126: achou, mas não conseguiu executar. O 127 é não achou.")
        }
    }
}

private struct LookupBoard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Namespace private var space
    let lookup: CommandLookup
    let step: Int

    private var reached: CommandLookup.Stop { lookup.visited[min(step, lookup.visited.count - 1)] }
    private var over: Bool { step >= lookup.visited.count }

    var body: some View {
        VStack(spacing: 5) {
            row(.slash, lang.t("has a / in the name?", "tem / no nome?"), mono: false)
            row(.function, lang.t("function", "função"), mono: false)
            row(.builtin, lang.t("builtin", "embutido"), mono: false)
            HStack(spacing: 10) {
                VStack(spacing: 5) {
                    ForEach(CommandLookup.path, id: \.self) { row(.folder($0), $0, mono: true) }
                }
                .padding(6)
                .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Theme.hairline))
                .overlay(alignment: .topTrailing) {
                    Mono("PATH", color: Theme.secondary, size: 10.5, weight: .semibold)
                        .padding(.horizontal, 5)
                        .background(Theme.panel, in: Capsule())
                        .offset(x: -10, y: -8)
                }
            }
            .padding(.top, 4)
            row(.here, lang.t("current folder: ", "pasta atual: ") + CommandLookup.display(.script, lang), mono: false)
                .padding(.top, 4)
            result.padding(.top, 8)
        }
    }

    private func row(_ stop: CommandLookup.Stop, _ title: String, mono: Bool) -> some View {
        let index = lookup.visited.firstIndex(of: stop)
        let seen = index.map { $0 <= step } ?? false
        // A busca que não achou nada não para na última pasta: ela também respondeu "não".
        let here = reached == stop && (!over || lookup.found)
        let hit = here && lookup.found && stop == lookup.visited.last
        let tint = hit ? (lookup.status == 0 ? Theme.pass : Theme.warn) : here ? ShellInk.program : Theme.tertiary
        return HStack(spacing: 9) {
            Image(systemName: hit ? "checkmark.circle.fill" : seen ? "arrow.down.circle" : "circle")
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                .foregroundStyle(seen ? tint : Theme.tertiary.opacity(0.6))
            Group {
                if mono { Mono(title, color: seen ? Theme.text : Theme.secondary) } else { FigureNote(title, color: seen ? Theme.text : Theme.secondary) }
            }
            Spacer(minLength: 6)
            if here {
                Mono(lookup.display(lang), color: tint, size: 12, weight: .bold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(tint.opacity(0.18), in: Capsule())
                    .matchedGeometryEffect(id: "name", in: space)
            } else {
                SmallText(answer(stop, seen: seen), color: Theme.secondary)
            }
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 28 * scale.figureScale)
        .background(tint.opacity(here ? 0.12 : 0), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func answer(_ stop: CommandLookup.Stop, seen: Bool) -> String {
        if seen { return lookup.name == .path && stop == .slash ? lang.t("yes", "sim") : lang.t("no", "não") }
        if stop == .here { return over || lookup.name == .path ? lang.t("nobody looked here", "ninguém olhou aqui") : "" }
        return over && !lookup.visited.contains(stop) ? lang.t("not needed", "nem precisou") : ""
    }

    private var result: some View {
        FlowLayout(spacing: 8) {
            ValueChip(name: "type -t", value: lookup.kind.isEmpty ? lang.t("(nothing)", "(nada)") : lookup.kind, tint: lookup.kind.isEmpty ? Theme.secondary : ShellInk.program)
            ValueChip(name: "$?", value: "\(lookup.status)", tint: lookup.status == 0 ? Theme.pass : Theme.fail)
        }
        .opacity(over ? 1 : 0)
        .accessibilityHidden(!over)
    }
}

// MARK: Permissões

/// Os nove bits de um arquivo, e o que o dono consegue com os três dele. O teste muda os bits de verdade e
/// tenta cada coisa.
nonisolated struct FileMode: Hashable, Sendable {
    /// Na ordem do `ls -l`: rwx do dono, do grupo e dos outros.
    var bits: [Bool]

    init(octal: Int) { bits = (0..<9).map { octal >> (8 - $0) & 1 == 1 } }

    var digits: [Int] { (0..<3).map { who in (0..<3).reduce(0) { $0 + (bits[who * 3 + $1] ? 4 >> $1 : 0) } } }
    var octal: String { digits.map(String.init).joined() }
    var listing: String { "-" + bits.enumerated().map { $1 ? ["r", "w", "x"][$0 % 3] : "-" }.joined() }

    enum Action: String, CaseIterable, Sendable { case run = "./s.sh", hand = "bash s.sh", read = "cat s.sh", append = "echo >> s.sh" }

    /// O código com que cada tentativa do dono termina.
    func status(_ action: Action) -> Int {
        let read = bits[0], write = bits[1], execute = bits[2]
        return switch action {
        case .run: execute && read ? 0 : 126
        case .hand: read ? 0 : 126
        case .read: read ? 0 : 1
        case .append: write ? 0 : 1
        }
    }
}

private struct PermissionBitsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var mode = FileMode(octal: 0o644)

    var body: some View {
        VStack(spacing: 16) {
            FlowLayout(spacing: 8) {
                preset("chmod +x") { for who in 0..<3 { mode.bits[who * 3 + 2] = true } }
                preset("chmod 755") { mode = FileMode(octal: 0o755) }
                preset("chmod 644") { mode = FileMode(octal: 0o644) }
                preset("chmod 600") { mode = FileMode(octal: 0o600) }
                preset("chmod 111") { mode = FileMode(octal: 0o111) }
            }
            HStack(alignment: .top, spacing: 10 * scale.figureScale) {
                ForEach(0..<3, id: \.self) { trio($0) }
            }
            FlowLayout(spacing: 8) {
                ValueChip(name: "octal", value: mode.octal, tint: ShellInk.value)
                ValueChip(name: "ls -l", value: mode.listing, tint: ShellInk.value)
            }
            VStack(spacing: 5) {
                ForEach(FileMode.Action.allCases, id: \.self) { action($0) }
            }
            .frame(maxWidth: 470 * scale.figureScale)
            FigureNote(lang.t("You own the file, so only the first trio counts for you.", "O arquivo é seu, então para você só vale o primeiro trio."), lines: .center)
        }
        .moves(mode, .smooth(duration: 0.25))
    }

    private func preset(_ title: String, _ change: @escaping () -> Void) -> some View {
        Button(action: change) { Mono(title, size: 11.5) }.controlSize(.small)
    }

    private func trio(_ who: Int) -> some View {
        VStack(spacing: 7) {
            FigureTitle([lang.t("owner", "dono"), lang.t("group", "grupo"), lang.t("others", "outros")][who], color: who == 0 ? Theme.text : Theme.secondary)
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { bit(who * 3 + $0) }
            }
            Mono("\(mode.digits[who])", color: ShellInk.value, size: 15, weight: .bold)
        }
        .padding(8)
        .inkBox(who == 0 ? ShellInk.value : Theme.tertiary, lit: who == 0, radius: Theme.innerRadius)
    }

    private func bit(_ index: Int) -> some View {
        let on = mode.bits[index], letter = ["r", "w", "x"][index % 3]
        return Button { mode.bits[index].toggle() } label: {
            VStack(spacing: 2) {
                Keycap(key: on ? letter : "-", tint: on ? ShellInk.value : nil, size: 14)
                SmallText("\(4 >> (index % 3))", color: on ? ShellInk.value : Theme.tertiary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel([lang.t("read", "leitura"), lang.t("write", "escrita"), lang.t("execute", "execução")][index % 3])
        .accessibilityValue(on ? lang.t("on", "ligado") : lang.t("off", "desligado"))
    }

    private func action(_ action: FileMode.Action) -> some View {
        let status = mode.status(action), good = status == 0
        return HStack(spacing: 10) {
            Image(systemName: good ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(good ? Theme.pass : Theme.fail)
            Mono(action.rawValue, size: 12.5)
            SmallText(needs(action))
            Spacer(minLength: 4)
            SmallText(good ? lang.t("works", "funciona") : "\(status)", color: good ? Theme.pass : Theme.fail, strong: true)
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 28 * scale.figureScale)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func needs(_ action: FileMode.Action) -> String {
        switch action {
        case .run: lang.t("asks for r and x", "pede r e x")
        case .hand, .read: lang.t("asks for r", "pede r")
        case .append: lang.t("asks for w", "pede w")
        }
    }
}
