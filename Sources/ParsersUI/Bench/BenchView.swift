import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// A Bancada de parsing do protótipo: uma expressão, a receita (técnica e associatividade de ^)
/// e a árvore montada passo a passo sobre um fundo quadriculado de prancheta. Ocupa a
/// janela: a prancheta fica com a altura que sobra dos controles. Como nos diagramas do guia, o
/// texto cresce com o espaço (`DemoFit`).
struct BenchView: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var textScale

    /// Onde ficam os controles: embaixo da prancheta, ao lado dela quando a janela é baixa, ou um
    /// embaixo do outro quando é estreita.
    private enum Arrangement {
        case below, beside, stacked

        /// `space` é o tamanho da tela contado no tamanho de sempre, sem a ampliação do texto.
        init(space: CGSize) {
            if space.width >= 820, space.height < 900 || space.width > space.height * 1.7 {
                self = .beside
            } else {
                self = space.width >= 690 ? .below : .stacked
            }
        }
    }

    var body: some View {
        @Bindable var bench = app.bench
        let descentLoop = (try? app.grammarAnalysis.get())?.descentLoop ?? []
        GeometryReader { geo in
            // Os controles ao lado da prancheta pedem 640 pt de altura, e ela também limita o texto.
            let scale = DemoFit.scale(width: min(geo.size.width, geo.size.height * 1150 / 640), design: 1150, textScale: textScale)
            let arrangement = Arrangement(space: CGSize(width: geo.size.width / scale, height: geo.size.height / scale))
            let stage = arrangement == .beside
                ? AnyLayout(HStackLayout(alignment: .top, spacing: 16))
                : AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header(loopingRule: descentLoop.last, scale: scale)
                    stage {
                        Blueprint(bench: bench)
                        Columns(spacing: 16, stacked: arrangement != .below) {
                            StepPanel(bench: bench)
                            RecipePanel(options: $bench.options)
                        }
                        .frame(width: arrangement == .beside ? 350 * scale : nil)
                    }
                }
                .padding(24)
                .frame(maxWidth: Theme.labMaxWidth)
                // A altura da janela é a menor do conteúdo: a prancheta estica até o fim dela, e a
                // página só rola quando nem a árvore no tamanho natural cabe.
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .environment(\.textScale, scale)
        }
        .toolbar {
            ToolbarSpacer(.flexible, placement: .primaryAction)
            ToolbarItem(placement: .primaryAction) {
                Button { bench.rerun() } label: {
                    HStack(spacing: 6) {
                        Label(app.t("Parse", "Analisar"), systemImage: "play.fill").labelStyle(.titleAndIcon)
                        KeyHint(keys: "⌘↩")
                    }
                }
                .buttonStyle(.glassProminent)
                .tint(Theme.accent)
                .keyboardShortcut(.return, modifiers: .command)
                .accessibilityLabel(app.t("Parse", "Analisar"))
                .help(app.t("Parse the expression (⌘↩)", "Analisar a expressão (⌘↩)"))
            }
        }
        .onChange(of: descentLoop, initial: true) { _, loop in
            bench.grammarChanged(descentLoop: loop)
        }
    }

    @ViewBuilder
    private func header(loopingRule: String?, scale: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Eyebrow(app.t("Build your parser", "Construa seu parser"), color: Catalog.item(for: .bench, language: app.language)?.section.color ?? Theme.link)
            HStack(alignment: .center, spacing: 12) {
                Text(app.t("Parsing bench", "Bancada de parsing"))
                    .font(Theme.screenTitle(scale))
                    .foregroundStyle(Theme.text)
                Spacer()
                if app.bench.run.error != nil {
                    Pill(text: app.t("Error", "Erro"), color: Theme.fail)
                } else {
                    Pill(text: app.t("Ready", "Pronto"), color: Theme.pass)
                }
            }
        }

        if let rule = loopingRule {
            HStack(spacing: 12) {
                Image(systemName: "arrow.triangle.capsulepath")
                    .font(.system(size: 11 * scale, weight: .semibold))
                    .foregroundStyle(Theme.link)
                    .frame(width: 22 * scale, height: 22 * scale)
                    .overlay(Circle().strokeBorder(Theme.link, lineWidth: 1.5))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.t("Left recursion in \(rule)", "Recursão à esquerda em \(rule)")).font(Theme.cardTitle(scale)).foregroundStyle(Theme.text)
                    Text(app.t(
                        "Recursive descent would enter an infinite loop. Pratt doesn't use the grammar, only the operator table; shift-reduce accepts left recursion.",
                        "Descida recursiva entraria em laço infinito. Pratt não usa a gramática, só a tabela de operadores; shift-reduce aceita a recursão à esquerda."
                    ))
                        .font(.system(size: 12 * scale))
                        .foregroundStyle(Theme.secondary)
                }
                Spacer()
                Button(app.t("Open \(CalcGrammar.fileName)", "Abrir \(CalcGrammar.fileName)")) { nav.go(.grammar) }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .card()
        }

        if app.progress.grammar != CalcGrammar.source(for: app.language) {
            Label(app.t(
                "You edited \(CalcGrammar.fileName). The bench still parses the calculator (numbers, + - * / ^ and parentheses): from your grammar it only takes the left recursion.",
                "Você editou o \(CalcGrammar.fileName). A bancada continua analisando a calculadora (números, + - * / ^ e parênteses): da sua gramática, ela só usa a recursão à esquerda."
            ), systemImage: "info.circle")
                .font(.system(size: 12 * scale))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private let stageInk = Color(hex: 0xEEF1FB)

private struct Blueprint: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Bindable var bench: BenchModel

    var body: some View {
        let run = bench.run
        let event = bench.current
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                LabelText(app.t("Calculator", "Calculadora"), color: Theme.stageMuted)
                Spacer()
                Text(app.t("Edit the expression and the tree rebuilds live.", "Edite a expressão e a árvore se refaz."))
                    .font(.system(size: 12 * scale))
                    .foregroundStyle(Theme.stageMuted)
            }
            VStack(alignment: .leading, spacing: 6) {
                LabelText(app.t("Source", "Fonte"), color: Theme.stageMuted)
                TextField(app.t("Expression", "Expressão"), text: $bench.source)
                    .textFieldStyle(.plain)
                    .font(.system(size: 22 * scale, weight: .medium, design: .monospaced))
                    .autocorrectionDisabled()
                    .accessibilityLabel(app.t("Expression", "Expressão"))
            }

            HStack(alignment: .center, spacing: 12) {
                LabelText("Tokens", color: Theme.stageMuted)
                FlowLayout(spacing: 6) {
                    ForEach(Array(run.tokens.dropLast().enumerated()), id: \.offset) { i, token in
                        TokenChip(text: token.text, caption: token.label(for: app.language), color: color(token), state: state(i, event: event))
                    }
                }
            }

            if let event {
                // A fila e o erro guardam o lugar em todos os passos: a régua embaixo não anda sob o ponteiro.
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    LabelText(app.t("Stack", "Pilha"), color: Theme.stageMuted)
                    Text(event.stack.isEmpty ? app.t("empty", "vazia") : event.stack.joined(separator: run.options.technique.isTopDown ? " › " : "  "))
                        .font(.system(size: 13 * scale, design: .monospaced))
                        .foregroundStyle(stageInk.opacity(0.9))
                        .lineLimit(1)
                        .truncationMode(.head)
                }
            }

            if let error = run.error {
                // A bancada conta em caracteres; a marca, em UTF-16, como o motor em JavaScript.
                SyntaxFailure(source: run.source, error: GuideParseError(message: error.message, at: run.source.prefix(error.at).utf16.count))
                    .opacity(event == run.events.last ? 1 : 0)
                    .accessibilityHidden(event != run.events.last)
            }

            if let event {
                BenchTree(run: run, event: event, previous: previousCreated)
            }

            Rectangle().fill(Theme.stageBorder).frame(height: 1)
            FlowLayout(spacing: 16) {
                stat("Tokens", "\(run.tokens.count - 1)")
                divider
                stat(app.t("Nodes", "Nós"), "\(run.nodes.count)")
                divider
                stat(app.t("Depth", "Profundidade"), "\(run.depth)")
                divider
                stat(app.t("Time", "Tempo"), microseconds(run.elapsed))
                divider
                stat(app.t("Value", "Valor"), run.value.map { Workbench.format($0, language: app.language) } ?? "—")
            }
        }
        .padding(20)
        .foregroundStyle(stageInk)
        // A prancheta fica azul-noite nas duas aparências; o que está dentro resolve as cores
        // do tema como no modo escuro.
        .environment(\.colorScheme, .dark)
        .background {
            Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.stageBackground))
                var grid = Path()
                for x in stride(from: 0, through: size.width, by: 24) { grid.move(to: CGPoint(x: x, y: 0)); grid.addLine(to: CGPoint(x: x, y: size.height)) }
                for y in stride(from: 0, through: size.height, by: 24) { grid.move(to: CGPoint(x: 0, y: y)); grid.addLine(to: CGPoint(x: size.width, y: y)) }
                ctx.stroke(grid, with: .color(.white.opacity(0.035)), lineWidth: 1)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).strokeBorder(Theme.stageBorder))
    }

    private var previousCreated: Int {
        let steps = bench.steps
        return bench.step > 0 && steps.indices.contains(bench.step - 1) ? steps[bench.step - 1].created : 0
    }

    private var divider: some View {
        Rectangle().fill(Theme.stageBorder).frame(width: 1, height: 30 * scale)
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            LabelText(title, color: Theme.stageMuted)
            Text(value)
                .font(.system(size: 16 * scale, weight: .semibold, design: .monospaced))
                .monospacedDigit()
        }
    }

    private func state(_ i: Int, event: Workbench.Event?) -> TokenChip.State {
        guard let event, event != bench.run.events.last else { return .normal }
        if i < event.consumed { return .done }
        return i == event.consumed ? .current : .normal
    }

    private func color(_ token: Workbench.Token) -> Color {
        switch token.kind {
        case .number: TokenPalette.number
        case .op: TokenPalette.op
        case .open, .close: TokenPalette.punctuation
        case .invalid: Theme.fail
        case .end: Theme.secondary
        }
    }

    private func microseconds(_ d: Duration) -> String {
        let us = Double(d.components.seconds) * 1e6 + Double(d.components.attoseconds) / 1e12
        return us < 1000 ? "\(Int(us.rounded())) µs" : String(format: "%.1f ms", us / 1000)
    }
}

/// The workbench tree: 44×30 boxes, elbow connectors, and the value beside each completed operator.
/// It takes the space it is given and redraws at the scale that fills it.
struct BenchTree: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let run: Workbench.Run
    let event: Workbench.Event
    var previous = 0
    @State private var position = ScrollPosition(edge: .leading)

    var body: some View {
        let roots = roots(at: event)
        let layout = Self.layout(roots)
        // A escala sai da árvore completa, para o desenho não mudar de tamanho a cada passo.
        let complete = run.events.last.map { Self.layout(self.roots(at: $0)).size } ?? .zero
        let natural = CGSize(width: max(layout.size.width, complete.width) + 60, height: max(layout.size.height, complete.height) + 12)
        Color.clear
            .frame(maxWidth: .infinity, minHeight: max(200, natural.height), maxHeight: .infinity)
            .overlay {
                if roots.isEmpty {
                    notStarted
                } else {
                    GeometryReader { geo in
                        let zoom = DiagramFit.zoom(natural: natural, in: geo.size, readable: Theme.minimumSize / 11, upTo: 2.2)
                        let width = natural.width * zoom
                        // Um desenho parcial, mais estreito que o completo, fica no meio.
                        let inset = (max(width, geo.size.width) - (layout.size.width + 60) * zoom) / 2
                        let anchor = TreeLayout.scrollAnchor(
                            centering: inset + (layout.rootX ?? 0) * zoom, content: width, viewport: geo.size.width
                        )
                        ScrollView(.horizontal) {
                            drawing(layout, zoom: zoom)
                                .frame(width: max(width, geo.size.width), height: geo.size.height)
                        }
                        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                        // Numa conta comprida a raiz fica longe do meio: é ela que aparece primeiro.
                        .defaultScrollAnchor(UnitPoint(x: anchor, y: 0.5))
                        .scrollPosition($position)
                        .onChange(of: anchor) { _, anchor in
                            position.scrollTo(x: anchor * (width - geo.size.width))
                        }
                        .overlay { if width > geo.size.width + 1 { Color.clear.horizontalScrollCue().allowsHitTesting(false) } }
                    }
                }
            }
            .motionSafeAnimation(.easeOut(duration: 0.2), value: event.created)
    }

    @ViewBuilder private var notStarted: some View {
        if event.stack.isEmpty {
            Text(run.options.technique.isTopDown
                ? app.t("the tree hasn't started yet", "a árvore ainda não começou")
                : app.t("no leaves shifted yet", "nenhuma folha empilhada ainda"))
                .font(.system(size: 12 * scale, design: .monospaced))
                .foregroundStyle(Theme.stageMuted)
        } else {
            CallStackView(frames: event.stack).frame(width: 260 * scale)
        }
    }

    private func drawing(_ layout: TreeLayout, zoom: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            Canvas { ctx, _ in
                for edge in layout.edges {
                    let mid = (edge.from.y + edge.to.y) / 2
                    var path = Path()
                    path.move(to: edge.from)
                    path.addLine(to: CGPoint(x: edge.from.x, y: mid))
                    path.addLine(to: CGPoint(x: edge.to.x, y: mid))
                    path.addLine(to: edge.to)
                    ctx.stroke(
                        path.applying(CGAffineTransform(scaleX: zoom, y: zoom)), with: .color(Theme.stageWire),
                        style: StrokeStyle(lineWidth: 1.5 * zoom, lineCap: .round, lineJoin: .round, dash: edge.dashed ? [3 * zoom, 3 * zoom] : [])
                    )
                }
            }
            ForEach(layout.nodes) { node in
                BenchNodeBox(node: node, fresh: node.id >= previous && node.id < event.created, zoom: zoom)
                    .offset(x: node.frame.minX * zoom, y: node.frame.minY * zoom)
                if node.id >= 0, run.nodes[node.id].isOperator, isComplete(node.id), let v = run.value(of: node.id) {
                    Text(Workbench.nodeValue(v, language: app.language))
                        .font(.system(size: 11 * zoom, design: .monospaced))
                        .foregroundStyle(Theme.stageMuted)
                        .fixedSize()
                        .offset(x: (node.frame.maxX + 6) * zoom, y: (node.frame.minY + 8) * zoom)
                }
            }
        }
        // À direita, o lugar do valor do último nó.
        .frame(width: (layout.size.width + 60) * zoom, height: layout.size.height * zoom, alignment: .topLeading)
    }

    private static func layout(_ roots: [GuideTree]) -> TreeLayout {
        TreeLayout(roots: roots, charWidth: 8.4, gapX: 14, gapY: 20, rootGap: 28, minNodeWidth: 44, nodeHeight: 30)
    }

    private func roots(at event: Workbench.Event) -> [GuideTree] {
        run.roots(at: event).map { tree($0, created: event.created) }
    }

    private func isComplete(_ id: Int) -> Bool {
        let node = run.nodes[id]
        let present = node.children.filter { $0 < event.created }
        return present.count == node.arity && present.allSatisfy(isComplete)
    }

    /// O nó como GuideTree, com um fantasma "?" no lugar de cada filho que ainda não nasceu.
    private func tree(_ id: Int, created: Int) -> GuideTree {
        let node = run.nodes[id]
        var children = node.children.filter { $0 < created }.map { tree($0, created: created) }
        while children.count < node.arity {
            children.append(GuideTree(id: -(id * 4 + children.count + 1), label: "?", kind: "nt", cls: "is-ghost"))
        }
        return GuideTree(id: id, label: node.label, kind: node.isOperator ? "op" : "num", children: children)
    }
}

private struct BenchNodeBox: View {
    let node: TreeLayout.Node
    let fresh: Bool
    let zoom: CGFloat

    var body: some View {
        let t = node.tree
        let ghost = t.cls == "is-ghost"
        let color = ghost ? Theme.stageMuted : KindColor.of(t.kind)
        let fill = t.kind == "op" ? Color(hex: 0x3A2440) : Color(hex: 0x3B3026)
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius * zoom, style: .continuous)
        Text(t.label)
            .font(.system(size: 14 * zoom, weight: .bold, design: .monospaced))
            .foregroundStyle(color)
            .frame(width: node.width * zoom, height: node.height * zoom)
            .background(ghost ? Color.clear : fill, in: shape)
            .overlay {
                shape.strokeBorder(
                    ghost ? Theme.stageWire : color.opacity(fresh ? 1 : 0.35),
                    style: StrokeStyle(lineWidth: (fresh ? 2 : 1) * zoom, dash: ghost ? [3 * zoom, 3 * zoom] : [])
                )
            }
            .shadow(color: fresh ? color.opacity(0.5) : .clear, radius: 6)
    }
}

private struct StepPanel: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Bindable var bench: BenchModel

    var body: some View {
        let steps = bench.steps
        let total = steps.count
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    LabelText(app.t("Step by step", "Passo a passo")).fixedSize()
                    Spacer(minLength: 8)
                    modePicker
                }
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(app.t("Step by step", "Passo a passo")).fixedSize()
                    modePicker
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(app.t("Step \(bench.step + 1)", "Passo \(bench.step + 1)"))
                    .font(.system(size: 22 * scale, weight: .bold))
                    .monospacedDigit()
                Text(app.t("of \(total)", "de \(total)") + (bench.isAtEnd
                    ? (bench.run.error == nil ? app.t(" · complete tree", " · árvore completa") : app.t(" · stopped on error", " · parou no erro"))
                    : ""))
                    .font(.system(size: 12 * scale))
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondary)
            }
            Slider(
                value: Binding(get: { Double(bench.step) }, set: { bench.step = Int($0.rounded()) }),
                in: 0...Double(max(1, total - 1)),
                step: 1
            )
            .accessibilityLabel(app.t("Step", "Passo"))
            .accessibilityValue(app.t("\(bench.step + 1) of \(total)", "\(bench.step + 1) de \(total)"))
            .disabled(total < 2)
            StepTicks(total: total) {
                ForEach(Workbench.ticks(total), id: \.self) { n in
                    Text("\(n)").monospacedDigit().fixedSize().layoutValue(key: StepNumber.self, value: n)
                }
            }
            .accessibilityHidden(true)
            .font(.system(size: 11 * scale, weight: .medium, design: .monospaced))
            .foregroundStyle(Theme.secondary)
            if let event = bench.current {
                GuideText(html: event.message, size: 13, color: event.isError ? Theme.fail : Theme.prose, design: .default)
                    .frame(minHeight: 36 * scale, alignment: .topLeading)
            }
            Text(app.t(
                "Drag to rewind: the tree is rebuilt only up to the chosen step.",
                "Arraste para voltar no tempo: a árvore é remontada só até o passo escolhido."
            ))
                .font(.system(size: 12 * scale))
                .foregroundStyle(Theme.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
    }

    private var modePicker: some View {
        Picker(app.t("Mode", "Modo"), selection: $bench.byToken) {
            Text(app.t("By token", "Por token")).tag(true)
            Text(app.t("By reduction", "Por redução")).tag(false)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .segmentedSize(scale)
    }
}

private struct StepNumber: LayoutValueKey { static let defaultValue = 1 }

/// Os números da régua, cada um no meio do ponto do seu passo.
private struct StepTicks: Layout {
    let total: Int
    /// O meio do botão da régua não chega às pontas dela.
    private static let inset: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.replacingUnspecifiedDimensions().width, height: subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            let share = CGFloat(view[StepNumber.self] - 1) / CGFloat(max(total - 1, 1))
            view.place(at: CGPoint(x: bounds.minX + Self.inset + (bounds.width - 2 * Self.inset) * share, y: bounds.minY), anchor: .top, proposal: .unspecified)
        }
    }
}

private struct RecipePanel: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Binding var options: Workbench.Options

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            LabelText(app.t("Recipe", "Receita"))
                .padding(.bottom, 4)
            row(app.t("Technique", "Técnica"), app.t("Algorithm that builds the tree", "Algoritmo que monta a árvore")) {
                Picker(app.t("Technique", "Técnica"), selection: $options.technique) {
                    ForEach(Workbench.Technique.allCases, id: \.self) { Text($0.title(for: app.language)).tag($0) }
                }
                .pickerStyle(.segmented)
                .segmentedSize(scale)
            }
            Divider()
            row(app.t("^ associativity", "Associatividade de ^"), app.t("Which way 2 ^ 3 ^ 2 groups", "Para que lado 2 ^ 3 ^ 2 agrupa")) {
                Picker(app.t("^ associativity", "Associatividade de ^"), selection: $options.powerAssociatesRight) {
                    Text(app.t("Left", "Esquerda")).tag(false)
                    Text(app.t("Right", "Direita")).tag(true)
                }
                .pickerStyle(.segmented)
                .segmentedSize(scale)
            }
        }
        .controlSize(.demo(scale))
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
    }

    private func row(_ title: String, _ detail: String, @ViewBuilder control: () -> some View) -> some View {
        let label = VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 13 * scale, weight: .semibold))
            Text(detail).font(.system(size: 11 * scale)).foregroundStyle(Theme.secondary)
        }
        // O nome não quebra para dar lugar ao controle: sem espaço ao lado, o controle vai para baixo.
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                label.fixedSize()
                Spacer(minLength: 8)
                control().labelsHidden().fixedSize()
            }
            VStack(alignment: .leading, spacing: 8) {
                label
                control().labelsHidden().fixedSize()
            }
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The inspector beside the bench. "Reading the tree" follows the current expression.
struct BenchInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    LabelText(app.t("Workbench", "Bancada"))
                    Text(app.t("Parsing bench", "Bancada de parsing"))
                        .font(Theme.panelTitle(scale))
                        .foregroundStyle(Theme.text)
                }
                GuideText(html: app.t(
                    """
                    <p>The bench is where the grammar from earlier chapters becomes a real parser. Type an expression, pick a technique, and follow every decision: the lexer slices text into tokens and the parser hangs them on the tree.</p>
                    <p>Notice that the parentheses disappear. They exist in the token stream, but in the tree the hierarchy already says what they meant: whatever sits lower is evaluated first.</p>
                    <p>The recipe changes the journey without changing the destination. Switch techniques and the final tree is identical; what changes is the order in which nodes are born. <a href="parsers://chapter/pratt">Pratt</a> and recursive descent build top-down; shift-reduce builds the leaves first, like the parser of the <a href="parsers://chapter/lr">LR chapter</a>, but here it is the precedence of the operators that decides when to reduce, not a table of states.</p>
                    """,
                    """
                    <p>A bancada é onde a gramática dos capítulos anteriores vira um parser de verdade. Escreva uma expressão, escolha a técnica e acompanhe cada decisão: o lexer corta o texto em tokens e o parser os pendura na árvore.</p>
                    <p>Repare que os parênteses somem. Eles existem na fila de tokens, mas na árvore a hierarquia já diz o que eles diziam: o que fica mais embaixo é calculado antes.</p>
                    <p>A receita muda o caminho sem mudar o destino. Troque a técnica e a árvore final é a mesma; o que muda é a ordem em que os nós nascem. <a href="parsers://chapter/pratt">Pratt</a> e a descida recursiva constroem de cima para baixo; shift-reduce monta as folhas primeiro, como o parser do <a href="parsers://chapter/lr">capítulo de LR</a>, mas aqui quem decide a hora de reduzir é a precedência dos operadores, e não uma tabela de estados.</p>
                    """
                ), size: 13.5, color: Theme.prose, design: .default)
                LabelText(app.t("Reading the tree", "Lendo a árvore"))
                    .padding(.top, 4)
                Text(reading)
                    .font(Theme.scaled(13.5, scale: scale))
                    .foregroundStyle(Theme.prose)
                    .lineSpacing(4 * min(scale, 1.5))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
        .environment(\.openURL, OpenURLAction { url in
            if url.scheme == "parsers", url.host == "chapter" {
                nav.go(.chapter(url.lastPathComponent))
                return .handled
            }
            return .systemAction
        })
    }

    /// "Evaluating climbs from leaves to root: 3 + 4 gives 7, 2 * 7 gives 14, …"
    private var reading: String {
        let run = app.bench.run
        let lang = app.language
        guard let root = run.root, let total = run.value else {
            return app.t(
                "Once the expression is valid, the tree can be evaluated climbing from leaves to root.",
                "Quando a expressão estiver correta, a árvore pode ser avaliada subindo das folhas para a raiz."
            )
        }
        var parts: [String] = []
        func visit(_ id: Int) {
            let node = run.nodes[id]
            node.children.forEach(visit)
            guard node.isOperator, let v = run.value(of: id) else { return }
            let args = node.children.compactMap { run.value(of: $0) }.map { Workbench.format($0, language: lang) }
            let op = node.label == "−" ? "-" : node.label
            let gives = app.t("gives", "dá")
            parts.append(args.count == 1
                ? app.t("minus applied to \(args[0]) gives", "o menos aplicado a \(args[0]) dá") + " \(Workbench.format(v, language: lang))"
                : "\(args[0]) \(op) \(args[1]) \(gives) \(Workbench.format(v, language: lang))")
        }
        visit(root)
        if parts.isEmpty {
            return app.t(
                "The tree is a single leaf: the value is \(Workbench.format(total, language: lang)).",
                "A árvore é uma folha só: o valor é \(Workbench.format(total, language: lang))."
            )
        }
        return app.t(
            "Evaluating climbs from leaves to root: " + parts.joined(separator: ", ") + ". The result is \(Workbench.format(total, language: lang)).",
            "Avaliar é subir das folhas para a raiz: " + parts.joined(separator: ", ") + ". O resultado é \(Workbench.format(total, language: lang))."
        )
    }
}
