import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// A Bancada de parsing do protótipo: uma expressão, a receita (técnica, associatividade de ^,
/// lookahead) e a árvore montada passo a passo sobre um fundo quadriculado de prancheta. Como os
/// diagramas do guia, fica no tamanho de texto de sempre; o painel ao lado cresce com ⌘+.
struct BenchView: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @State private var contentWidth: CGFloat = 0

    var body: some View {
        @Bindable var bench = app.bench
        let leftRecursive = (try? app.grammarAnalysis.get())?.leftRecursive ?? []
        let sideBySide = contentWidth >= 640
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header(leftRecursive: leftRecursive)
                Blueprint(bench: bench)
                if sideBySide {
                    HStack(alignment: .top, spacing: 16) {
                        StepPanel(bench: bench)
                        RecipePanel(options: $bench.options)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 16) {
                        StepPanel(bench: bench)
                        RecipePanel(options: $bench.options)
                    }
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { contentWidth = $0 }
            .padding(24)
            .frame(maxWidth: Theme.overviewMaxWidth)
            .frame(maxWidth: .infinity)
        }
        .fixedTextScale()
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
        .onChange(of: leftRecursive, initial: true) { _, names in
            bench.grammarChanged(leftRecursive: names.contains("expr"))
        }
    }

    @ViewBuilder
    private func header(leftRecursive: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Eyebrow(app.t("Build your parser", "Construa seu parser"), color: Catalog.item(for: .bench, language: app.language)?.section.color ?? Theme.link)
            HStack(alignment: .center, spacing: 12) {
                Text(app.t("Parsing bench", "Bancada de parsing"))
                    .font(Theme.screenTitle)
                    .foregroundStyle(Theme.text)
                Spacer()
                if app.bench.run.error != nil {
                    StatusPill(text: app.t("Error", "Erro"), color: Theme.fail)
                } else {
                    StatusPill(text: app.t("Ready", "Pronto"), color: Theme.pass)
                }
            }
        }

        if let rule = leftRecursive.first {
            HStack(spacing: 12) {
                Image(systemName: "arrow.triangle.capsulepath")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.link)
                    .frame(width: 22, height: 22)
                    .overlay(Circle().strokeBorder(Theme.link, lineWidth: 1.5))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.t("Left recursion in \(rule)", "Recursão à esquerda em \(rule)")).font(Theme.cardTitle).foregroundStyle(Theme.text)
                    Text(app.t(
                        "Recursive descent would enter an infinite loop. Pratt and LR(1) accept the grammar as is.",
                        "Descida recursiva entraria em laço infinito. Pratt e LR(1) aceitam a gramática como está."
                    ))
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondary)
                }
                Spacer()
                Button(app.t("Open \(CalcGrammar.fileName)", "Abrir \(CalcGrammar.fileName)")) { nav.go(.grammar) }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .card()
        }
    }
}

private let stageInk = Color(hex: 0xEEF1FB)

private struct Blueprint: View {
    @Environment(CourseModel.self) private var app
    @Bindable var bench: BenchModel

    var body: some View {
        let run = bench.run
        let event = bench.current
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                LabelText(CalcGrammar.fileName, color: Theme.stageMuted)
                Spacer()
                Text(app.t("Edit the expression and the tree rebuilds live.", "Edite a expressão e a árvore se refaz."))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.stageMuted)
            }
            VStack(alignment: .leading, spacing: 6) {
                LabelText(app.t("Source", "Fonte"), color: Theme.stageMuted)
                TextField(app.t("Expression", "Expressão"), text: $bench.source)
                    .textFieldStyle(.plain)
                    .font(.system(size: 22, weight: .medium, design: .monospaced))
                    .autocorrectionDisabled()
            }

            HStack(alignment: .center, spacing: 12) {
                LabelText("Tokens", color: Theme.stageMuted)
                FlowLayout(spacing: 6) {
                    ForEach(Array(run.tokens.dropLast().enumerated()), id: \.offset) { i, token in
                        TokenChip(text: token.text, caption: token.label(for: app.language), color: color(token), state: state(i, event: event))
                    }
                }
            }

            if let event, !event.stack.isEmpty, !run.roots(at: event).isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    LabelText(app.t("Stack", "Pilha"), color: Theme.stageMuted)
                    Text(event.stack.joined(separator: run.options.technique.isTopDown ? " › " : "  "))
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(stageInk.opacity(0.9))
                        .lineLimit(1)
                        .truncationMode(.head)
                }
            }

            if let error = run.error, event == run.events.last {
                ErrorCaret(source: run.source, error: GuideParseError(message: error.message, at: error.at)).styled()
            }

            if let event {
                BenchTree(run: run, event: event, previous: previousCreated)
                    .frame(maxWidth: .infinity, minHeight: 200)
            }

            Rectangle().fill(Theme.stageBorder).frame(height: 1)
            HStack(spacing: 0) {
                stat("Tokens", "\(run.tokens.count - 1)")
                divider
                stat(app.t("Nodes", "Nós"), "\(run.nodes.count)")
                divider
                stat(app.t("Depth", "Profundidade"), "\(run.depth)")
                divider
                stat(app.t("Time", "Tempo"), microseconds(run.elapsed))
                divider
                stat(app.t("Value", "Valor"), run.value.map { format($0, language: app.language) } ?? "—")
                Spacer()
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
        Rectangle().fill(Theme.stageBorder).frame(width: 1, height: 30).padding(.horizontal, 16)
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            LabelText(title, color: Theme.stageMuted)
            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .monospaced))
                .monospacedDigit()
        }
    }

    private func state(_ i: Int, event: Workbench.Event?) -> TokenChip.State {
        guard let event, event != bench.run.events.last else { return .normal }
        if i < event.consumed { return .done }
        return i < event.consumed + bench.run.options.lookahead ? .current : .normal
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

func format(_ value: Double, language: AppLanguage) -> String {
    if value.isNaN { return language.t("undefined", "indefinido") }
    if value.isInfinite { return value > 0 ? "∞" : "−∞" }
    return value.formatted(.number.precision(.fractionLength(0...6)).locale(language.locale))
}

/// The workbench tree: 44×30 boxes, elbow connectors, and the value beside each completed operator.
struct BenchTree: View {
    @Environment(CourseModel.self) private var app
    let run: Workbench.Run
    let event: Workbench.Event
    var previous = 0

    var body: some View {
        let roots = run.roots(at: event).map(tree)
        let layout = TreeLayout(roots: roots, charWidth: 8.4, gapX: 14, gapY: 20, rootGap: 28, minNodeWidth: 44, nodeHeight: 30)
        Group {
            if roots.isEmpty {
                if event.stack.isEmpty {
                    Text(run.options.technique.isTopDown
                        ? app.t("the tree hasn't started yet", "a árvore ainda não começou")
                        : app.t("no leaves shifted yet", "nenhuma folha empilhada ainda"))
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(Theme.stageMuted)
                } else {
                    CallStackView(frames: event.stack, minHeight: 120).frame(width: 260)
                }
            } else {
                ScrollView(.horizontal) {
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
                                    path, with: .color(Theme.stageWire),
                                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round, dash: edge.dashed ? [3, 3] : [])
                                )
                            }
                        }
                        ForEach(layout.nodes) { node in
                            BenchNodeBox(node: node, fresh: node.id >= previous && node.id < event.created)
                                .offset(x: node.frame.minX, y: node.frame.minY)
                            if node.id >= 0, run.nodes[node.id].isOperator, isComplete(node.id), let v = run.value(of: node.id) {
                                Text("= " + format(v, language: app.language))
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(Theme.stageMuted)
                                    .fixedSize()
                                    .offset(x: node.frame.maxX + 6, y: node.frame.minY + 8)
                            }
                        }
                    }
                    .frame(width: layout.size.width + 60, height: layout.size.height, alignment: .topLeading)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .defaultScrollAnchor(.center)
            }
        }
        .motionSafeAnimation(.easeOut(duration: 0.2), value: event.created)
    }

    private func isComplete(_ id: Int) -> Bool {
        let node = run.nodes[id]
        let present = node.children.filter { $0 < event.created }
        return present.count == node.arity && present.allSatisfy(isComplete)
    }

    /// O nó como GuideTree, com um fantasma "?" no lugar de cada filho que ainda não nasceu.
    private func tree(_ id: Int) -> GuideTree {
        let node = run.nodes[id]
        var children = node.children.filter { $0 < event.created }.map(tree)
        while children.count < node.arity {
            children.append(GuideTree(id: -(id * 4 + children.count + 1), label: "?", kind: "nt", cls: "is-ghost"))
        }
        return GuideTree(id: id, label: node.label, kind: node.isOperator ? "op" : "num", children: children)
    }
}

private struct BenchNodeBox: View {
    let node: TreeLayout.Node
    let fresh: Bool

    var body: some View {
        let t = node.tree
        let ghost = t.cls == "is-ghost"
        let color = ghost ? Theme.stageMuted : KindColor.of(t.kind)
        let fill = t.kind == "op" ? Color(hex: 0x3A2440) : Color(hex: 0x3B3026)
        Text(t.label)
            .font(.system(size: 14, weight: .bold, design: .monospaced))
            .foregroundStyle(color)
            .frame(width: node.width, height: node.height)
            .background(ghost ? Color.clear : fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                    .strokeBorder(
                        ghost ? Theme.stageWire : color.opacity(fresh ? 1 : 0.35),
                        style: StrokeStyle(lineWidth: fresh ? 2 : 1, dash: ghost ? [3, 3] : [])
                    )
            }
            .shadow(color: fresh ? color.opacity(0.5) : .clear, radius: 6)
    }
}

private struct StepPanel: View {
    @Environment(CourseModel.self) private var app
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
                    .font(.system(size: 22, weight: .bold))
                    .monospacedDigit()
                Text(app.t("of \(total)", "de \(total)") + (bench.isAtEnd
                    ? (bench.run.error == nil ? app.t(" · complete tree", " · árvore completa") : app.t(" · stopped on error", " · parou no erro"))
                    : ""))
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondary)
            }
            Slider(
                value: Binding(get: { Double(bench.step) }, set: { bench.step = Int($0.rounded()) }),
                in: 0...Double(max(1, total - 1)),
                step: 1
            )
            .disabled(total < 2)
            HStack {
                ForEach(ticks(total), id: \.self) { n in
                    Text("\(n)").monospacedDigit()
                    if n != total { Spacer() }
                }
            }
            .font(.system(size: 11, weight: .medium, design: .monospaced))
            .foregroundStyle(Theme.secondary)
            if let event = bench.current {
                GuideText(html: event.message, size: 13, color: event.isError ? Theme.fail : Theme.prose, design: .default)
                    .frame(minHeight: 36, alignment: .topLeading)
            }
            Text(app.t(
                "Drag to rewind: the tree is rebuilt only up to the chosen step.",
                "Arraste para voltar no tempo: a árvore é remontada só até o passo escolhido."
            ))
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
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
        .controlSize(.small)
    }

    private func ticks(_ total: Int) -> [Int] {
        guard total > 4 else { return Array(1...max(1, total)) }
        let raw = [1, total / 4, total / 2, total * 3 / 4, total]
        return raw.reduce(into: []) { if $1 > ($0.last ?? 0) { $0.append($1) } }
    }
}

private struct RecipePanel: View {
    @Environment(CourseModel.self) private var app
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
            }
            Divider()
            row(app.t("^ associativity", "Associatividade de ^"), app.t("Which way 2 ^ 3 ^ 2 groups", "Para que lado 2 ^ 3 ^ 2 agrupa")) {
                Picker(app.t("^ associativity", "Associatividade de ^"), selection: $options.powerAssociatesRight) {
                    Text(app.t("Left", "Esquerda")).tag(false)
                    Text(app.t("Right", "Direita")).tag(true)
                }
                .pickerStyle(.segmented)
            }
            Divider()
            row("Lookahead", app.t("Tokens peeked before deciding", "Tokens espiados antes de decidir")) {
                HStack(spacing: 8) {
                    Text("\(options.lookahead)")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                    Stepper("Lookahead", value: $options.lookahead, in: 1...3)
                        .accessibilityValue("\(options.lookahead) tokens")
                }
            }
        }
        .controlSize(.small)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func row(_ title: String, _ detail: String, @ViewBuilder control: () -> some View) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail).font(.system(size: 11)).foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 8)
            control().labelsHidden().fixedSize()
        }
        .padding(.vertical, 10)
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
                    <p>The recipe changes the journey without changing the destination. Switch techniques and the final tree is identical; what changes is the order in which nodes are born. <a href="parsers://chapter/pratt">Pratt</a> and recursive descent build top-down; LR(1) builds the leaves first.</p>
                    """,
                    """
                    <p>A bancada é onde a gramática dos capítulos anteriores vira um parser de verdade. Escreva uma expressão, escolha a técnica e acompanhe cada decisão: o lexer corta o texto em tokens e o parser os pendura na árvore.</p>
                    <p>Repare que os parênteses somem. Eles existem na fila de tokens, mas na árvore a hierarquia já diz o que eles diziam: o que fica mais embaixo é calculado antes.</p>
                    <p>A receita muda o caminho sem mudar o destino. Troque a técnica e a árvore final é a mesma; o que muda é a ordem em que os nós nascem. <a href="parsers://chapter/pratt">Pratt</a> e a descida recursiva constroem de cima para baixo; LR(1) monta as folhas primeiro.</p>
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
        .scrollEdgeEffectStyle(.soft, for: .top)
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
            let args = node.children.compactMap { run.value(of: $0) }.map { format($0, language: lang) }
            let op = node.label == "−" ? "-" : node.label
            let gives = app.t("gives", "dá")
            parts.append(args.count == 1 ? "-\(args[0]) \(gives) \(format(v, language: lang))" : "\(args[0]) \(op) \(args[1]) \(gives) \(format(v, language: lang))")
        }
        visit(root)
        if parts.isEmpty {
            return app.t(
                "The tree is a single leaf: the value is \(format(total, language: lang)).",
                "A árvore é uma folha só: o valor é \(format(total, language: lang))."
            )
        }
        return app.t(
            "Evaluating climbs from leaves to root: " + parts.joined(separator: ", ") + ". The result is \(format(total, language: lang)).",
            "Avaliar é subir das folhas para a raiz: " + parts.joined(separator: ", ") + ". O resultado é \(format(total, language: lang))."
        )
    }
}
