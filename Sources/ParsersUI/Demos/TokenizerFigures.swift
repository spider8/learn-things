import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// The color of each token class in the tokenizer figures.
func tokenColor(_ type: String) -> Color {
    switch type {
    case "num": TokenPalette.number
    case "kw": TokenPalette.keyword
    case "ident": TokenPalette.identifier
    case "str", "text", "begin", "end": TokenPalette.string
    default: TokenPalette.op
    }
}

/// How a character appears in a slot: the newline and the tab get a symbol.
func visible(_ char: Character) -> String {
    switch char {
    case "\n", "\r\n": "↵"
    case "\t": "⇥"
    default: String(char)
    }
}

/// A code snippet inside a message.
func quoted(_ text: String) -> String {
    text == " " ? "<code>␣</code>" : "<code>\(text.replacing("&", with: "&amp;").replacing("<", with: "&lt;"))</code>"
}

/// The text in numbered slots, with the reading position marked above.
struct CharTape: View {
    enum Look: Equatable { case plain, dim, filled(Color), open(Color) }

    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    let cells: TextCells
    /// Where the reading is, in slots.
    var head: Int?
    var spoken: String
    let look: (Int) -> Look

    static let side: CGFloat = 32, margin: CGFloat = 26

    var body: some View {
        // Text that doesn't fit continues on the line below, so the reading position never goes out of view.
        let perRow = max(6, Int((room / 0.85 - Self.margin * 2) / Self.side))
        let top: CGFloat = head == nil ? 2 : 30, row = top + Self.side + 20
        let across = min(max(cells.chars.count, 1), perRow), rows = (max(cells.chars.count, 1) - 1) / perRow + 1
        let size = CGSize(width: Self.margin * 2 + Self.side * CGFloat(across), height: row * CGFloat(rows))
        FitDiagram(natural: size, readable: 0.84, upTo: scale * 1.2) { zoom in
            ZStack(alignment: .topLeading) {
                ForEach(cells.chars.indices, id: \.self) { i in
                    cell(i, zoom).position(
                        x: (Self.margin + Self.side * (CGFloat(i % perRow) + 0.5)) * zoom,
                        y: (row * CGFloat(i / perRow) + top + Self.side / 2 + 8) * zoom
                    )
                }
                if let head {
                    // At the end of the text the reading position sits after the last slot, on the same line.
                    let line = min(head / perRow, rows - 1)
                    VStack(spacing: 1 * zoom) {
                        Text(app.t("reading", "leitura"))
                        Image(systemName: "arrowtriangle.down.fill").font(.system(size: 9 * zoom))
                    }
                    .font(.system(size: 12 * zoom, weight: .semibold))
                    .foregroundStyle(Theme.link)
                    .fixedSize()
                    .position(x: (Self.margin + Self.side * CGFloat(head - line * perRow)) * zoom, y: (row * CGFloat(line) + 14) * zoom)
                }
            }
            .frame(width: size.width * zoom, height: size.height * zoom, alignment: .topLeading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private func cell(_ i: Int, _ zoom: CGFloat) -> some View {
        let (color, fill, dash): (Color, Double, Bool) = switch look(i) {
        case .plain, .dim: (Theme.edge, 0, false)
        case .filled(let color): (color, 0.24, false)
        case .open(let color): (color, 0.12, true)
        }
        return VStack(spacing: 1 * zoom) {
            Text(visible(cells.chars[i]))
                .font(.system(size: 16 * zoom, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.text)
                .frame(width: (Self.side - 3) * zoom, height: (Self.side - 3) * zoom)
                .background(fill == 0 ? Theme.node : color.opacity(fill), in: RoundedRectangle(cornerRadius: 5 * zoom))
                .overlay(RoundedRectangle(cornerRadius: 5 * zoom).strokeBorder(color, style: StrokeStyle(lineWidth: 1.3 * zoom, dash: dash ? [3 * zoom, 2 * zoom] : [])))
            Text("\(cells.offsets[i])").font(.system(size: 11 * zoom, design: .monospaced)).foregroundStyle(Theme.secondary)
        }
        .opacity(look(i) == .dim ? 0.45 : 1)
    }
}

/// The tokens that have already come out.
struct TokenRow: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let cells: TextCells
    let tokens: [CellToken]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PanelLabel("Tokens")
            FlowLayout(spacing: 6) {
                ForEach(tokens, id: \.self) { token in
                    let units = cells.units(token.range)
                    TokenChip(text: cells.text(token.range), caption: "\(token.type) \(units.lowerBound)–\(units.upperBound)", color: tokenColor(token.type))
                        .transition(.scale(scale: 0.7).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 42 * scale, alignment: .topLeading)
        }
        .motionSafeAnimation(.smooth(duration: 0.3), value: tokens)
    }
}

// MARK: - The loop

/// A tokenizer's loop: the first character lights one of the five paths.
struct TokenLoopFigure: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @State private var source = "if x1<=12.5"
    @State private var step = 0

    var body: some View {
        let cells = TextCells(source), steps = TokenLoop.trace(source)
        VStack(alignment: .leading, spacing: 16) {
            DemoInput(text: $source, presets: ["if x1<=12.5", "iffy=1.x", "12ab", "a@b"], label: app.t("Code to tokenize", "Código a separar em tokens"), limit: .characters(16))
                .onChange(of: source) { step = 0 }
            TraceSteps(step: $step, messages: steps.map { message($0, cells) }, kind: { kind(steps[$0]) }) { current in
                let now = steps[current]
                VStack(alignment: .leading, spacing: 16) {
                    CharTape(cells: cells, head: now.head, spoken: app.t("Code \(source), reading at \(cells.offsets[now.head])", "Código \(source), leitura na posição \(cells.offsets[now.head])")) { look($0, now) }
                    paths(now, cells)
                    TokenRow(cells: cells, tokens: now.tokens)
                }
            }
        }
    }

    private func kind(_ step: TokenLoop.Step) -> StepKind {
        switch step.kind {
        case .error: .error
        case .emit, .end: .accept
        default: .other
        }
    }

    private func look(_ i: Int, _ step: TokenLoop.Step) -> CharTape.Look {
        if let token = step.tokens.first(where: { $0.range.contains(i) }) { return .filled(tokenColor(token.type)) }
        if step.kind == .error, i == step.from { return .filled(Theme.fail) }
        return step.kind == .look && i == step.from ? .open(Theme.link) : .plain
    }

    private func title(_ path: TokenLoop.Path) -> (chars: String, does: String) {
        switch path {
        case .space: (app.t("space", "espaço"), app.t("skip it", "pula"))
        case .number: ("0–9", app.t("read the number", "lê o número"))
        case .word: ("a–z A–Z _", app.t("read the word, ask the table", "lê a palavra, consulta a tabela"))
        case .op: ("< = + ( …", app.t("the longest operator", "o operador mais longo"))
        case .none: (app.t("anything else", "qualquer outro"), app.t("error", "erro"))
        }
    }

    /// The character on the left and one path for each kind of start.
    private func paths(_ step: TokenLoop.Step, _ cells: TextCells) -> some View {
        let row: CGFloat = 38, size = CGSize(width: 384, height: row * 5), middle = size.height / 2
        let chosen = step.path, tint = step.kind == .error ? Theme.fail : Theme.link
        return FitDiagram(natural: size, readable: 0.9, upTo: scale * 1.3) { zoom in
            ZStack(alignment: .topLeading) {
                ForEach(TokenLoop.Path.allCases, id: \.self) { path in
                    let y = row * (CGFloat(path.rawValue) + 0.5), lit = path == chosen, text = title(path)
                    TraceArrow(from: CGPoint(x: 52 * zoom, y: middle * zoom), to: CGPoint(x: 92 * zoom, y: y * zoom), head: 6 * zoom)
                        .stroke(lit ? tint : Theme.edge, style: StrokeStyle(lineWidth: (lit ? 2.4 : 1.2) * zoom, lineCap: .round, lineJoin: .round))
                    HStack(spacing: 10 * zoom) {
                        Text(text.chars)
                            .font(.system(size: 12.5 * zoom, weight: .bold, design: .monospaced))
                            .foregroundStyle(lit ? tint : Theme.text)
                            .frame(width: 92 * zoom, alignment: .leading)
                        Text(text.does).font(.system(size: 12.5 * zoom)).foregroundStyle(lit ? Theme.text : Theme.secondary)
                        Spacer(minLength: 0)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 10 * zoom)
                    .frame(width: 288 * zoom, height: (row - 8) * zoom)
                    .background(lit ? tint.opacity(0.16) : Theme.node, in: RoundedRectangle(cornerRadius: 7 * zoom))
                    .overlay(RoundedRectangle(cornerRadius: 7 * zoom).strokeBorder(lit ? tint : Theme.edge, lineWidth: (lit ? 2 : 1) * zoom))
                    .position(x: 238 * zoom, y: y * zoom)
                }
                Text(step.kind == .end ? "∅" : visible(cells.chars[step.from]) == " " ? "␣" : visible(cells.chars[step.from]))
                    .font(.system(size: 20 * zoom, weight: .bold, design: .monospaced))
                    .foregroundStyle(chosen == nil ? Theme.secondary : tint)
                    .frame(width: 44 * zoom, height: 44 * zoom)
                    .background(Theme.node, in: Circle())
                    .overlay(Circle().strokeBorder(chosen == nil ? Theme.edge : tint, lineWidth: 2 * zoom))
                    .position(x: 26 * zoom, y: middle * zoom)
            }
            .frame(width: size.width * zoom, height: size.height * zoom, alignment: .topLeading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(chosen.map { app.t("Path: \(title($0).chars), \(title($0).does)", "Caminho: \(title($0).chars), \(title($0).does)") } ?? app.t("No path: the text is over", "Nenhum caminho: o texto acabou"))
    }

    private func message(_ step: TokenLoop.Step, _ cells: TextCells) -> String {
        let place = cells.offsets[step.from]
        switch step.kind {
        case .end:
            let count = app.language.many(step.tokens.count, "token", "tokens", "token", "tokens")
            return app.t("End of the text: \(count).", "Fim do texto: \(count).")
        case .look:
            return app.t("At position \(place) there is \(quoted(String(cells.chars[step.from]))). It chooses the path.", "Na posição \(place) está \(quoted(String(cells.chars[step.from]))). É ele que escolhe o caminho.")
        case .skip: return app.t("Whitespace separates tokens and isn’t one. The loop starts over.", "Espaço separa tokens e não é um deles. O laço recomeça.")
        case .error: return app.t("No token starts with \(quoted(String(cells.chars[step.from]))): error at position \(place).", "Nenhum token começa com \(quoted(String(cells.chars[step.from]))): erro na posição \(place).")
        case .emit:
            let token = step.tokens.last!, text = quoted(cells.text(token.range))
            switch token.type {
            case "kw": return app.t("The whole word is \(text), and it’s in the table: keyword.", "A palavra inteira é \(text), e ela está na tabela: palavra-chave.")
            case "ident": return app.t("The whole word is \(text), and it isn’t in the table: name.", "A palavra inteira é \(text), e ela não está na tabela: nome.")
            case "num": return app.t("The digits end here: number \(text).", "Os dígitos acabam aqui: número \(text).")
            default: return app.t("The longest operator that fits is \(text).", "O operador mais longo que serve é \(text).")
            }
        }
    }
}

// MARK: - Line and column

/// A multi-line text that can be clicked, the table of line starts and the binary search that finds the line.
struct LineTableFigure: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State private var chosen = 29
    @State private var step = 0

    static let source = "let a = 1;\nif a {\n\n\tb = 2;\n\t// 😀 ok\n}\nc = b;"

    var body: some View {
        let cells = TextCells(Self.source), table = LineTable(Self.source)
        let position = cells.offsets[chosen], probes = table.probes(for: position)
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Text(app.t("position \(position)", "posição \(position)"))
                    .font(.system(size: 14 * scale, weight: .semibold, design: .monospaced))
                    .contentTransition(.numericText())
                ControlGroup {
                    Button { choose(chosen - 1) } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel(app.t("Previous character", "Caractere anterior")).help(app.t("Previous character", "Caractere anterior")).disabled(chosen == 0)
                    Button { choose(chosen + 1) } label: { Image(systemName: "chevron.right") }
                        .accessibilityLabel(app.t("Next character", "Próximo caractere")).help(app.t("Next character", "Próximo caractere")).disabled(chosen == cells.chars.count - 1)
                }
                .fixedSize()
                .controlSize(.demo(scale))
            }
            TraceSteps(step: $step, messages: messages(probes, table, position), kind: { $0 == probes.count ? .accept : .other }) { current in
                let probe = current < probes.count ? probes[current] : nil
                let left = probe.map { Set($0.candidates) } ?? [table.place(of: position).line - 1]
                let layout = room < 560 ? AnyLayout(VStackLayout(alignment: .center, spacing: 14)) : AnyLayout(HStackLayout(alignment: .top, spacing: 24))
                layout {
                    text(cells, left)
                    starts(table, probe, left)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func choose(_ i: Int) {
        chosen = i
        step = 0
    }

    private func messages(_ probes: [LineTable.Probe], _ table: LineTable, _ position: Int) -> [String] {
        let (line, column) = table.place(of: position)
        return probes.map { probe in
            let start = table.starts[probe.middle]
            return probe.startsBefore
                ? app.t("Line \(probe.middle + 1) starts at \(start), and \(start) ≤ \(position): it’s this one or a later one.", "A linha \(probe.middle + 1) começa em \(start), e \(start) ≤ \(position): é ela ou uma depois.")
                : app.t("Line \(probe.middle + 1) starts at \(start), and \(start) > \(position): it’s an earlier one.", "A linha \(probe.middle + 1) começa em \(start), e \(start) > \(position): é uma antes.")
        } + [app.t(
            "One line left: line \(line). The column is \(position) − \(table.starts[line - 1]) + 1 = \(column).",
            "Sobrou uma linha: a \(line). A coluna é \(position) − \(table.starts[line - 1]) + 1 = \(column).")]
    }

    private func text(_ cells: TextCells, _ left: Set<Int>) -> some View {
        let rows = cells.chars.indices.reduce(into: [[Int]]()) { rows, i in
            if i == 0 || cells.chars[i - 1] == "\n" { rows.append([i]) } else { rows[rows.count - 1].append(i) }
        }
        let side: CGFloat = 24, row: CGFloat = 32, size = CGSize(width: 30 + side * 11, height: row * CGFloat(rows.count))
        return FitDiagram(natural: size, readable: 0.9, upTo: scale * 1.2) { zoom in
            VStack(alignment: .leading, spacing: 0) {
                ForEach(rows.indices, id: \.self) { n in
                    HStack(spacing: 0) {
                        Text("\(n + 1)")
                            .font(.system(size: 11 * zoom, design: .monospaced)).foregroundStyle(Theme.secondary)
                            .frame(width: 24 * zoom, alignment: .trailing).padding(.trailing, 6 * zoom)
                        ForEach(rows[n], id: \.self) { i in
                            let on = i == chosen
                            Text(visible(cells.chars[i]))
                                .font(.system(size: 14 * zoom, weight: .semibold, design: .monospaced))
                                .foregroundStyle(on ? Theme.onLink : cells.chars[i].isWhitespace ? Theme.secondary : Theme.text)
                                .frame(width: (side - 2) * zoom, height: (row - 6) * zoom)
                                .background(on ? Theme.link : Theme.node, in: RoundedRectangle(cornerRadius: 4 * zoom))
                                .overlay(RoundedRectangle(cornerRadius: 4 * zoom).strokeBorder(on ? Theme.link : Theme.edge, lineWidth: zoom))
                                .frame(width: side * zoom, height: row * zoom)
                                .contentShape(Rectangle())
                                .onTapGesture { choose(i) }
                        }
                    }
                    .opacity(left.contains(n) ? 1 : 0.4)
                }
            }
            .frame(width: size.width * zoom, height: size.height * zoom, alignment: .topLeading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app.t("Text with \(rows.count) lines", "Texto de \(rows.count) linhas"))
        .accessibilityValue(app.t("character \(visible(cells.chars[chosen])) at position \(cells.offsets[chosen])", "caractere \(visible(cells.chars[chosen])) na posição \(cells.offsets[chosen])"))
        .accessibilityAdjustableAction { choose(min(max(chosen + ($0 == .increment ? 1 : -1), 0), cells.chars.count - 1)) }
    }

    private func starts(_ table: LineTable, _ probe: LineTable.Probe?, _ left: Set<Int>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            PanelLabel(app.t("Where each line starts", "Onde cada linha começa"))
            ForEach(table.starts.indices, id: \.self) { n in
                let asked = n == probe?.middle, answer = probe == nil && left.contains(n), color = asked ? Theme.link : answer ? Theme.pass : Theme.edge
                HStack(spacing: 8 * scale) {
                    Text(app.t("line \(n + 1)", "linha \(n + 1)")).foregroundStyle(Theme.secondary)
                    Spacer(minLength: 0)
                    Text("\(table.starts[n])").fontWeight(.bold).foregroundStyle(asked || answer ? color : Theme.text)
                }
                .font(.system(size: 12 * scale, design: .monospaced))
                .padding(.horizontal, 9 * scale)
                .frame(height: 23 * scale)
                .frame(maxWidth: .infinity)
                .background(asked || answer ? color.opacity(0.16) : Theme.node, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(color, lineWidth: asked || answer ? 2 : 1))
                .opacity(left.contains(n) ? 1 : 0.4)
                .accessibilityElement(children: .combine)
            }
        }
        .fixedSize()
    }
}
