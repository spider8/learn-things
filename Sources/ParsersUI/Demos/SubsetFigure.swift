import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// O autômato de `if|[a-z]+` com vários estados acesos ao mesmo tempo, e o determinístico em que cada conjunto é um
/// estado só: nascendo passo a passo, ou lendo a palavra do aluno.
struct SubsetFigure: View {
    enum Mode { case build, read }

    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.figureStep) private var photographed
    @State var mode = Mode.build
    @State var keywordFirst = true
    @State var word = "if"
    @State private var letter = 0

    var body: some View {
        let built = SubsetConstruction(.keywordOrName(keywordFirst: keywordFirst))
        VStack(alignment: .leading, spacing: 16) {
            FlowLayout(spacing: 14, centered: true) {
                Picker(app.t("What to do", "O que fazer"), selection: $mode) {
                    Text(app.t("Build the machine", "Construir a máquina")).tag(Mode.build)
                    Text(app.t("Read a word", "Ler uma palavra")).tag(Mode.read)
                }
                .pickerStyle(.segmented).labelsHidden().segmentedSize(scale).fixedSize()
                Picker(app.t("Written first", "Escrita primeiro"), selection: $keywordFirst) {
                    Text(app.t("IF written first", "IF escrita primeiro")).tag(true)
                    Text(app.t("ID written first", "ID escrita primeiro")).tag(false)
                }
                .pickerStyle(.segmented).labelsHidden().segmentedSize(scale).fixedSize()
            }
            switch mode {
            case .build:
                DemoSteps(steps(built)) { step in
                    let move = step > 0 && step <= built.steps.count ? built.steps[step - 1] : nil
                    machines(
                        built, known: Array(built.steps.prefix(step)),
                        from: move.map { built.states[$0.from] } ?? [0], to: move.map { built.states[$0.to] } ?? [], letter: move?.letter,
                        states: (move?.from ?? (step == 0 ? 0 : nil), move?.to)
                    )
                }
            case .read:
                reading(built)
            }
        }
    }

    // MARK: Ler uma palavra

    private static func readable(_ typed: String) -> String { String(typed.lowercased().filter { $0.isASCII && $0.isLetter }.prefix(8)) }

    @ViewBuilder
    private func reading(_ built: SubsetConstruction) -> some View {
        let letters = Array(Self.readable(word))
        let path = built.run(letters.map(NondeterministicAutomaton.letterClass))
        let at = min(photographed ?? letter, letters.count)
        DemoInput(text: $word, presets: ["if", "iffy", "in", "x"], label: app.t("Word", "Palavra"), keep: Self.readable)
            .onChange(of: word) { letter = 0 }
        StepperBar(
            index: photographed == nil ? $letter : .constant(at), count: letters.count + 1, message: message(built, letters, path, at),
            kind: at == letters.count && at > 0 ? .accept : .other, reserving: (0...letters.count).map { message(built, letters, path, $0) }
        )
        HStack(spacing: 6) {
            ForEach(Array(letters.enumerated()), id: \.offset) { i, letter in
                SymbolChip(text: String(letter), kind: "id", strong: i == at - 1, size: 16).opacity(i < at ? 1 : 0.4)
            }
        }
        .frame(maxWidth: .infinity)
        let previous = at > 0 ? built.states[path[at - 1]] : []
        machines(
            built, known: built.steps, from: at > 0 ? previous : built.states[0], to: at > 0 ? built.states[path[at]] : [],
            letter: at > 0 ? NondeterministicAutomaton.letterClass(letters[at - 1]) : nil,
            states: (at > 0 ? path[at - 1] : 0, at > 0 ? path[at] : nil)
        )
        .motionSafeAnimation(.smooth(duration: 0.4), value: at)
    }

    private func message(_ built: SubsetConstruction, _ letters: [Character], _ path: [Int], _ at: Int) -> String {
        guard at > 0 else { return app.t("Nothing read yet: both machines are in their first state.", "Nada lido ainda: as duas máquinas estão no primeiro estado.") }
        let states = built.states[path[at]], rule = built.source.rule(of: states)
        let read = app.t(
            "Read <code>\(letters[at - 1])</code>: on one side \(states.count == 1 ? "one state is" : "\(states.count) states are") lit, on the other just \(Self.name(states)).",
            "Leu <code>\(letters[at - 1])</code>: de um lado \(states.count == 1 ? "há 1 estado aceso" : "há \(states.count) estados acesos"), do outro só \(Self.name(states)).")
        guard at == letters.count, let rule else { return read }
        let both = states.filter { built.source.accepting[$0] != nil }.count > 1
        return read + " " + (both
            ? app.t("Two rules finish here, and the one written first wins: <strong>\(rule)</strong>.", "Duas regras terminam aqui, e vence a que foi escrita primeiro: <strong>\(rule)</strong>.")
            : app.t("The word is over: <strong>\(rule)</strong>.", "A palavra acabou: <strong>\(rule)</strong>."))
    }

    // MARK: Construir

    static func name(_ states: Set<Int>) -> String { "{" + states.sorted().map { $0 == 3 ? "L" : "\($0)" }.joined(separator: ", ") + "}" }

    private func label(_ letter: String) -> String { letter == "*" ? app.t("other", "outra") : letter }

    private func steps(_ built: SubsetConstruction) -> [StepText] {
        var texts = [StepText(app.t("Before any letter, only state 0 is lit. The set {0} is the first state of the new machine.", "Antes de qualquer letra, só o estado 0 está aceso. O conjunto {0} é o primeiro estado da máquina nova."))]
        for step in built.steps {
            let from = built.states[step.from], to = built.states[step.to]
            let letter = step.letter == "*" ? app.t("any other letter", "qualquer outra letra") : "<code>\(step.letter)</code>"
            let start = app.t("From \(Self.name(from)), on \(letter), you get to \(Self.name(to)). ", "De \(Self.name(from)), com \(letter), chega-se a \(Self.name(to)). ")
            texts.append(StepText(start + (step.creates
                ? app.t("A set not seen before: one more state.", "Um conjunto que ainda não tinha aparecido: mais um estado.")
                : app.t("That set already has its state.", "Esse conjunto já tem o estado dele."))))
        }
        let rule = built.source.rule(of: [2, 3])!
        texts.append(StepText(app.t(
            "No new set came up: four states, and only one lit at a time. In {2, L} two rules finish, and \(rule) wins because it was written first.",
            "Não surgiu conjunto novo: quatro estados, e só um aceso por vez. Em {2, L} terminam duas regras, e vence \(rule), escrita primeiro."), .accept))
        return texts
    }

    // MARK: As duas máquinas

    private func machines(
        _ built: SubsetConstruction, known: [SubsetConstruction.Step], from: Set<Int>, to: Set<Int>, letter: String?, states: (Int?, Int?)
    ) -> some View {
        Columns(stacked: room < 560) {
            DemoPanel {
                PanelLabel(app.t("Several states at once", "Vários estados ao mesmo tempo"), note: letter == nil ? nil : app.t("blue: left from; pink: got to", "azul: de onde saiu; rosa: aonde chegou"))
                source(built.source, from: from, to: to, letter: letter)
            }
            DemoPanel {
                PanelLabel(app.t("One state at a time", "Um estado por vez"), note: app.t("each box is a set", "cada caixa é um conjunto"))
                sets(built, known: known, from: states.0, to: states.1)
            }
        }
    }

    private func source(_ source: NondeterministicAutomaton, from: Set<Int>, to: Set<Int>, letter: String?) -> some View {
        let spots = [CGPoint(x: 50, y: 92), CGPoint(x: 156, y: 44), CGPoint(x: 268, y: 44), CGPoint(x: 172, y: 154)]
        return FitDiagram(natural: CGSize(width: 312, height: 206), readable: 1, upTo: scale * 1.25) { zoom in
            AutomatonGraph(
                nodes: spots.indices.map { GraphNode(id: $0, center: spots[$0], size: CGSize(width: 46, height: 46)) },
                edges: source.edges.map { edge in
                    GraphEdge(
                        from: edge.from, to: edge.to, label: edge.label, bend: edge.from == 0 ? 6 : 0, loop: .degrees(10), color: TokenPalette.identifier,
                        look: letter.map { from.contains(edge.from) && edge.on.contains($0) } == true ? .lit : .plain
                    )
                },
                zoom: zoom
            ) { node in
                StateDisc(
                    name: node.id == 3 ? "L" : "\(node.id)", rule: source.accepting[node.id], final: source.accepting[node.id] != nil,
                    lit: from.contains(node.id) || to.contains(node.id), tint: to.contains(node.id) ? TokenPalette.op : Theme.link, zoom: zoom
                )
            }
        }
    }

    private func sets(_ built: SubsetConstruction, known: [SubsetConstruction.Step], from: Int?, to: Int?) -> some View {
        let spots = [CGPoint(x: 62, y: 92), CGPoint(x: 160, y: 34), CGPoint(x: 172, y: 154), CGPoint(x: 268, y: 34)]
        let shown = Set(known.map(\.to)).union([0])
        // As arestas de mesmo destino são uma só, com as letras juntas no rótulo.
        let pairs = Dictionary(grouping: built.steps) { [$0.from, $0.to] }
        return FitDiagram(natural: CGSize(width: 312, height: 206), readable: 1, upTo: scale * 1.25) { zoom in
            AutomatonGraph(
                nodes: spots.indices.map { GraphNode(id: $0, center: spots[$0], size: CGSize(width: built.states[$0].count > 1 ? 70 : 46, height: 48), round: false, hidden: !shown.contains($0)) },
                edges: pairs.keys.sorted { $0.lexicographicallyPrecedes($1) }.map { pair in
                    let all = pairs[pair]!, open = all.filter(known.contains)
                    let text = open.count == 3 ? "a-z" : (open.isEmpty ? all : open).map { label($0.letter) }.joined(separator: ", ")
                    return GraphEdge(
                        from: pair[0], to: pair[1], label: text, bend: pair == [3, 2] ? -8 : 0, loop: .degrees(12), labelAt: pair == [1, 2] ? 0.66 : pair == [3, 2] ? 0.3 : 0.5, color: TokenPalette.identifier,
                        look: open.isEmpty ? .hidden : from == pair[0] && to == pair[1] ? .lit : .plain, key: "\(pair)"
                    )
                },
                zoom: zoom
            ) { node in
                SetBox(states: built.states[node.id].sorted(), rule: built.source.rule(of: built.states[node.id]), tint: node.id == to ? TokenPalette.op : node.id == from ? Theme.link : nil, zoom: zoom)
            }
        }
    }
}

/// Um estado da máquina determinística: os estados da outra que ele representa, juntos numa caixa.
private struct SetBox: View {
    let states: [Int]
    let rule: String?
    let tint: Color?
    let zoom: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12 * zoom, style: .continuous)
        VStack(spacing: 2 * zoom) {
            HStack(spacing: 4 * zoom) {
                ForEach(states, id: \.self) { state in
                    Text(state == 3 ? "L" : "\(state)")
                        .font(.system(size: 12 * zoom, weight: .bold, design: .monospaced))
                        .foregroundStyle(Theme.text)
                        .frame(width: 21 * zoom, height: 21 * zoom)
                        .overlay(Circle().strokeBorder(tint ?? Theme.edge, lineWidth: 1.4 * zoom))
                }
            }
            if let rule {
                Text(rule).font(.system(size: 10.5 * zoom, weight: .bold, design: .monospaced)).foregroundStyle(tint ?? Theme.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(tint.map { Theme.node.mix(with: $0, by: 0.2) } ?? Theme.node, in: shape)
        .overlay(shape.strokeBorder(tint ?? Theme.edge, lineWidth: (tint == nil ? 1.4 : 2.2) * zoom))
        .overlay { if rule != nil { shape.inset(by: 3.4 * zoom).strokeBorder(tint ?? Theme.edge, lineWidth: zoom) } }
        .accessibilityElement(children: .combine)
    }
}

/// "A letra a k casas do fim é `a`": k + 1 estados de um lado, 2ᵏ do outro.
struct SubsetGrowthFigure: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @State var k = 3
    @State var word = "abba"

    var body: some View {
        let source = NondeterministicAutomaton.letterFromTheEnd(k)
        let built = SubsetConstruction(source)
        let letters = Self.readable(word).map(String.init)
        let now = built.states[built.run(letters).last!]
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Text(app.t("k = \(k)", "k = \(k)")).font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).frame(minWidth: 44, alignment: .leading)
                Slider(value: Binding(get: { Double(k) }, set: { k = Int($0.rounded()) }), in: 1...8, step: 1)
                    .accessibilityLabel(app.t("How far from the end", "A quantas casas do fim"))
                    .accessibilityValue("\(k)")
            }
            .controlSize(.demo(scale))
            DemoInput(text: $word, presets: ["abba", "bbab", "aaaaaaaa"], label: app.t("A word of a and b", "Uma palavra de a e b"), keep: Self.readable)
            DemoPanel {
                PanelLabel(app.t("Several at once: \(app.language.many(k + 1, "state", "states", "estado", "estados"))", "Vários ao mesmo tempo: \(app.language.many(k + 1, "state", "states", "estado", "estados"))"))
                chain(source, lit: now)
            }
            DemoPanel {
                PanelLabel(app.t("One at a time: \(1 << k) states", "Um por vez: \(1 << k) estados"), note: app.t("each one remembers the last \(k == 1 ? "letter" : "\(k) letters"); strong blue: it accepts, because the first one is a; pink: where the word ends", "cada um lembra \(k == 1 ? "a última letra" : "as últimas \(k) letras"); azul forte: aceita, porque a primeira delas é a; rosa: onde a palavra termina"))
                FlowLayout(spacing: 4) {
                    ForEach(built.states.map(memory).sorted(), id: \.self) { letters in
                        let lit = letters == memory(now), accepts = letters.first == "a"
                        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
                        Text(k > 5 ? "" : letters)
                            .font(.system(size: 12 * min(scale, 1.4), weight: .semibold, design: .monospaced))
                            .foregroundStyle(lit ? Theme.onLink : Theme.text)
                            .fixedSize()
                            .frame(width: k > 5 ? 13 : (CGFloat(k) * 8 + 14) * min(scale, 1.4), height: k > 5 ? 13 : 26 * min(scale, 1.4))
                            .background(lit ? TokenPalette.op : Theme.link.opacity(accepts ? 0.4 : 0.12), in: shape)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 88 * scale, alignment: .topLeading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(app.t("\(1 << k) states", "\(1 << k) estados"))
            }
        }
        .motionSafeAnimation(.smooth(duration: 0.3), value: k)
    }

    private static func readable(_ typed: String) -> String { String(typed.lowercased().filter { "ab".contains($0) }.prefix(12)) }

    /// As últimas k letras que um conjunto lembra: o estado i está nele quando a i-ésima a contar do fim é `a`.
    private func memory(_ states: Set<Int>) -> String { (1...k).reversed().map { states.contains($0) ? "a" : "b" }.joined() }

    private func chain(_ source: NondeterministicAutomaton, lit: Set<Int>) -> some View {
        let gap: CGFloat = k > 5 ? 70 : 84
        return FitDiagram(natural: CGSize(width: 66 + gap * CGFloat(k) + 30, height: 104), readable: 0.86, upTo: scale * 1.1) { zoom in
            AutomatonGraph(
                nodes: (0...k).map { GraphNode(id: $0, center: CGPoint(x: 56 + gap * CGFloat($0), y: 72), size: CGSize(width: 38, height: 38)) },
                edges: source.edges.map { GraphEdge(from: $0.from, to: $0.to, label: $0.label.replacing(", ", with: ","), labelAt: 0.43, color: TokenPalette.identifier) },
                zoom: zoom
            ) { node in
                StateDisc(name: "\(node.id)", final: node.id == k, lit: lit.contains(node.id), tint: TokenPalette.op, zoom: zoom)
            }
        }
    }
}
