import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// As contas dos projetos: uma expressão, uma transferência e uma divisão de trabalho.
enum ProjectFigures: String, FigureGroup {
    case expression = "expression-eval"
    case transfer = "atomic-transfer"
    case chunks = "chunks-to-threads"

    var body: some View {
        switch self {
        case .expression: ExpressionFigure()
        case .transfer: TransferFigure()
        case .chunks: ChunksFigure()
        }
    }
}

// MARK: Uma função para cada nível de precedência

/// A avaliação de uma expressão por três funções que se chamam, passo a passo.
nonisolated struct Evaluation: Sendable {
    enum Sample: String, CaseIterable, Sendable {
        case minus
        /// A mesma, com `expressao` chamando a si mesma para o resto.
        case minusFromTheRight
        case times, parentheses

        var text: String {
            switch self {
            case .minus, .minusFromTheRight: "10 - 3 - 2"
            case .times: "2 + 3 * 4"
            case .parentheses: "( 2 + 3 ) * 4.5"
            }
        }

        var tokens: [String] { text.split(separator: " ").map(String.init) }
    }

    enum Level: Sendable { case expression, term, factor }

    struct Frame: Sendable {
        let level: Level
        var holds = ""
    }

    struct Step: Sendable {
        /// Quantas peças já foram lidas.
        let read: Int
        /// Os nós que já estão na árvore, pelo índice da peça.
        let nodes: Set<Int>
        let edges: [Edge]
        let values: [Int: String]
        let frames: [Frame]
        /// O nó que este passo pôs ou calculou.
        let lit: Int?
        let note: String
    }

    struct Edge: Hashable, Sendable {
        let parent: Int
        let child: Int
    }

    let tokens: [String]
    let steps: [Step]
    /// A altura de cada nó na árvore pronta: a raiz é 0.
    let depth: [Int: Int]
    let result: String

    static func name(_ level: Level, _ lang: AppLanguage) -> String {
        switch level {
        case .expression: lang.t("expression", "expressao")
        case .term: lang.t("term", "termo")
        case .factor: lang.t("factor", "fator")
        }
    }

    init(_ sample: Sample, _ lang: AppLanguage) {
        var walk = Walk(tokens: sample.tokens, fromTheRight: sample == .minusFromTheRight, lang: lang)
        walk.add(lit: nil, lang.t("`\(Self.name(.expression, lang))` was called with the whole text ahead of it.", "`\(Self.name(.expression, lang))` foi chamada com o texto inteiro pela frente."))
        let root = walk.expression()
        walk.frames[0].holds = Walk.text(root.value)
        walk.add(lit: root.node, lang.t("There is nothing left to read. `\(Self.name(.expression, lang))` returns \(Walk.text(root.value)).", "Não há mais nada para ler. `\(Self.name(.expression, lang))` devolve \(Walk.text(root.value))."))
        tokens = sample.tokens
        steps = walk.steps
        result = Walk.text(root.value)
        var depth: [Int: Int] = [root.node: 0]
        var pending = [root.node]
        while let node = pending.popLast() {
            for edge in walk.edges where edge.parent == node {
                depth[edge.child] = depth[node]! + 1
                pending.append(edge.child)
            }
        }
        self.depth = depth
    }

    /// O avaliador de verdade, que anota cada passo.
    private struct Walk {
        let tokens: [String]
        let fromTheRight: Bool
        let lang: AppLanguage
        var position = 0
        var nodes: Set<Int> = []
        var edges: [Edge] = []
        var values: [Int: String] = [:]
        var frames: [Frame] = [Frame(level: .expression)]
        var steps: [Step] = []

        typealias Part = (node: Int, value: Double)

        static func text(_ value: Double) -> String { value == value.rounded() ? "\(Int(value))" : "\(value)" }

        private func name(_ level: Level) -> String { "`\(Evaluation.name(level, lang))`" }

        mutating func add(lit: Int?, _ note: String) {
            steps.append(Step(read: position, nodes: nodes, edges: edges, values: values, frames: frames, lit: lit, note: note))
        }

        private mutating func call<T>(_ level: Level, _ body: (inout Walk) -> T) -> T {
            frames.append(Frame(level: level))
            defer { frames.removeLast() }
            return body(&self)
        }

        /// O primeiro quadro, o de `expressao`, já está na pilha quando ela começa.
        mutating func expression() -> Part {
            let part = operators(["+", "-"], level: .expression) { walk in
                walk.fromTheRight ? walk.call(.expression) { $0.expression() } : walk.call(.term) { $0.term() }
            }
            return part
        }

        private mutating func term() -> Part {
            operators(["*", "/"], level: .term) { walk in walk.call(.factor) { $0.factor() } }
        }

        private mutating func operators(_ accepted: Set<String>, level: Level, next: (inout Walk) -> Part) -> Part {
            var left = level == .expression ? call(.term) { $0.term() } : next(&self)
            while position < tokens.count, accepted.contains(tokens[position]) {
                let symbol = tokens[position], node = position, below: Level = level == .term ? .factor : fromTheRight ? .expression : .term
                position += 1
                nodes.insert(node)
                frames[frames.count - 1].holds = "\(Self.text(left.value)) \(symbol) ?"
                add(lit: node, below == .expression
                    ? lang.t("\(name(level)) takes the `\(symbol)`, keeps \(Self.text(left.value)) and calls **itself** for everything that is left.", "\(name(level)) pega o `\(symbol)`, guarda \(Self.text(left.value)) e chama **a si mesma** para tudo o que resta.")
                    : lang.t("The `\(symbol)` belongs to \(name(level)). It keeps \(Self.text(left.value)) and asks \(name(below)) for the other side.", "O `\(symbol)` é de \(name(level)). Ela guarda \(Self.text(left.value)) e pede a \(name(below)) o outro lado."))
                let right = next(&self)
                let value = switch symbol {
                case "+": left.value + right.value
                case "-": left.value - right.value
                case "*": left.value * right.value
                default: left.value / right.value
                }
                edges += [Edge(parent: node, child: left.node), Edge(parent: node, child: right.node)]
                values[node] = Self.text(value)
                frames[frames.count - 1].holds = "\(Self.text(left.value)) \(symbol) \(Self.text(right.value)) = \(Self.text(value))"
                let more = position < tokens.count && accepted.contains(tokens[position])
                add(lit: node, lang.t("\(name(level)) has both sides: \(Self.text(left.value)) \(symbol) \(Self.text(right.value)) = \(Self.text(value)).", "\(name(level)) tem os dois lados: \(Self.text(left.value)) \(symbol) \(Self.text(right.value)) = \(Self.text(value)).")
                    + (more ? lang.t(" That is the left side of the next `\(tokens[position])`.", " É o lado esquerdo do próximo `\(tokens[position])`.") : ""))
                left = (node, value)
            }
            return left
        }

        private mutating func factor() -> Part {
            let token = tokens[position]
            position += 1
            guard token == "(" else {
                nodes.insert(position - 1)
                frames[frames.count - 1].holds = token
                add(lit: position - 1, lang.t("\(name(.factor)) reads \(token) and returns it.", "\(name(.factor)) lê \(token) e o devolve."))
                return (position - 1, Double(token)!)
            }
            frames[frames.count - 1].holds = "( ? )"
            add(lit: nil, lang.t("\(name(.factor)) found a parenthesis and calls \(name(.expression)) for what is inside. It all starts over, one level down.", "\(name(.factor)) achou um parêntese e chama \(name(.expression)) para o que está dentro. Tudo recomeça, um nível abaixo."))
            let inside = call(.expression) { $0.expression() }
            position += 1
            frames[frames.count - 1].holds = "( \(Self.text(inside.value)) )"
            add(lit: nil, lang.t("The parenthesis closed. To whoever called \(name(.factor)), all of it is just the number \(Self.text(inside.value)).", "O parêntese fechou. Para quem chamou \(name(.factor)), aquilo tudo é só o número \(Self.text(inside.value))."))
            return inside
        }
    }
}

private struct ExpressionFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var sample = Evaluation.Sample.minus

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Expression", "Expressão"), selection: $sample, options: Evaluation.Sample.allCases.map { sample in
                (sample, sample == .minusFromTheRight ? sample.text + lang.t(", from the right", ", pela direita") : sample.text.replacing("( ", with: "(").replacing(" )", with: ")"))
            })
            SameHeight(sample, among: Evaluation.Sample.allCases) { sample in
                let run = Evaluation(sample, lang)
                FigureSteps(notes: run.steps.map(\.note)) { ExpressionStage(run: run, step: run.steps[$0]) }
            }
        }
    }
}

private struct ExpressionStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    let run: Evaluation
    let step: Evaluation.Step

    private var column: CGFloat { 43 * scale.figureScale }
    private var row: CGFloat { 52 * scale.figureScale }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 34) { drawing; stack }
            VStack(spacing: 14) { drawing; stack }
        }
    }

    private var drawing: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 0) {
                ForEach(Array(run.tokens.enumerated()), id: \.offset) { index, token in
                    let current = index == step.read - 1
                    Mono(token, size: 14, color: current ? accent : index < step.read ? Theme.tertiary : Theme.text, weight: .semibold)
                        .frame(width: column, height: 28 * scale.figureScale)
                        .background { RoundedRectangle(cornerRadius: Theme.chipRadius).fill(current ? accent.opacity(0.16) : .clear) }
                }
            }
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius))
            tree
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(run.tokens.joined(separator: " ") + ". " + step.values.sorted { $0.key < $1.key }.map { "\(run.tokens[$0.key]) = \($0.value)" }.joined(separator: ", "))
    }

    /// Cada nó fica embaixo da sua peça, e a altura é a que ele terá na árvore pronta.
    private var tree: some View {
        let levels = (run.depth.values.max() ?? 0) + 1
        return ZStack(alignment: .topLeading) {
            ForEach(step.edges, id: \.self) { edge in
                Path { path in
                    path.move(to: center(edge.parent))
                    path.addLine(to: center(edge.child))
                }
                .stroke(Theme.tertiary, lineWidth: 1.5)
                .transition(.opacity)
            }
            ForEach(step.nodes.sorted(), id: \.self) { node in
                self.node(node).position(center(node)).transition(.opacity.combined(with: .offset(y: -18)))
            }
        }
        .frame(width: column * CGFloat(run.tokens.count), height: row * CGFloat(levels), alignment: .topLeading)
    }

    private func center(_ node: Int) -> CGPoint {
        CGPoint(x: column * (CGFloat(node) + 0.5), y: row * (CGFloat(run.depth[node] ?? 0) + 0.5))
    }

    private func node(_ index: Int) -> some View {
        let isNumber = Double(run.tokens[index]) != nil, lit = step.lit == index
        let tint = isNumber ? RoleInk.value : RoleInk.exclusive
        return VStack(spacing: 0) {
            Mono(run.tokens[index], size: 13, color: tint, weight: .bold)
            if !isNumber { Mono(step.values[index] ?? "?", size: 11.5, color: step.values[index] == nil ? Theme.tertiary : Theme.text, weight: .semibold).contentTransition(.numericText()) }
        }
        .frame(minWidth: 24 * scale.figureScale)
        .padding(.horizontal, 5)
        .padding(.vertical, 3)
        // Um fundo opaco por baixo, para a aresta não atravessar o texto.
        .background(tint.opacity(lit ? 0.3 : 0.14), in: RoundedRectangle(cornerRadius: Theme.chipRadius))
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.chipRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius).strokeBorder(tint.opacity(lit ? 1 : 0.5), lineWidth: lit ? 2 : 1))
    }

    private var stack: some View {
        let tallest = run.steps.map(\.frames.count).max() ?? 1
        return VStack(alignment: .leading, spacing: 4) {
            LabelText(lang.t("Calls in progress", "Chamadas em andamento"))
            ZStack(alignment: .topLeading) {
                VStack(spacing: 4) { ForEach(0..<tallest, id: \.self) { _ in frame(Evaluation.Frame(level: .expression), depth: 0, top: false) } }.hidden().accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(step.frames.enumerated()), id: \.offset) { index, item in
                        frame(item, depth: index, top: index == step.frames.count - 1).transition(.opacity)
                    }
                }
            }
        }
        .frame(width: 236 * scale.figureScale, alignment: .leading)
    }

    private func frame(_ frame: Evaluation.Frame, depth: Int, top: Bool) -> some View {
        HStack(spacing: 8) {
            Mono(Evaluation.name(frame.level, lang), color: top ? accent : Theme.text, weight: .semibold)
            if !frame.holds.isEmpty { Mono(frame.holds, size: 12, color: Theme.secondary) }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(top ? accent.opacity(0.12) : Theme.fill, in: RoundedRectangle(cornerRadius: Theme.chipRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius).strokeBorder(top ? accent.opacity(0.6) : Theme.hairline))
        .padding(.leading, CGFloat(depth) * 11 * scale.figureScale)
    }
}

// MARK: Uma transferência inteira ou nenhuma

/// R$ 30 da conta da Ana para outra, em centavos, conferindo o destino antes ou não.
nonisolated struct Transfer: Sendable {
    enum Mark: Sendable { case passed, failed, changed }

    struct Step: Sendable {
        let line: Int?
        let mark: Mark?
        let balances: [Int]
        let note: String
        var total: Int { balances.reduce(0, +) }
    }

    static let opening = [10_000, 2_500]
    static let amount = 3_000
    static let names = ["Ana", "Bia"]

    let steps: [Step]
    /// As linhas do programa, na ordem em que rodam.
    let lines: [String]

    init(checksTarget: Bool, targetExists: Bool, _ lang: AppLanguage) {
        let target = targetExists ? "Bia" : "Caio", after = Self.opening[0] - Self.amount
        lines = [lang.t("Ana has 3000?", "Ana tem 3000?")] + (checksTarget ? [lang.t("does \(target) exist?", "\(target) existe?")] : [])
            + [lang.t("take 3000 from Ana", "tira 3000 de Ana"), lang.t("add 3000 to \(target)", "põe 3000 em \(target)")]
        var steps = [
            Step(line: nil, mark: nil, balances: Self.opening, note: lang.t("Ana wants to send 3000 cents to \(target). The bank holds 12500.", "Ana quer mandar 3000 centavos para \(target). O banco guarda 12500.")),
            Step(line: 0, mark: .passed, balances: Self.opening, note: lang.t("Ana's account exists and has 10000. The money can leave.", "A conta de Ana existe e tem 10000. O dinheiro pode sair.")),
        ]
        if checksTarget {
            steps.append(Step(line: 1, mark: targetExists ? .passed : .failed, balances: Self.opening, note: targetExists
                ? lang.t("Bia's account exists too. From here on nothing can go wrong.", "A conta de Bia também existe. Daqui em diante nada pode dar errado.")
                : lang.t("Caio has no account. The transfer returns an error, and no balance was touched.", "Caio não tem conta. A transferência devolve um erro, e nenhum saldo foi tocado.")))
        }
        if targetExists || !checksTarget {
            steps.append(Step(line: lines.count - 2, mark: .changed, balances: [after, Self.opening[1]], note: lang.t("The money left Ana's account. For now, the bank is 3000 short.", "O dinheiro saiu da conta de Ana. Por enquanto, faltam 3000 no banco.")))
            steps.append(targetExists
                ? Step(line: lines.count - 1, mark: .changed, balances: [after, Self.opening[1] + Self.amount], note: lang.t("And it arrived in Bia's. The total is the same as before.", "E chegou à de Bia. O total é o mesmo de antes."))
                : Step(line: lines.count - 1, mark: .failed, balances: [after, Self.opening[1]], note: lang.t("Caio has no account, and now it is too late: the error comes out with 3000 cents gone from the bank.", "Caio não tem conta, e agora é tarde: o erro sai com 3000 centavos sumidos do banco.")))
        }
        self.steps = steps
    }
}

private struct TransferFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var checks = false
    @State private var exists = false

    var body: some View {
        VStack(spacing: 12) {
            FlowLayout(spacing: 10) {
                FigurePicker(label: lang.t("Target", "Destino"), selection: $exists, options: [(true, lang.t("to Bia", "para Bia")), (false, lang.t("to Caio, who has no account", "para Caio, que não tem conta"))])
                FigurePicker(label: lang.t("Check", "Conferência"), selection: $checks, options: [(false, lang.t("without checking", "sem conferir")), (true, lang.t("checking first", "conferindo antes"))])
            }
            SameHeight([checks, exists], among: [[false, false], [false, true], [true, false], [true, true]]) { option in
                let run = Transfer(checksTarget: option[0], targetExists: option[1], lang)
                FigureSteps(notes: run.steps.map(\.note)) { TransferStage(run: run, reached: $0) }
            }
        }
    }
}

private struct TransferStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let run: Transfer
    let reached: Int

    var body: some View {
        let step = run.steps[reached], s = scale.figureScale, short = step.total != Transfer.opening.reduce(0, +)
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(run.lines.enumerated()), id: \.offset) { index, line in row(index, line) }
                // Quatro linhas sempre, para a conferência não mudar a altura da figura.
                if run.lines.count == 3 { row(-1, " ").hidden().accessibilityHidden(true) }
            }
            HStack(spacing: 12) {
                ForEach(0..<2, id: \.self) { account in
                    NamedBox(Transfer.names[account], tint: RoleInk.shared) { amount(step.balances[account], color: Theme.text) }
                }
                NamedBox(lang.t("bank total", "total do banco"), tint: short ? Theme.fail : Theme.pass) { amount(step.total, color: short ? Theme.fail : Theme.pass) }
            }
            .frame(minWidth: 300 * s)
        }
    }

    private func amount(_ cents: Int, color: Color) -> some View {
        Mono("\(cents)", size: 17, color: color, weight: .bold).contentTransition(.numericText())
            .frame(minWidth: 62 * scale.figureScale, alignment: .leading)
    }

    private func row(_ index: Int, _ line: String) -> some View {
        let mark = run.steps[...reached].last { $0.line == index }?.mark, now = run.steps[reached].line == index
        let (icon, tint, spoken) = switch mark {
        case .passed: ("checkmark.circle.fill", Theme.pass, lang.t("passes", "passa"))
        case .failed: ("xmark.circle.fill", Theme.fail, lang.t("stops here", "para aqui"))
        case .changed: ("arrow.right.circle.fill", RoleInk.value, lang.t("moves the money", "move o dinheiro"))
        case nil: ("circle.dashed", Theme.tertiary, lang.t("not reached", "não chegou aqui"))
        }
        return HStack(spacing: 8) {
            Image(systemName: icon).font(Theme.scaled(12, scale: scale, maxFactor: 1.4)).foregroundStyle(tint).accessibilityLabel(spoken)
            Caption(line, size: 12.5, color: mark == nil ? Theme.secondary : Theme.text, weight: now ? .semibold : .regular)
            Spacer(minLength: 0)
        }
        .frame(width: 220 * scale.figureScale)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(tint.opacity(now ? 0.12 : 0), in: RoundedRectangle(cornerRadius: Theme.chipRadius))
        .accessibilityElement(children: .combine)
    }
}

// MARK: Lotes e threads

/// Os lotes que `chunks` faz quando o tamanho é o teto de arquivos por thread.
nonisolated struct Batches: Sendable {
    let files: Int
    let threads: Int
    var size: Int { (files + threads - 1) / threads }
    var batches: [ClosedRange<Int>] {
        stride(from: 1, through: files, by: size).map { $0...min($0 + size - 1, files) }
    }
}

private struct ChunksFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    private static let mostThreads = 6
    @State private var files = 5
    @State private var threads = 4

    var body: some View {
        let plan = Batches(files: files, threads: threads)
        VStack(spacing: 14) {
            FlowLayout(spacing: 20) {
                stepper(lang.t("files", "arquivos"), $files, upTo: 8)
                stepper(lang.t("threads asked for", "threads pedidas"), $threads, upTo: Self.mostThreads)
            }
            VStack(alignment: .leading, spacing: 5) {
                ForEach(0..<Self.mostThreads, id: \.self) { index in
                    if index < threads { row(index, index < plan.batches.count ? plan.batches[index] : nil) } else { row(index, nil).hidden().accessibilityHidden(true) }
                }
            }
            FigureNote(note(plan), reserving: [note(Batches(files: 5, threads: 4)), note(Batches(files: 8, threads: 4)), note(Batches(files: 3, threads: 6))], lines: .center).frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.3), value: [files, threads])
    }

    private func stepper(_ name: String, _ value: Binding<Int>, upTo most: Int) -> some View {
        Stepper(value: value, in: 1...most) {
            HStack(spacing: 6) {
                Caption(name, size: 12.5)
                Mono("\(value.wrappedValue)", size: 14, color: RoleInk.value, weight: .bold).contentTransition(.numericText())
            }
        }
        .fixedSize()
        .accessibilityLabel(name)
        .accessibilityValue("\(value.wrappedValue)")
    }

    private func row(_ index: Int, _ batch: ClosedRange<Int>?) -> some View {
        let s = scale.figureScale, shape = RoundedRectangle(cornerRadius: Theme.chipRadius)
        return HStack(spacing: 8) {
            Mono("t\(index + 1)", color: batch == nil ? Theme.tertiary : RoleInk.shared, weight: .semibold).frame(width: 22 * s, alignment: .leading)
            HStack(spacing: 4) {
                if let batch {
                    ForEach(Array(batch), id: \.self) { FieldChip("\($0)", tint: RoleInk.value, lit: true, width: 22) }
                } else {
                    Caption(lang.t("no batch: never created", "sem lote: nem é criada"), color: Theme.secondary)
                }
            }
            .frame(width: 236 * s, height: 22 * s, alignment: .leading)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
        .background(batch == nil ? .clear : RoleInk.shared.opacity(0.08), in: shape)
        .overlay(shape.strokeBorder(batch == nil ? Theme.hairline : RoleInk.shared.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: batch == nil ? [4, 3] : [])))
        .accessibilityElement(children: .combine)
    }

    private func note(_ plan: Batches) -> String {
        let (files, threads, size, used) = (plan.files, plan.threads, plan.size, plan.batches.count)
        let sum = lang.t("\(files) ÷ \(threads), rounded up, is \(size) per batch.", "\(files) ÷ \(threads), arredondado para cima, dá \(size) por lote.")
        return sum + " " + (used == threads
            ? lang.t(used == 1 ? "That makes 1 batch, for the only thread." : "That makes \(used) batches, one for each thread.", used == 1 ? "Sai 1 lote, para a única thread." : "Saem \(used) lotes, um para cada thread.")
            : lang.t("That makes only \(used), and \(threads - used) of the threads you asked for would have nothing to do.",
                     "\(used == 1 ? "Sai" : "Saem") só \(used), e \(threads - used) das threads pedidas não \(threads - used == 1 ? "teria" : "teriam") o que fazer."))
    }
}
