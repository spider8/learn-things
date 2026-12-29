import EditorCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

// Parte 3, "Andar pelo texto": o Walker, as paradas das palavras, a conta dos parênteses e os objetos.

/// O número que o `inc()` e o `dec()` devolvem, na cor que ele tem nas duas figuras do `Walker`.
private struct ReturnCode: View {
    @Environment(\.textScale) private var scale
    let code: Int?
    var size: CGFloat = 30

    static func tint(_ code: Int) -> Color {
        switch code {
        case 0: FigureInk.motion
        case 1: FigureInk.object
        case 2: FigureInk.count
        default: Theme.fail
        }
    }

    var body: some View {
        let tint = code.map(Self.tint) ?? Theme.tertiary
        let shape = RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
        Text(code.map { "\($0)".replacing("-", with: "−") } ?? " ")
            .font(Theme.scaled(size * 0.55, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
            .foregroundStyle(tint)
            .frame(width: size * 1.15 * scale.figureScale, height: size * scale.figureScale)
            .background(tint.opacity(0.15), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(0.5)))
    }
}

/// `um`, uma linha vazia e `oi`, um passo por clique, com o que cada passo devolve.
struct WalkerStepsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @Namespace private var space
    /// Os passos dados: verdadeiro para o `inc()`.
    @State private var taken: [Bool] = []

    private static let lines = ["um", "", "oi"]

    private var steps: [Bool] { photographed.map { Array(repeating: true, count: $0) } ?? taken }

    private func walked() -> (at: TextPos, codes: [Int]) {
        var walker = TextWalker(Self.lines, at: TextPos(0, 0))
        let codes = steps.map { $0 ? walker.inc() : walker.dec() }
        return (walker.at, codes)
    }

    var body: some View {
        let (place, codes) = walked()
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 28) {
                    text(at: place)
                    answer(codes.last).frame(width: 260 * scale.figureScale, alignment: .leading)
                }
                VStack(alignment: .leading, spacing: 14) {
                    text(at: place)
                    answer(codes.last)
                }
            }
            trail(codes)
            HStack(spacing: 8) {
                Button { taken.append(false) } label: { Label("dec()", systemImage: "arrow.left") }
                Button { taken.append(true) } label: { Label("inc()", systemImage: "arrow.right") }
                Button { taken = [] } label: { Label(lang.t("Restart", "Recomeçar"), systemImage: "arrow.counterclockwise") }
                    .disabled(taken.isEmpty)
            }
            .controlSize(.small)
        }
        .motionSafeAnimation(.smooth(duration: 0.3), value: steps)
    }

    private func text(at place: TextPos) -> some View {
        let width = (30 * scale.figureScale).rounded()
        return VStack(alignment: .leading, spacing: 6) {
            ForEach(Self.lines.indices, id: \.self) { row in
                let line = Array(Self.lines[row])
                HStack(spacing: 4) {
                    Text(lang.t("line \(row)", "linha \(row)"))
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .padding(.trailing, 6)
                        .fixedSize()
                    ForEach(0...line.count, id: \.self) { col in
                        LetterCell(char: col < line.count ? line[col] : nil, width: width)
                            .overlay {
                                if place == TextPos(row, col) {
                                    let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                                    shape.fill(FigureInk.verb.opacity(0.22))
                                        .overlay(shape.strokeBorder(FigureInk.verb, lineWidth: 2.5))
                                        .matchedGeometryEffect(id: "walker", in: space)
                                }
                            }
                    }
                }
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Walker at line \(place.row), column \(place.col)", "Walker na linha \(place.row), coluna \(place.col)"))
    }

    private func answer(_ code: Int?) -> some View {
        HStack(spacing: 12) {
            ReturnCode(code: code, size: 38)
            FigureNote(meaning(code), color: Theme.text, reserving: [nil, 0, 1, 2, -1].map(meaning))
        }
        .accessibilityElement(children: .combine)
    }

    private func meaning(_ code: Int?) -> String {
        let back = steps.last == false
        return switch code {
        case nil: lang.t("Press `inc()` to walk one character.", "Aperte `inc()` para andar um caractere.")
        case 0: lang.t("It walked inside the line.", "Andou dentro da linha.")
        case 1: back ? lang.t("It went up, to the end of the line above.", "Subiu para o fim da linha de cima.") : lang.t("It changed lines.", "Mudou de linha.")
        case 2: lang.t("It fell on the end of the line, where there is no character.", "Caiu no fim da linha, onde não há caractere.")
        default: back ? lang.t("It was already at the start of the text.", "Já estava no começo do texto.") : lang.t("There is no more text: it stays.", "Não há mais texto: fica parado.")
        }
    }

    /// Os últimos retornos, em fila.
    private func trail(_ codes: [Int]) -> some View {
        let last = Array(codes.enumerated().suffix(8))
        return HStack(spacing: 4) {
            ForEach(last, id: \.offset) { ReturnCode(code: $0.element, size: 20) }
            if last.isEmpty { ReturnCode(code: nil, size: 20) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Returned so far: ", "Devolveu até agora: ") + codes.map(String.init).joined(separator: ", "))
    }
}

/// Os quatro retornos do `inc()`, cada um com o passo que o dá, numa coluna que cabe no painel da peça.
struct WalkerCodesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            row(0, lang.t("walked inside the line", "andou na linha")) {
                cell("u")
                FigureArrow()
                cell("m", here: true)
            }
            row(2, lang.t("fell on the end of the line", "caiu no fim da linha")) {
                cell("m")
                FigureArrow()
                cell(nil, here: true)
            }
            row(1, lang.t("went to the line below", "passou para a linha de baixo")) {
                cell(nil)
                FigureArrow(symbol: "arrow.turn.right.down")
                cell("o", here: true).offset(y: 8 * scale.figureScale)
            }
            row(-1, lang.t("the text is over: it stays", "o texto acabou: fica parado")) {
                cell("i")
                FigureArrow(symbol: "nosign").opacity(0)
                cell(nil, here: true)
            }
        }
    }

    private func row(_ code: Int, _ note: String, @ViewBuilder drawing: () -> some View) -> some View {
        HStack(spacing: 12) {
            ReturnCode(code: code, size: 26)
            HStack(spacing: 5) { drawing() }
                .frame(width: 72 * scale.figureScale, alignment: .leading)
                .accessibilityHidden(true)
            FigureNote(note, color: Theme.text)
            Spacer(minLength: 0)
        }
    }

    private func cell(_ char: Character?, here: Bool = false) -> some View {
        LetterCell(char: char, width: (22 * scale.figureScale).rounded())
            .overlay {
                if here { RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).strokeBorder(FigureInk.verb, lineWidth: 2) }
            }
    }
}

/// As letras na cor da classe, e as paradas do movimento que o aluno aperta.
struct WordStopsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureStep) private var photographed

    nonisolated static let lines = ["foo.bar = \"olá\"", "", "  fim"]
    private static let script = Array(repeating: "w", count: 8) + ["ge", "ge", "ge", "W"]

    private struct Run: Equatable {
        var at = TextPos(0, 0)
        var stops = [TextPos(0, 0)]
        var walk: WordWalk?
        var big = false

        mutating func press(_ key: String) {
            if key != walk?.key { stops = [at] }
            let walk = WordWalk(key, in: WordStopsFigure.lines, from: at)
            self.walk = walk
            big = WordWalk.bigKeys.contains(key)
            at = walk.to
            stops.append(at)
        }

        mutating func place(_ target: TextPos) {
            at = target
            stops = [target]
            walk = nil
        }
    }

    @State private var played = Run()

    private var run: Run {
        guard let photographed else { return played }
        var run = Run()
        Self.script.prefix(photographed).forEach { run.press($0) }
        return run
    }

    var body: some View {
        let run = run
        VStack(spacing: 14) {
            FittingCells(widths: [30, 25, 19]) { width in
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Self.lines.indices, id: \.self) { row in line(row, run, width: width) }
                }
                .fixedSize()
            }
            InkLegend(items: legend(big: run.big))
            FlowLayout(spacing: 16) {
                keys(WordWalk.keys, run)
                keys(WordWalk.bigKeys, run)
            }
            FigureNote(told(run), color: Theme.text, reserving: [longest, idle], lines: .center).frame(maxWidth: 560)
            HStack(spacing: 8) {
                Button { played.place(TextPos(0, 0)) } label: { Label(lang.t("To the start", "Para o começo"), systemImage: "backward.end.fill") }
                Button { played.place(TextPos(2, 4)) } label: { Label(lang.t("To the end", "Para o fim"), systemImage: "forward.end.fill") }
            }
            .controlSize(.small)
        }
        .motionSafeAnimation(.easeOut(duration: 0.2), value: run)
    }

    private static func tint(_ kind: CharClass, big: Bool) -> Color {
        switch kind {
        case .blank: Theme.tertiary
        case .word: FigureInk.motion
        case .punctuation: big ? FigureInk.motion : FigureInk.count
        }
    }

    private func legend(big: Bool) -> [(Color, String)] {
        let blank = (Self.tint(.blank, big: big), lang.t("blank", "branco"))
        if big { return [(Self.tint(.punctuation, big: true), lang.t("everything else", "todo o resto")), blank] }
        return [(Self.tint(.word, big: false), lang.t("letter, digit or _", "letra, dígito ou _")),
                (Self.tint(.punctuation, big: false), lang.t("punctuation", "pontuação")), blank]
    }

    private func keys(_ keys: [String], _ run: Run) -> some View {
        HStack(spacing: 5) {
            ForEach(keys, id: \.self) { key in
                KeyChoice(key: key, tint: key == run.walk?.key ? FigureInk.verb : nil) { played.press(key) }
            }
        }
    }

    private func line(_ row: Int, _ run: Run, width: CGFloat) -> some View {
        let chars = Array(Self.lines[row])
        return HStack(spacing: 1) {
            ForEach(0..<max(chars.count, 1), id: \.self) { col in
                let place = TextPos(row, col)
                let char = col < chars.count ? chars[col] : nil
                VStack(spacing: 3) {
                    Button { played.place(place) } label: {
                        LetterCell(char: char, tint: Self.tint(CharClass(char, big: run.big), big: run.big), cursor: place == run.at ? .solid : .none, width: width)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(lang.t("line \(row), column \(col)", "linha \(row), coluna \(col)") + (char.map { ": \($0)" } ?? ""))
                    .accessibilityAddTraits(place == run.at ? .isSelected : [])
                    // A parada fica marcada embaixo da letra.
                    Capsule().fill(run.stops.contains(place) ? FigureInk.verb : .clear).frame(width: width * 0.6, height: 3)
                }
            }
        }
    }

    private var longest: String {
        lang.t("`ge` walked 3 characters of the same class and 2 blanks, and stopped at the empty line, line 1, column 0.",
               "O `ge` andou 3 caracteres da mesma classe e 2 brancos, e parou na linha vazia, linha 1, coluna 0.")
    }

    private var idle: String { lang.t("Press a motion, or click a letter to put the cursor there.", "Aperte um movimento, ou clique numa letra para pôr o cursor nela.") }

    private func told(_ run: Run) -> String {
        guard let walk = run.walk else { return idle }
        guard walk.ok else {
            return lang.t("`\(walk.key)` had nowhere to go: the editor beeps.", "O `\(walk.key)` não tinha para onde ir: o editor apita.")
        }
        let same = walk.trail.count { $0.phase == .run }, blanks = walk.trail.count { $0.phase == .blanks }
        let steps = lang.t("walked \(same == 1 ? "1 character" : "\(same) characters") of the same class and \(blanks == 1 ? "1 blank" : "\(blanks) blanks")",
                           "andou \(same == 1 ? "1 caractere" : "\(same) caracteres") da mesma classe e \(blanks == 1 ? "1 branco" : "\(blanks) brancos")")
        let line = Array(Self.lines[walk.to.row])
        let stop = line.isEmpty ? lang.t("at the empty line", "na linha vazia") : lang.t("at `\(line[walk.to.col])`", "em `\(line[walk.to.col])`")
        return lang.t("`\(walk.key)` \(steps), and stopped \(stop), line \(walk.to.row), column \(walk.to.col).",
                      "O `\(walk.key)` \(steps), e parou \(stop), linha \(walk.to.row), coluna \(walk.to.col).")
    }
}

/// O `%` contando parênteses: quantos estão abertos, em degraus embaixo da linha.
struct BracketDepthFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var line = BracketWalk.nested
    @State private var start = 1

    var body: some View {
        let walk = BracketWalk(line, from: start)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Line", "Linha"), selection: Binding(get: { line }, set: { line = $0; start = 1 }),
                         options: [(BracketWalk.nested, BracketWalk.nested), (BracketWalk.quoted, BracketWalk.quoted)])
            FigureSteps(notes: walk.steps.indices.map { note(walk, $0) }, pace: .milliseconds(700)) { step in
                BracketStairs(walk: walk, step: step) { start = $0 }
            }
            .id("\(line)\(start)")
        }
    }

    private func note(_ walk: BracketWalk, _ index: Int) -> String {
        let step = walk.steps[index], char = walk.line[step.col]
        if index == 0 {
            return walk.forward
                ? lang.t("The cursor is on a `(`: walk forward with the count at 1.", "O cursor está num `(`: anda para a frente com a conta em 1.")
                : lang.t("The cursor is on a `)`: walk backward with the count at 1.", "O cursor está num `)`: anda para trás com a conta em 1.")
        }
        if index == walk.steps.count - 1 { return ending(walk, open: step.open) }
        guard char == "(" || char == ")" else {
            return char == " "
                ? lang.t("A blank is not a bracket: the count stays at \(step.open).", "Um branco não é parêntese: a conta fica em \(step.open).")
                : lang.t("`\(char)` is not a bracket: the count stays at \(step.open).", "`\(char)` não é parêntese: a conta fica em \(step.open).")
        }
        return char == walk.line[walk.start]
            ? lang.t("Another `\(char)`: the count goes up to \(step.open).", "Outro `\(char)`: a conta sobe para \(step.open).")
            : lang.t("A `\(char)`: the count goes down to \(step.open).", "Um `\(char)`: a conta desce para \(step.open).")
    }

    private func ending(_ walk: BracketWalk, open: Int) -> String {
        let vim = BracketWalk.vimPairInQuoted[walk.start] ?? 0
        guard let pair = walk.pair else {
            return lang.t("The line is over and the count is still \(open): `%` fails. Vim ignores the quoted one and goes to column \(vim).",
                          "A linha acabou e a conta ainda está em \(open): o `%` falha. O Vim ignora o das aspas e vai até a coluna \(vim).")
        }
        let found = lang.t("The count is back to zero at column \(pair): this is the pair.", "A conta voltou a zero na coluna \(pair): este é o par.")
        guard line == BracketWalk.quoted else { return found }
        return found + " " + (walk.forward
            ? lang.t("It is inside the quotes, though. Vim knows about quotes and goes to column \(vim).", "Só que ele está dentro das aspas. O Vim sabe das aspas e vai até a coluna \(vim).")
            : lang.t("Vim does not pair a quoted `)` with one outside.", "O Vim não casa um `)` de dentro das aspas com um de fora."))
    }
}

private struct BracketStairs: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let walk: BracketWalk
    let step: Int
    let pick: (Int) -> Void

    var body: some View {
        let seen = Dictionary(uniqueKeysWithValues: walk.steps.prefix(step + 1).map { ($0.col, $0.open) })
        FittingCells(widths: [38, 30, 25]) { width in
            HStack(alignment: .top, spacing: 2) {
                ForEach(walk.line.indices, id: \.self) { col in
                    VStack(spacing: 4) {
                        letter(col, seen: seen[col] != nil, width: width)
                        stairs(seen[col], width: width)
                    }
                }
            }
            .fixedSize()
        }
        .accessibilityElement(children: .contain)
    }

    private func letter(_ col: Int, seen: Bool, width: CGFloat) -> some View {
        let bracket = walk.line[col] == "(" || walk.line[col] == ")"
        return Button { pick(col) } label: {
            LetterCell(char: walk.line[col], tint: seen ? FigureInk.motion : nil,
                       cursor: col == walk.steps[step].col ? .solid : col == walk.start ? .hollow : .none, width: width)
        }
        .buttonStyle(.plain)
        .allowsHitTesting(bracket)
        .accessibilityLabel(lang.t("Start at the bracket in column \(col)", "Partir do parêntese da coluna \(col)"))
        .accessibilityHidden(!bracket)
    }

    private func stairs(_ open: Int?, width: CGFloat) -> some View {
        VStack(spacing: 3) {
            ForEach(0..<2, id: \.self) { level in
                RoundedRectangle(cornerRadius: 3).fill(FigureInk.count.opacity(level < (open ?? 0) ? 0.55 : 0))
                    .frame(width: width, height: 16 * scale.figureScale)
            }
            Text(open.map(String.init) ?? " ")
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                .foregroundStyle(open == 0 ? Theme.pass : FigureInk.count)
        }
        .accessibilityHidden(true)
    }
}

/// O que cada objeto de texto acha a partir de qualquer letra, e o que o operador faz com ele.
struct TextObjectLabFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var line = ObjectSketch.samples[0]
    @State private var cursor = 12
    @State private var object = "aw"
    @State private var op = "d"

    var body: some View {
        let sketch = ObjectSketch(object, in: line, cursor: cursor)
        VStack(spacing: 14) {
            FlowLayout(spacing: 16) {
                HStack(spacing: 5) {
                    ForEach(["d", "c", "y"], id: \.self) { key in KeyChoice(key: key, tint: key == op ? FigureInk.verb : nil) { op = key } }
                }
                HStack(spacing: 5) {
                    ForEach(ObjectSketch.keys, id: \.self) { key in KeyChoice(key: key, tint: key == object ? FigureInk.object : nil) { object = key } }
                }
            }
            FittingCells(widths: [28, 22, 14]) { letters(sketch, width: $0) }
            FigureNote(told(sketch), color: Theme.text, reserving: [longest], lines: .center).frame(maxWidth: 560)
            VStack(spacing: 8) {
                EditorSnippet(lines: [String(sketch.line(after: op))], cursor: TextPos(0, sketch.landing(after: op)), inserting: op == "c" && sketch.range != nil)
                RegisterChip(text: sketch.range.map { String(sketch.line[$0]) } ?? lang.t("as it was", "como estava"))
            }
            .frame(maxWidth: 340 * scale.figureScale)
            FigurePicker(label: lang.t("Line", "Linha"), selection: Binding(get: { line }, set: { line = $0; cursor = 0 }), options: ObjectSketch.samples.map { ($0, $0) })
        }
        .motionSafeAnimation(.easeOut(duration: 0.2), value: [line, object, op, "\(cursor)"])
    }

    private func letters(_ sketch: ObjectSketch, width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 1) {
                ForEach(sketch.line.indices, id: \.self) { col in
                    Button { cursor = col } label: {
                        LetterCell(char: sketch.line[col], tint: sketch.range?.contains(col) == true ? FigureInk.object : nil, cursor: col == cursor ? .solid : .none, width: width)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(lang.t("column \(col)", "coluna \(col)") + ": \(sketch.line[col])")
                    .accessibilityAddTraits(col == cursor ? .isSelected : [])
                }
            }
            // A régua do trecho, embaixo das letras dele.
            Capsule().fill(FigureInk.object)
                .frame(width: max(CGFloat(sketch.range?.count ?? 0) * (width + 1) - 1, 0), height: 3)
                .offset(x: CGFloat(sketch.range?.lowerBound ?? cursor) * (width + 1))
                .accessibilityHidden(true)
        }
        .fixedSize()
    }

    private var longest: String {
        lang.t("From 11 to 16. The cursor is before the quotes, and the first pair ahead counts. With the blanks before, as there are none after.",
               "De 11 a 16. O cursor está antes das aspas, e vale o primeiro par adiante. Com os brancos de antes, já que não há depois.")
    }

    private func told(_ sketch: ObjectSketch) -> String {
        guard let range = sketch.range else {
            return switch object.last {
            case "\"": lang.t("No object: there is no pair of quotes from here on, and the editor beeps.", "Não há objeto: daqui em diante não existe um par de aspas, e o editor apita.")
            case "(": lang.t("No object: no bracket is open here, and none opens ahead.", "Não há objeto: nenhum parêntese está aberto aqui, e nenhum abre adiante.")
            default: lang.t("No object: after these blanks there is no word.", "Não há objeto: depois destes brancos não vem palavra.")
            }
        }
        return lang.t("From \(range.lowerBound) to \(range.upperBound). ", "De \(range.lowerBound) a \(range.upperBound). ") + reason(sketch, range)
    }

    private func reason(_ sketch: ObjectSketch, _ range: Range<Int>) -> String {
        let blank = { (col: Int) in CharClass(sketch.line[col], big: false) == .blank }
        // O cursor em cima da própria aspa ou do próprio parêntese não está fora.
        let outside = cursor < range.lowerBound && sketch.line[cursor] != object.last
        switch object {
        case "iw": return blank(cursor)
            ? lang.t("The blanks around the cursor are an object too.", "Os brancos em volta do cursor também são um objeto.")
            : lang.t("The characters around the cursor with the same class as its own.", "Os caracteres em volta do cursor da mesma classe que o dele.")
        case "aw":
            if blank(cursor) { return lang.t("From a blank, it takes the blanks and the word after them.", "A partir de um branco, leva os brancos e a palavra depois deles.") }
            if blank(range.upperBound - 1) { return lang.t("The word and the blanks after it.", "A palavra e os brancos depois dela.") }
            return blank(range.lowerBound)
                ? lang.t("There is no blank after the word, so it takes the ones before it.", "Não há branco depois da palavra, então leva os de antes dela.")
                : lang.t("There is no blank on either side: only the word.", "Não há branco de nenhum lado: só a palavra.")
        case "i\"", "a\"":
            let place = outside
                ? lang.t("The cursor is before the quotes, and the first pair ahead counts.", "O cursor está antes das aspas, e vale o primeiro par adiante.")
                : lang.t("The quote before the cursor and the next one.", "A aspa de antes do cursor e a seguinte.")
            guard object == "a\"" else { return place }
            if blank(range.upperBound - 1) { return place + " " + lang.t("With the blanks after.", "Com os brancos de depois.") }
            return blank(range.lowerBound) ? place + " " + lang.t("With the blanks before, as there are none after.", "Com os brancos de antes, já que não há depois.") : place
        default:
            return outside
                ? lang.t("No bracket is open at the cursor: the next one that opens counts.", "Nenhum parêntese está aberto no cursor: vale o próximo que abre.")
                : lang.t("The brackets that are open at the cursor.", "Os parênteses que estão abertos no cursor.")
        }
    }
}
