import LearnCore
import LearnUI
import SwiftUI

enum FindFigures: String, FigureGroup {
    case walk = "find-walk"
    case exec = "exec-one-or-many"
    case batches = "xargs-batches"

    var body: some View {
        switch self {
        case .walk: FindWalkFigure()
        case .exec: ExecFigure()
        case .batches: XargsFigure()
        }
    }
}

// MARK: O caminho do find

/// A pasta dos exemplos e o que o `find` faz em cada entrada dela. O teste cria a pasta e roda os comandos.
nonisolated struct FindSketch: Sendable {
    struct Entry: Sendable, Equatable {
        let path: String
        let isFolder: Bool
        var size = 0

        var depth: Int { path.count { $0 == "/" } }
        var name: String { path.split(separator: "/").last.map(String.init) ?? path }
    }

    enum Command: Int, CaseIterable, Sendable { case all, name, anyCase, folders, big, shallow, prune, pruneOnly }
    enum Visit: Sendable, Equatable { case printed, visited, skipped }

    let command: Command
    let entries: [Entry]
    let visits: [Visit]

    init(_ command: Command, _ lang: AppLanguage) {
        self.command = command
        entries = Self.folder(lang)
        let trash = Self.trash(lang)
        var cut: [String] = []
        visits = entries.map { entry in
            if cut.contains(where: { entry.path.hasPrefix($0 + "/") }) { return .skipped }
            switch command {
            case .all: return .printed
            case .name: return entry.name.hasSuffix(".jpg") ? .printed : .visited
            case .anyCase: return entry.name.lowercased().hasSuffix(".jpg") ? .printed : .visited
            case .folders: return entry.isFolder ? .printed : .visited
            case .big: return !entry.isFolder && entry.size > 10 * 1024 ? .printed : .visited
            case .shallow:
                if entry.depth == 1 { cut.append(entry.path) }
                return .printed
            case .prune, .pruneOnly:
                if entry.path == trash { cut.append(trash); return command == .pruneOnly ? .printed : .visited }
                return entry.isFolder ? .visited : .printed
            }
        }
    }

    static func trash(_ lang: AppLanguage) -> String { lang.t("photos/trash", "fotos/lixo") }

    /// Em ordem alfabética. A ordem de visita é a do sistema de arquivos.
    static func folder(_ lang: AppLanguage) -> [Entry] {
        lang.t("photos/|photos/2025/|photos/2025/IMG_0042.JPG|photos/2025/beach.jpg|photos/2026/|photos/2026/christmas/|photos/2026/christmas/dinner.jpeg|photos/2026/christmas/tree.png|photos/2026/new year party.jpg|photos/2026/video.mov|photos/readme.txt|photos/trash/|photos/trash/a.tmp|photos/trash/b.tmp",
               "fotos/|fotos/2025/|fotos/2025/IMG_0042.JPG|fotos/2025/praia.jpg|fotos/2026/|fotos/2026/festa de ano.jpg|fotos/2026/natal/|fotos/2026/natal/arvore.png|fotos/2026/natal/ceia.jpeg|fotos/2026/video.mov|fotos/leia-me.txt|fotos/lixo/|fotos/lixo/a.tmp|fotos/lixo/b.tmp")
            .split(separator: "|").map { path in
                Entry(path: String(path.hasSuffix("/") ? path.dropLast() : path), isFolder: path.hasSuffix("/"), size: path.hasSuffix(".mov") ? 30000 : 0)
            }
    }

    static func tests(_ command: Command, _ lang: AppLanguage) -> String {
        switch command {
        case .all: ""
        case .name: "-name '*.jpg'"
        case .anyCase: "-iname '*.jpg'"
        case .folders: "-type d"
        case .big: "-type f -size +10k"
        case .shallow: "-maxdepth 1"
        case .prune: "-path \(trash(lang)) -prune -o -type f -print"
        case .pruneOnly: "-path \(trash(lang)) -prune -o -type f"
        }
    }

    static func text(_ command: Command, _ lang: AppLanguage) -> String {
        ["find", lang.t("photos", "fotos"), tests(command, lang)].filter { !$0.isEmpty }.joined(separator: " ")
    }
}

private struct FindWalkFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var command = FindSketch.Command.prune

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Command", "Comando"), selection: $command, options: FindSketch.Command.allCases.map { ($0, FindSketch.text($0, lang)) })
            FindSteps(sketch: FindSketch(command, lang)).id(command)
        }
    }
}

private struct FindSteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let sketch: FindSketch

    /// As entradas que o `find` visita, na ordem. O último passo é o resumo.
    private var stops: [Int] { sketch.visits.indices.filter { sketch.visits[$0] != .skipped } }

    var body: some View {
        let stops = stops
        FigureSteps(notes: stops.map(note) + [summary], start: stops.count, pace: .milliseconds(900)) { step in
            VStack(alignment: .leading, spacing: 0) {
                ForEach(sketch.entries.indices, id: \.self) { index in
                    let place = stops.firstIndex(of: index), done = step == stops.count
                    row(index, isNow: !done && place == step, isKnown: step >= place ?? stops.lastIndex { isParent($0, of: index) } ?? stops.count)
                }
            }
            .frame(maxWidth: 440 * scale.figureScale)
        }
    }

    private func isParent(_ a: Int, of b: Int) -> Bool { sketch.entries[b].path.hasPrefix(sketch.entries[a].path + "/") }

    private func row(_ index: Int, isNow: Bool, isKnown: Bool) -> some View {
        let entry = sketch.entries[index], visit = sketch.visits[index], unit = scale.figureScale
        let (word, tint) = switch visit {
        case .printed: (lang.t("printed", "impresso"), ToolInk.goesOut)
        case .visited: (lang.t("visited", "visitado"), Theme.secondary)
        case .skipped: (lang.t("never visited", "nem visitado"), ToolInk.lost)
        }
        return HStack(spacing: 6) {
            Image(systemName: entry.isFolder ? "folder.fill" : "doc")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                .foregroundStyle(!isKnown || visit == .skipped ? Theme.tertiary : visit == .printed ? tint : entry.isFolder ? ToolInk.program : Theme.secondary)
                .frame(width: 16 * unit)
            ToolText(entry.name, !isKnown || visit == .skipped ? Theme.tertiary : Theme.text, weight: visit == .printed && isKnown ? .semibold : .regular)
            Spacer(minLength: 8)
            if isKnown {
                HStack(spacing: 4) {
                    Image(systemName: visit == .printed ? "checkmark" : visit == .visited ? "eye" : "nosign").font(Theme.scaled(9.5, scale: scale, maxFactor: 1.4))
                    ToolLabel(word, tint, strong: visit != .visited).fixedSize()
                }
                .foregroundStyle(tint)
            }
        }
        .padding(.leading, CGFloat(entry.depth) * 18 * unit)
        .padding(.horizontal, 8)
        .frame(height: 22 * unit)
        .background(ToolInk.goesOut.opacity(isKnown && visit == .printed ? 0.1 : 0), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        .overlay { if isNow { RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(ToolInk.now, lineWidth: 2) } }
        .accessibilityElement(children: .combine)
    }

    private func note(_ index: Int) -> String {
        let entry = sketch.entries[index], name = "`\(entry.name)`", prints = sketch.visits[index] == .printed
        let trash = FindSketch.trash(lang)
        switch sketch.command {
        case .all: return lang.t("With no test at all, \(name) comes out\(entry.isFolder ? ", and then `find` goes down into it" : "").", "Sem teste nenhum, \(name) sai\(entry.isFolder ? ", e depois o `find` desce por ela" : "").")
        case .name, .anyCase:
            if prints { return lang.t("The name of \(name) matches the glob: it comes out.", "O nome de \(name) casa com o glob: sai.") }
            return entry.isFolder ? lang.t("\(name) fails the test, so it doesn't come out. `find` goes down into it all the same.", "\(name) não passa no teste, e por isso não sai. O `find` desce por ela do mesmo jeito.") : lang.t("\(name) doesn't match.", "\(name) não casa.")
        case .folders: return prints ? lang.t("\(name) is a folder: it comes out.", "\(name) é uma pasta: sai.") : lang.t("\(name) is a file: it doesn't come out.", "\(name) é um arquivo: não sai.")
        case .big: return prints ? lang.t("\(name) is a file of 30,000 bytes, more than 10 KiB: it comes out.", "\(name) é um arquivo de 30.000 bytes, mais que 10 KiB: sai.") : entry.isFolder ? lang.t("\(name) is a folder, and fails `-type f`. `find` goes down into it.", "\(name) é uma pasta, e não passa no `-type f`. O `find` desce por ela.") : lang.t("\(name) is empty: it fails `-size +10k`.", "\(name) está vazio: não passa no `-size +10k`.")
        case .shallow: return entry.isFolder && entry.depth == 1 ? lang.t("\(name) is at level 1: it comes out, and `find` doesn't go down into it.", "\(name) está no nível 1: sai, e o `find` não desce por ela.") : lang.t("\(name) is at level \(entry.depth): it comes out.", "\(name) está no nível \(entry.depth): sai.")
        case .prune where entry.path == trash: return lang.t("The path is `\(trash)`: `-prune` cuts the way down. The `-o` side doesn't run, so nothing is printed.", "O caminho é `\(trash)`: o `-prune` corta a descida. O lado do `-o` nem roda, e nada é impresso.")
        case .pruneOnly where entry.path == trash: return lang.t("`-prune` cuts the way down, and counts as true. With no action written, `find` prints everything that was true, this folder included.", "O `-prune` corta a descida, e vale como verdadeiro. Sem nenhuma ação escrita, o `find` imprime tudo o que deu verdadeiro, com esta pasta.")
        case .prune, .pruneOnly: return prints ? lang.t("\(name) isn't the trash and is a file: it comes out.", "\(name) não é a lixeira e é um arquivo: sai.") : lang.t("\(name) is a folder: it fails `-type f`, and `find` goes down into it.", "\(name) é uma pasta: não passa no `-type f`, e o `find` desce por ela.")
        }
    }

    private var summary: String {
        let printed = sketch.visits.count { $0 == .printed }, skipped = sketch.visits.count { $0 == .skipped }
        let total = lang.t("\(printed) \(printed == 1 ? "path" : "paths") printed out of 14 entries.", "\(printed) \(printed == 1 ? "caminho impresso" : "caminhos impressos") de 14 entradas.")
        if skipped > 0 { return total + " " + lang.t("\(skipped) were never even visited: filtering and not going down are different things.", "\(skipped) nem foram visitadas: filtrar e não descer são coisas diferentes.") }
        return total + " " + lang.t("All of them were visited: a test decides what comes out, not where `find` goes.", "Todas foram visitadas: um teste decide o que sai, e não por onde o `find` passa.")
    }
}

// MARK: Um processo por arquivo ou um para todos

/// Quantas vezes o comando é chamado. O teste conta as chamadas.
nonisolated enum ExecWay: Int, CaseIterable, Sendable {
    case each, hundred, all

    func calls(_ files: Int) -> Int {
        switch self {
        case .each: files
        case .hundred: (files + 99) / 100
        case .all: 1
        }
    }

    static let counts = [2, 10, 50, 100, 500, 1000, 2000]
    /// Medido com 2.000 arquivos e o comando `true`: 2,8 a 3,2 s com `\;`.
    static let perProcess = 0.0015
}

private struct ExecFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var index = ExecWay.counts.count - 1

    var body: some View {
        let files = ExecWay.counts[index]
        VStack(spacing: 16) {
            VStack(spacing: 4) {
                ToolLabel(lang.t("**\(files.formatted(.number.locale(lang.locale)))** files found", "**\(files.formatted(.number.locale(lang.locale)))** arquivos encontrados"), Theme.text)
                Slider(value: Binding { Double(index) } set: { index = Int($0.rounded()) }, in: 0...Double(ExecWay.counts.count - 1), step: 1)
                    .labelsHidden()
                    .controlSize(.small)
                    .frame(width: 260)
                    .accessibilityLabel(lang.t("Files", "Arquivos"))
                    .accessibilityValue("\(files)")
            }
            VStack(alignment: .leading, spacing: 14) {
                way(.each, "-exec true {} \\;", files)
                way(.hundred, "-print0 | xargs -0 -n 100 true", files)
                way(.all, "-exec true {} +", files)
            }
            .frame(maxWidth: 600 * scale.figureScale)
            FigureNote(lang.t("Each dot is a process started. Starting one took about 1.5 ms on this Mac, and `true` itself does nothing: with `\\;`, the whole wait is the starting.", "Cada ponto é um processo criado. Criar um levou cerca de 1,5 ms neste Mac, e o `true` em si não faz nada: com `\\;`, a espera toda é a criação."), lines: .center)
                .frame(maxWidth: 540)
        }
    }

    private func way(_ way: ExecWay, _ code: String, _ files: Int) -> some View {
        let calls = way.calls(files), seconds = Double(calls) * ExecWay.perProcess, unit = scale.figureScale
        let time = seconds < 0.01 ? lang.t("under 0.01 s", "menos de 0,01 s") : lang.t("about ", "cerca de ") + seconds.formatted(.number.precision(.fractionLength(seconds < 0.1 ? 2 : 1)).locale(lang.locale)) + " s"
        let count = calls == 1 ? lang.t("1 process", "1 processo") : lang.t("\(calls.formatted(.number.locale(lang.locale))) processes", "\(calls.formatted(.number.locale(lang.locale))) processos")
        let tint = way == .each ? ToolInk.lost : way == .hundred ? ToolInk.now : ToolInk.goesOut
        return VStack(alignment: .leading, spacing: 5) {
            FlowLayout(spacing: 10) {
                ToolText(code, ToolInk.argument, size: 12.5, weight: .semibold)
                ToolLabel("**\(count)**, \(time)", tint).fixedSize()
            }
            MeasuredWidth { width in
                let side = 5.5 * unit, per = max(Int(width / side), 1)
                // A altura é a de 2.000 arquivos, para o cartão não pular quando a quantidade muda.
                let rows = (way.calls(ExecWay.counts.last ?? 1) + per - 1) / per
                Canvas { context, _ in
                    for dot in 0..<calls {
                        let spot = CGRect(x: CGFloat(dot % per) * side, y: CGFloat(dot / per) * side, width: side - 1.6, height: side - 1.6)
                        context.fill(Path(ellipseIn: spot), with: .color(tint))
                    }
                }
                .frame(height: CGFloat(rows) * side)
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: Onde o xargs corta

/// O `xargs` do macOS: onde ele corta a entrada, e as chamadas que faz. O teste roda o `xargs`.
nonisolated struct XargsSketch: Sendable, Equatable {
    enum Mode: Int, CaseIterable, Sendable { case plain, null, pairs, each }

    let mode: Mode
    /// A entrada como o `xargs` a recebe, com `\n` ou `\0` depois de cada nome.
    let input: [Character]
    private(set) var calls: [[String]] = []
    /// O trecho da entrada de onde saiu cada argumento, na ordem.
    private(set) var pieces: [Range<Int>] = []
    private(set) var unterminated = false

    init(_ names: [String], mode: Mode) {
        self.mode = mode
        input = names.flatMap { Array($0) + [mode == .null ? "\0" : "\n"] }
        var argument = "", quoted = false, quote: Character?, waiting: [String] = [], from: Int?, line = 0..<0, at = 0
        func close(_ end: Int) {
            defer { argument = ""; quoted = false; from = nil }
            guard let start = from, !argument.isEmpty || quoted else { return }
            if mode == .each {
                // As palavras da linha voltam a ser um argumento só, com um espaço entre elas.
                waiting = [waiting.isEmpty || waiting[0].isEmpty ? argument : waiting[0] + " " + argument]
                line = (line.isEmpty ? start : line.lowerBound)..<end
            } else {
                waiting.append(argument)
                pieces.append(start..<end)
            }
        }
        func call() {
            guard !waiting.isEmpty else { return }
            calls.append(waiting)
            waiting = []
        }
        reading: while at < input.count {
            let char = input[at]
            defer { at += 1 }
            if mode == .null {
                if char == "\0" { close(at) } else { from = from ?? at; argument.append(char) }
                continue
            }
            switch char {
            case "\n":
                if quote != nil { unterminated = true; break reading }
                close(at)
                if mode == .each {
                    if waiting.isEmpty { waiting = [""] }
                    pieces.append(line)
                    line = 0..<0
                    call()
                }
            case " " where quote == nil: close(at)
            case "'" where quote != "\"", "\"" where quote != "'":
                quote = quote == nil ? char : nil
                quoted = true
                from = from ?? at
            case "\\" where quote == nil && at + 1 < input.count:
                from = from ?? at
                at += 1
                argument.append(input[at])
            default:
                from = from ?? at
                argument.append(char)
            }
            if mode == .pairs, waiting.count == 2 { call() }
        }
        if !unterminated { call() }
    }

    /// A entrada com `\n` e `\0` escritos por extenso, em duas casas, e os trechos nas posições novas.
    var shown: (text: String, pieces: [Range<Int>]) {
        var text = "", starts: [Int] = []
        for char in input {
            starts.append(text.count)
            text += char == "\n" ? "\\n" : char == "\0" ? "\\0" : String(char)
        }
        starts.append(text.count)
        return (text, pieces.map { starts[$0.lowerBound]..<starts[$0.upperBound] })
    }

    var command: String {
        switch mode {
        case .plain: "find … | xargs ls"
        case .null: "find … -print0 | xargs -0 ls"
        case .pairs: "find … | xargs -n 2 ls"
        case .each: "find … | xargs -I {} ls {}"
        }
    }

    static func names(_ lang: AppLanguage) -> [String] { [lang.t("new year party.jpg", "festa de ano.jpg"), lang.t("mom's cake.jpg", "copo d'água.jpg"), lang.t("tree.png", "arvore.png")] }
}

private struct XargsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var mode = XargsSketch.Mode.plain
    @State private var typed: String?

    var body: some View {
        let samples = XargsSketch.names(lang), second = typed ?? samples[0]
        let names = [lang.t("beach.jpg", "praia.jpg"), second, lang.t("dinner.jpeg", "ceia.jpeg")].filter { !$0.isEmpty }
        let sketch = XargsSketch(names, mode: mode)
        VStack(spacing: 14) {
            FigurePicker(label: "xargs", selection: $mode, options: [(.plain, "xargs"), (.null, "-print0 | xargs -0"), (.pairs, "xargs -n 2"), (.each, "xargs -I {}")])
            ToolSample(lang.t("Second name", "Segundo nome"), samples, Binding { second } set: { typed = $0.filter { $0 != "/" } }, limit: 22)
            ToolCommand(sketch.command)
            VStack(spacing: 5) {
                ToolLabel(mode == .null ? lang.t("what comes in, with a null byte after each name", "o que entra, com um byte nulo depois de cada nome") : lang.t("what comes in, with a line break after each name", "o que entra, com uma quebra de linha depois de cada nome"))
                MeasuredWidth { width in
                    TextRail(sketch.shown.text, marks: sketch.shown.pieces.enumerated().map { .init(id: $0, range: $1, tint: ToolInk.part($0)) }, width: width, size: 14, showsSpaces: true, faint: true)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                ForEach(0..<3, id: \.self) { index in
                    if index < sketch.calls.count { call(index, sketch) } else { Color.clear.frame(width: 1, height: 28 * scale.figureScale) }
                }
            }
            FigureNote(note(sketch, second), color: sketch.unterminated ? Theme.fail : Theme.secondary, reserving: [String(repeating: "a", count: 170)], lines: .center)
                .frame(maxWidth: 560)
        }
        .glides(sketch)
    }

    private func call(_ index: Int, _ sketch: XargsSketch) -> some View {
        let before = sketch.calls.prefix(index).reduce(0) { $0 + $1.count }
        return HStack(alignment: .top, spacing: 8) {
            HStack(spacing: 8) {
                ToolLabel(lang.t("call \(index + 1)", "chamada \(index + 1)")).fixedSize()
                ToolText("ls", ToolInk.program, size: 13, weight: .semibold)
            }
            .frame(height: 28 * scale.figureScale)
            FlowLayout(spacing: 6) {
                ForEach(sketch.calls[index].indices, id: \.self) { at in
                    ToolText(sketch.calls[index][at], size: 12.5)
                        .padding(.horizontal, 8)
                        .frame(minHeight: 28 * scale.figureScale)
                        .toolBox(ToolInk.part(before + at))
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ sketch: XargsSketch, _ second: String) -> String {
        let count = sketch.calls.count, arguments = sketch.pieces.count
        if sketch.unterminated {
            return count == 0 ? lang.t("The apostrophe opens a quoted text that the line doesn't close: `unterminated quote`. No call was made, and the status is 1.", "O apóstrofo abre um texto entre aspas que a linha não fecha: `unterminated quote`. Nenhuma chamada foi feita, e o código é 1.")
                : lang.t("`unterminated quote`: `xargs` stops halfway. \(count == 1 ? "One call had" : "\(count) calls had") already been made, and the last file never gets its turn.", "`unterminated quote`: o `xargs` para no meio. \(count == 1 ? "Uma chamada já tinha" : "\(count) chamadas já tinham") sido feita\(count == 1 ? "" : "s"), e o último arquivo não chega a ter a vez.")
        }
        if mode == .null { return lang.t("Only the null byte cuts. Spaces, quotes and apostrophes are part of the name, and each file is one argument.", "Só o byte nulo corta. Espaços, aspas e apóstrofos fazem parte do nome, e cada arquivo é um argumento.") }
        if mode == .each { return lang.t("One call per line, and a space doesn't cut. Two spaces in a row become one, though, and quotes and backslashes still have a meaning of their own.", "Uma chamada por linha, e um espaço não corta. Mas dois seguidos viram um, e as aspas e a barra invertida continuam com sentido próprio.") }
        let calls = count == 1 ? lang.t("in one call", "numa chamada") : lang.t("in \(count) calls", "em \(count) chamadas")
        if arguments > 3 { return lang.t("Three files became \(arguments) arguments, \(calls): every space cuts. `ls` will look for files that don't exist.", "Três arquivos viraram \(arguments) argumentos, \(calls): todo espaço corta. O `ls` vai procurar arquivos que não existem.") }
        return lang.t("Three files, \(arguments) arguments, \(calls). It works because no name has a space or a quote.", "Três arquivos, \(arguments) argumentos, \(calls). Dá certo porque nenhum nome tem espaço nem aspas.")
    }
}
