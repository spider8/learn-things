import LearnCore
import LearnUI
import SwiftUI

enum RegexFigures: String, FigureGroup {
    case globOrRegex = "glob-or-regex"
    case anatomy = "regex-anatomy"
    case greedyWalk = "greedy-walk"

    var body: some View {
        switch self {
        case .globOrRegex: GlobOrRegexFigure()
        case .anatomy: AnatomyFigure()
        case .greedyWalk: GreedyFigure()
        }
    }
}

extension RegexSketch.Problem {
    func words(_ lang: AppLanguage) -> String {
        switch self {
        case .empty: lang.t("Type a pattern.", "Digite um padrão.")
        case .group: lang.t("This drawing has no groups or alternatives: use letters, `.`, `[ ]`, `^`, `$`, `*`, `+`, `?` and `{n,m}`.", "Este desenho não tem grupos nem alternativas: use letras, `.`, `[ ]`, `^`, `$`, `*`, `+`, `?` e `{n,m}`.")
        case .nothingToRepeat: lang.t("The repetition has nothing before it to repeat.", "A repetição não tem nada antes dela para repetir.")
        case .openBracket: lang.t("The `[` list was not closed, or a range runs backwards.", "A lista do `[` não fechou, ou uma faixa está ao contrário.")
        case .unknownEscape: lang.t("This drawing doesn't know that escape.", "Este desenho não conhece esse escape.")
        case .badCount: lang.t("The count goes in braces: `{3}`, `{2,}` or `{1,3}`.", "A contagem vai entre chaves: `{3}`, `{2,}` ou `{1,3}`.")
        }
    }
}

// MARK: Greedy

/// The figure's examples: the pattern and the line.
nonisolated enum GreedyExample {
    static func all(_ lang: AppLanguage) -> [(pattern: String, line: String)] {
        let tags = lang.t("<b>one</b> and <b>two</b>", "<b>um</b> e <b>dois</b>")
        return [("<b>.*</b>", tags), ("<b>[^<]*</b>", tags), ("a*", "xaax"), ("[0-9]+ms", "took=120ms")]
    }
}

private struct GreedyFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var example = 0
    @State private var pattern: String?
    @State private var line: String?

    var body: some View {
        let examples = GreedyExample.all(lang), chosen = examples[example]
        let shownPattern = pattern ?? chosen.pattern, shownLine = line ?? chosen.line
        let sketch = RegexSketch(shownPattern), steps = sketch.steps(shownLine)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Pattern", "Padrão"), selection: Binding { pattern == nil && line == nil ? example : -1 } set: { example = max($0, 0); pattern = nil; line = nil },
                         options: examples.enumerated().map { ($0, $1.pattern) } + (pattern == nil && line == nil ? [] : [(-1, lang.t("yours", "o seu"))]))
            FlowLayout(spacing: 12) {
                ToolField(lang.t("pattern (extended)", "padrão (estendida)"), Binding { shownPattern } set: { pattern = $0 }, limit: 24, width: 170)
                ToolField(lang.t("line", "linha"), Binding { shownLine } set: { line = $0 }, limit: 40, width: 260)
            }
            if let steps {
                if sketch.problem == nil {
                    GreedySteps(sketch: sketch, line: shownLine, steps: steps).id(shownPattern + "\n" + shownLine)
                } else {
                    message(sketch.problem?.words(lang) ?? "")
                }
            } else {
                message(lang.t("This search takes more than \(RegexSketch.stepLimit) steps. Try a shorter line.", "Esta busca passa de \(RegexSketch.stepLimit) passos. Tente uma linha mais curta."))
            }
        }
    }

    private func message(_ text: String) -> some View {
        FigureNote(text, color: Theme.warn, lines: .center).frame(maxWidth: 480, minHeight: 220)
    }
}

private struct GreedySteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let sketch: RegexSketch
    let line: String
    let steps: [RegexSketch.Step]

    var body: some View {
        let printed = max(steps.last?.found.filter { !$0.isEmpty }.count ?? 0, 1)
        FigureSteps(notes: steps.map(note), pace: .milliseconds(1700)) { index in
            let step = steps[index]
            VStack(spacing: 16) {
                FlowLayout(spacing: 6, centered: true) {
                    ForEach(sketch.pieces.indices, id: \.self) { chip($0, step) }
                }
                MeasuredWidth { width in
                    TextRail(line, marks: marks(step), cursor: step.at, width: width, size: 16, showsSpaces: true)
                }
                ToolOutput(lang.t("what grep -oE prints", "o que o grep -oE imprime"), step.found.filter { !$0.isEmpty }.map { String(Array(line)[$0]) }, rows: min(printed, 4))
                    .frame(maxWidth: 420 * scale.figureScale)
            }
        }
    }

    private func chip(_ index: Int, _ step: RegexSketch.Step) -> some View {
        let tint = ToolInk.part(index), taken = index < step.spans.count, now = step.piece == index
        let state = taken ? lang.t("took \(step.spans[index].count)", "pegou \(step.spans[index].count)") : now && step.kind == .short ? lang.t("doesn't fit", "não cabe") : "–"
        return VStack(spacing: 4) {
            ToolText(visibleText(sketch.pieces[index].source), size: 15, weight: .semibold)
                .padding(.horizontal, 9)
                .frame(minHeight: 30 * scale.figureScale)
                .toolBox(tint, lit: taken || now)
                .overlay {
                    if now { RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(ToolInk.now, lineWidth: 2) }
                }
            ToolLabel(state, now && step.kind == .short ? ToolInk.lost : taken ? tint : Theme.tertiary, strong: now).fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    private func marks(_ step: RegexSketch.Step) -> [TextRail.Mark] {
        let current = sketch.pieces.indices.map { index -> TextRail.Mark in
            let end = step.spans.last?.upperBound ?? step.at
            return .init(id: index, range: index < step.spans.count ? step.spans[index] : end..<end, tint: ToolInk.part(index), strong: index < step.spans.count)
        }
        // What hasn't taken anything yet doesn't show; what took zero characters is a dash.
        let visible = current.filter { $0.id < step.spans.count }
        let old = step.found.enumerated().filter { step.spans.isEmpty || $0.element != (step.spans[0].lowerBound..<step.spans[step.spans.count - 1].upperBound) }
        return old.map { .init(id: 1000 + $0.offset, range: $0.element, tint: ToolInk.hit, strong: false) } + visible
    }

    private func note(_ step: RegexSketch.Step) -> String {
        let chars = Array(line), piece = step.piece.map { sketch.pieces[$0] }, name = piece.map { "`\(visibleText($0.source))`" } ?? ""
        let here = step.at < chars.count ? lang.t("here comes `\(visibleGlyph(chars[step.at]))`", "aqui vem `\(visibleGlyph(chars[step.at]))`") : lang.t("the line is over", "a linha acabou")
        switch step.kind {
        case .seek(let from) where from == step.at:
            return lang.t("The search tries position \(step.at): the first piece, \(name), fits here.", "A busca tenta a posição \(step.at): a primeira peça, \(name), cabe aqui.")
        case .seek(let from):
            return lang.t("\(name) doesn't fit at \(from == step.at - 1 ? "position \(from)" : "positions \(from) to \(step.at - 1)"). The search moves right, one position at a time, up to \(step.at).", "\(name) não cabe \(from == step.at - 1 ? "na posição \(from)" : "nas posições \(from) a \(step.at - 1)"). A busca anda para a direita, uma posição por vez, até a \(step.at).")
        case .take(let times):
            guard let piece else { return "" }
            if !piece.repeats { return piece.atom == .lineEnd || piece.atom == .lineStart ? lang.t("\(name) takes no character: it only checks the place.", "\(name) não pega caractere nenhum: só confere o lugar.") : step.piece == sketch.pieces.count - 1 ? lang.t("\(name) fits, and it was the last piece.", "\(name) cabe, e era a última peça.") : lang.t("\(name) fits. The next piece starts right after it.", "\(name) cabe. A peça seguinte começa logo depois.") }
            if times == 0 { return lang.t("\(name) accepts **nothing**: \(here), and it takes 0 characters without failing.", "\(name) aceita **nada**: \(here), e ela pega 0 caracteres sem falhar.") }
            let stop = piece.max == times ? lang.t("its maximum", "o máximo dela") : here
            return lang.t("\(name) is greedy: it takes \(times), as many as it can, and stops because \(stop)\(piece.max == times ? " was reached" : "").", "\(name) é gulosa: pega \(times), tudo o que consegue, e para porque \(piece.max == times ? "chegou ao máximo" : stop).")
        case .short:
            return lang.t("\(name) has to fit here, and \(here).", "\(name) precisa caber aqui, e \(here).")
        case .giveBack(let fits):
            let next = step.piece.map { "`\(visibleText(sketch.pieces[$0 + 1].source))`" } ?? ""
            return fits ? lang.t("\(name) gives back one more character, and now \(next) fits.", "\(name) devolve mais um caractere, e agora \(next) cabe.")
                : lang.t("\(name) gives back one character. \(next) doesn't fit yet: \(here).", "\(name) devolve um caractere. \(next) ainda não cabe: \(here).")
        case .giveUp:
            return lang.t("No piece has anything left to give back: nothing matches starting at \(step.at). The search moves one position.", "Nenhuma peça tem mais o que devolver: nada casa começando na \(step.at). A busca anda uma posição.")
        case .match:
            let from = step.spans.first?.lowerBound ?? 0
            if from == step.at, !step.found.contains(from..<from) { return lang.t("It matched nothing again, but right up against the previous match. That one doesn't count, and the search moves one position.", "Casou com nada de novo, mas encostado no casamento anterior. Esse não conta, e a busca anda uma posição.") }
            return from == step.at
                ? lang.t("Every piece fitted, taking 0 characters: the pattern matched **nothing**, at position \(from). It counts as a match, and `grep -o` has nothing to print.", "Todas as peças couberam, pegando 0 caracteres: o padrão casou com **nada**, na posição \(from). Vale como casamento, e o `grep -o` não tem o que imprimir.")
                : lang.t("Every piece fitted: it matched from \(from) to \(step.at - 1). The search goes on from \(step.at).", "Todas as peças couberam: casou da \(from) à \(step.at - 1). A busca continua da \(step.at).")
        case .done:
            return step.found.isEmpty ? lang.t("The line is over and nothing matched.", "A linha acabou e nada casou.") : lang.t("The line is over: there is nowhere else to start.", "A linha acabou: não há outro lugar para começar.")
        }
    }
}

// MARK: Glob or regular expression

/// The same pattern read by the shell and by `grep`. The test runs all three with the same names in a folder.
nonisolated struct PatternReading: Sendable {
    enum Way: Int, CaseIterable, Sendable { case glob, anywhere, wholeLine }

    static let names = ["a", "ab", "abc", "atxt", "a.txt", "b.txt"]
    static let patterns = ["a*", "a?", "ab*", "a.txt", "*.txt"]

    let pattern: String
    let regex: RegexSketch
    /// Nil when no regular expression that looks alike says what the glob says.
    let translation: String?
    /// What `echo` receives from the unquoted pattern, with `.` and `..` if that is the case.
    let glob: [String]
    /// A character that is neither glob nor regular expression in this drawing.
    let unknown: Character?

    init(_ pattern: String) {
        self.pattern = pattern
        unknown = pattern.first == "-" ? "-" : pattern.first { !($0.isLetter || $0.isNumber || ".*?[]!^+-_".contains($0)) }
        glob = unknown == nil ? Array(ExpansionSketch("echo " + pattern, variables: [:], files: Self.names).argv.dropFirst()) : []
        regex = RegexSketch(pattern)
        let translated = GlobTranslation(pattern)
        translation = unknown == nil && translated.isFaithful(Self.names) ? translated.regex : nil
    }

    /// The part of the name that matched; nil if the name is left out.
    func hit(_ way: Way, _ name: String) -> Range<Int>? {
        let whole = 0..<name.count
        switch way {
        case .glob: return glob.contains(name) ? whole : nil
        case .anywhere: return regex.matches(name).max { ($0.count, -$0.lowerBound) < ($1.count, -$1.lowerBound) }
        case .wholeLine: return RegexSketch("^" + pattern + "$").matches(name).contains(whole) ? whole : nil
        }
    }
}

private struct GlobOrRegexFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var pattern = "a*"
    @State private var typed = ""

    var body: some View {
        let reading = PatternReading(typed.isEmpty ? pattern : typed)
        VStack(spacing: 14) {
            FlowLayout(spacing: 10) {
                FigurePicker(label: lang.t("Pattern", "Padrão"), selection: Binding { typed.isEmpty ? pattern : "" } set: { pattern = $0; typed = "" },
                             options: PatternReading.patterns.map { ($0, $0) } + (typed.isEmpty ? [] : [("", lang.t("yours", "o seu"))]))
                LimitedField($typed, upTo: .characters(10)) {
                    TextField(lang.t("or type one", "ou digite um"), text: $0)
                        .accessibilityLabel(lang.t("or type one", "ou digite um"))
                        .textFieldStyle(.roundedBorder)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                        .autocorrectionDisabled()
                }
                .frame(width: 110 * scale.figureScale)
            }
            HStack(alignment: .top, spacing: 8) {
                ForEach(PatternReading.Way.allCases, id: \.self) { column($0, reading) }
            }
            .frame(maxWidth: 620 * scale.figureScale)
            .opacity(reading.unknown == nil ? 1 : 0.4)
            // Without knowing a character, the conversion would come out wrong: it disappears, and
            // its place stays.
            HStack(spacing: 8) {
                ToolLabel(lang.t("the glob as a regex", "o glob como regex")).fixedSize()
                ToolText(reading.pattern, ToolInk.hit, size: 13, weight: .semibold)
                FigureArrow()
                ToolText(reading.translation ?? "", ToolInk.hit, size: 13, weight: .semibold)
            }
            .opacity(reading.translation == nil ? 0 : 1)
            .accessibilityElement(children: .combine)
            .accessibilityHidden(reading.translation == nil)
            FigureNote(note(reading), reserving: [String(repeating: "a", count: 170)], lines: .center)
                .frame(maxWidth: 560)
        }
        .glides(reading.pattern)
    }

    private func column(_ way: PatternReading.Way, _ reading: PatternReading) -> some View {
        let title = switch way {
        case .glob: "echo \(reading.pattern)"
        case .anywhere: "grep -E"
        case .wholeLine: "grep -xE"
        }
        let role = switch way {
        case .glob: lang.t("the shell, whole name", "o shell, nome inteiro")
        case .anywhere: lang.t("anywhere in the name", "em qualquer lugar do nome")
        case .wholeLine: lang.t("the name from end to end", "o nome de ponta a ponta")
        }
        let broken = reading.unknown == nil && way != .glob && reading.regex.problem != nil
        let count = broken ? 0 : PatternReading.names.filter { reading.hit(way, $0) != nil }.count
        return VStack(spacing: 6) {
            ToolText(title, ToolInk.program, size: 12.5, weight: .semibold).minimumScaleFactor(0.7).lineLimit(1)
            ToolLabel(role).multilineTextAlignment(.center).frame(minHeight: 30 * scale.figureScale, alignment: .top)
            ForEach(PatternReading.names, id: \.self) { name in
                let hit = broken || reading.unknown != nil ? nil : reading.hit(way, name)
                TextRail(name, marks: hit.map { [.init(id: 0, range: $0, tint: ToolInk.hit)] } ?? [], width: 90 * scale.figureScale, size: 13)
                    .opacity(hit == nil ? 0.35 : 1)
                    .accessibilityValue(hit == nil ? lang.t("stays out", "fica de fora") : lang.t("matches", "casa"))
            }
            ToolLabel(reading.unknown != nil ? "–" : broken ? lang.t("error, status 2", "erro, código 2") : way == .glob && reading.glob == [".", ".."] ? lang.t("only `.` and `..`", "só `.` e `..`")
                      : count == 0 && way == .glob ? lang.t("none: stays `\(reading.pattern)`", "nenhum: fica `\(reading.pattern)`") : lang.t("\(count) of \(PatternReading.names.count)", "\(count) de \(PatternReading.names.count)"),
                      broken ? ToolInk.lost : Theme.text, strong: true)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    private func note(_ reading: PatternReading) -> String {
        if reading.unknown == "-" { return lang.t("A pattern that starts with `-` is read as options, by `echo` and by `grep`. This drawing does not test it.", "Um padrão que começa com `-` é lido como opções, pelo `echo` e pelo `grep`. Este desenho não o testa.") }
        if let unknown = reading.unknown { return lang.t("This drawing does not know what \(charCode(unknown)) does here. It knows letters, digits, `.`, `*`, `?`, `+`, `^` and `[ ]`.", "Este desenho não sabe o que o \(charCode(unknown)) faz aqui. Ele conhece letras, dígitos, `.`, `*`, `?`, `+`, `^` e `[ ]`.") }
        if reading.glob == [".", ".."] { return lang.t("In the regular expression, `.*` is any text. In the glob, the dot is just a dot: in bash 3.2 only `.` and `..` start with one here, the current folder and the one above. `zsh` leaves those two out.", "Na expressão regular, `.*` é um texto qualquer. No glob, o ponto é só um ponto: no bash 3.2, aqui só `.` e `..` começam com um, a pasta atual e a de cima. O `zsh` deixa os dois de fora.") }
        if reading.regex.problem == .nothingToRepeat { return lang.t("As a glob, the `*` is any text on its own. As a regular expression it repeats what comes before it, and here nothing does: `repetition-operator operand invalid`.", "Como glob, o `*` sozinho é um texto qualquer. Como expressão regular, ele repete o que vem antes, e aqui não vem nada: `repetition-operator operand invalid`.") }
        if let problem = reading.regex.problem { return problem.words(lang) }
        if reading.translation == nil { return lang.t("The two read the range differently. In the bash of macOS it follows the language, `aAbBcC…`, and uppercase mixes with lowercase. `grep` goes by the code of each character.", "Cada um lê o intervalo de um jeito. No bash do macOS ele segue a ordem do idioma, `aAbBcC…`, e maiúsculas e minúsculas se misturam. O `grep` vai pelo código de cada caractere.") }
        switch reading.pattern {
        case "a*": return lang.t("To `grep`, `a*` is \"zero or more a's\". Zero is allowed, so it matches nothing at the start of `b.txt`, and every line comes out.", "Para o `grep`, `a*` é \"zero ou mais letras a\". Zero vale, então ele casa com nada no começo de `b.txt`, e toda linha sai.")
        case "a?": return lang.t("In the glob, `?` is exactly one character. In the regular expression, it makes the `a` optional.", "No glob, `?` é exatamente um caractere. Na expressão regular, ele torna o `a` opcional.")
        case "ab*": return lang.t("The regular expression asks for an `a` and lets the `b` be missing: any name with an `a` will do.", "A expressão regular pede um `a` e deixa o `b` faltar: serve qualquer nome com um `a`.")
        case "a.txt": return lang.t("Here the two almost agree. The regex's dot takes any character, but it takes **one**: `atxt` has none left over between the `a` and the `t`.", "Aqui os dois quase concordam. O ponto da regex aceita qualquer caractere, mas exige **um**: em `atxt` não sobra nenhum entre o `a` e o `t`.")
        default: return lang.t("The glob covers the whole name. `grep` is happy with a stretch of it, unless there is a `-x`.", "O glob cobre o nome inteiro. O `grep` se contenta com um trecho dele, a menos que haja um `-x`.")
        }
    }
}

// MARK: Anatomy of an IP

/// `^([0-9]{1,3}\.){3}[0-9]{1,3}` against a line, piece by piece. The test compares the final span
/// with `grep -oE`.
nonisolated struct AddressWalk: Sendable {
    enum Part: Int, CaseIterable, Sendable { case start, digits, dot, last }
    struct Step: Sendable {
        var part: Part
        /// The group's iteration, from 1 to 3.
        var lap: Int
        var range: Range<Int>
        var fits: Bool
    }

    static let pattern = #"^([0-9]{1,3}\.){3}[0-9]{1,3}"#
    static let samples = ["192.0.2.77", "999.1.1.1", "1234.5.6.7", "10.1.2"]

    let text: String
    let steps: [Step]
    var match: Range<Int>? { steps.last.flatMap { $0.fits ? 0..<$0.range.upperBound : nil } }

    init(_ text: String) {
        self.text = text
        let chars = Array(text)
        var steps = [Step(part: .start, lap: 0, range: 0..<0, fits: true)], at = 0
        func digits() -> Int { min(chars[at...].prefix { $0.isASCII && $0.isNumber }.count, 3) }
        walk: do {
            for lap in 1...3 {
                let count = digits()
                steps.append(Step(part: .digits, lap: lap, range: at..<at + count, fits: count > 0))
                guard count > 0 else { break walk }
                at += count
                let dot = at < chars.count && chars[at] == "."
                steps.append(Step(part: .dot, lap: lap, range: at..<at + (dot ? 1 : 0), fits: dot))
                guard dot else { break walk }
                at += 1
            }
            let count = digits()
            steps.append(Step(part: .last, lap: 0, range: at..<at + count, fits: count > 0))
        }
        self.steps = steps
    }
}

private struct AnatomyFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var sample = AddressWalk.samples[0]

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Text", "Texto"), selection: $sample, options: AddressWalk.samples.map { ($0, $0) })
            AnatomySteps(walk: AddressWalk(sample)).id(sample)
        }
    }
}

private struct AnatomySteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let walk: AddressWalk

    var body: some View {
        FigureSteps(notes: walk.steps.map(note), pace: .milliseconds(1700)) { index in
            let step = walk.steps[index]
            VStack(spacing: 18) {
                FlowLayout(spacing: 6) {
                    piece(.start, "^", lang.t("start", "começo"), step)
                    VStack(spacing: 5) {
                        HStack(alignment: .top, spacing: 4) {
                            ToolText("(", Theme.secondary, size: 20)
                            piece(.digits, "[0-9]{1,3}", lang.t("1 to 3 digits", "1 a 3 dígitos"), step)
                            piece(.dot, #"\."#, lang.t("a dot", "um ponto"), step)
                            ToolText("){3}", Theme.secondary, size: 20)
                        }
                        HStack(spacing: 4) {
                            ForEach(1...3, id: \.self) { lap in
                                Capsule().fill(lap < step.lap || step.part == .last ? ToolInk.goesOut : lap == step.lap ? ToolInk.now : Theme.progressTrack)
                                    .frame(width: 22 * scale.figureScale, height: 5)
                            }
                            ToolLabel(step.lap > 0 ? lang.t("lap \(step.lap) of 3", "volta \(step.lap) de 3") : lang.t("3 laps", "3 voltas")).fixedSize()
                        }
                    }
                    .padding(6)
                    .toolBox(Theme.tertiary, lit: false, dashed: true)
                    piece(.last, "[0-9]{1,3}", lang.t("1 to 3 digits", "1 a 3 dígitos"), step)
                }
                MeasuredWidth { width in
                    TextRail(walk.text, marks: walk.steps.prefix(index + 1).enumerated().filter { !$0.element.range.isEmpty }.map { .init(id: $0.offset, range: $0.element.range, tint: tint($0.element.part), strong: $0.offset == index) },
                             cursor: step.range.upperBound, width: width, size: 22)
                }
            }
        }
    }

    private func tint(_ part: AddressWalk.Part) -> Color { ToolInk.part(part.rawValue) }

    private func piece(_ part: AddressWalk.Part, _ code: String, _ role: String, _ step: AddressWalk.Step) -> some View {
        let now = step.part == part
        return VStack(spacing: 3) {
            ToolText(code, size: 14, weight: .semibold)
                .padding(.horizontal, 7)
                .frame(minHeight: 28 * scale.figureScale)
                .toolBox(now && !step.fits ? ToolInk.lost : tint(part), lit: now)
            ToolLabel(role, !now ? Theme.secondary : step.fits ? tint(part) : ToolInk.lost, strong: now).fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ step: AddressWalk.Step) -> String {
        let chars = Array(walk.text), taken = String(chars[step.range])
        let next = step.range.upperBound < chars.count ? "`\(chars[step.range.upperBound])`" : lang.t("the end", "o fim")
        switch step.part {
        case .start: return lang.t("`^` takes nothing. It only allows a match that starts here, at the beginning of the line.", "O `^` não pega nada. Ele só aceita um casamento que comece aqui, no começo da linha.")
        case .digits:
            return step.fits ? lang.t("Lap \(step.lap): `[0-9]{1,3}` takes `\(taken)`\(step.range.count == 3 ? ", its maximum of three" : "").", "Volta \(step.lap): `[0-9]{1,3}` pega `\(taken)`\(step.range.count == 3 ? ", o máximo de três" : "").")
                : lang.t("Lap \(step.lap): a digit is needed, and here comes \(next). Nothing matches.", "Volta \(step.lap): precisa de um dígito, e aqui vem \(next). Nada casa.")
        case .dot:
            return step.fits ? lang.t(#"Lap \#(step.lap): `\.` takes the dot. Without the backslash, any character would do."#, #"Volta \#(step.lap): `\.` pega o ponto. Sem a barra, serviria qualquer caractere."#)
                : lang.t("Lap \(step.lap): a dot is needed, and here comes \(next). The digits could give one back, but then a digit would come here. Nothing matches.", "Volta \(step.lap): precisa de um ponto, e aqui vem \(next). Os dígitos podem devolver um, mas aí viria um dígito. Nada casa.")
        case .last:
            guard step.fits else { return lang.t("The last piece needs a digit, and here comes \(next). Nothing matches.", "A última peça precisa de um dígito, e aqui vem \(next). Nada casa.") }
            let bad = walk.text.split(separator: ".").contains { (Int($0) ?? 0) > 255 }
            return bad ? lang.t("It matched, and `\(walk.text)` is not an address: each part goes up to 255. The expression describes the **shape**; the value has to be checked with arithmetic.", "Casou, e `\(walk.text)` não é um endereço: cada parte vai até 255. A expressão descreve a **forma**; o valor se confere com conta.")
                : lang.t("The last part has no dot after it, so it stays outside the group: `\(taken)`. It matched from end to end.", "A última parte não tem ponto depois, e por isso fica fora do grupo: `\(taken)`. Casou de ponta a ponta.")
        }
    }
}
