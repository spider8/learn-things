import CodeUI
import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// Pacotes e módulos: quem fica pronto primeiro, e que versão entra.
enum PackageFigures: String, FigureGroup {
    case initOrder = "init-order"
    case versionSelection = "version-selection"

    var body: some View {
        switch self {
        case .initOrder: InitOrderFigure()
        case .versionSelection: VersionSelectionFigure()
        }
    }
}

// MARK: A ordem de preparo

private struct InitOrderFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var program = InitSketch.Program.chain

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Program", "Programa"), selection: $program, options: [
                (.chain, lang.t("three packages", "três pacotes")), (.dependent, lang.t("variable out of order", "variável fora de ordem")), (.cycle, lang.t("import cycle", "import em círculo")),
            ])
            InitOrderSteps(program: program).id(program)
        }
    }
}

private struct InitOrderSteps: View {
    typealias Place = InitSketch.Place

    private struct Step {
        /// Quantas linhas já rodaram.
        var done = 0
        /// Pacotes que esperam pelo que importam, e a linha que espera por outras.
        var waiting: Set<Int> = []
        var stuck: Place?
        var fails = false
        let note: String
    }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let program: InitSketch.Program

    var body: some View {
        let sketch = InitSketch(program, lang), order = sketch.order ?? [], steps = steps(sketch, order)
        FigureSteps(notes: steps.map(\.note)) { index in
            let step = steps[index]
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 24) {
                    column(sketch, order, step)
                    side(sketch, order, step).frame(width: 190 * scale.figureScale, alignment: .leading)
                }
                VStack(spacing: 14) {
                    column(sketch, order, step)
                    side(sketch, order, step)
                }
            }
        }
    }

    private func column(_ sketch: InitSketch, _ order: [Place], _ step: Step) -> some View {
        VStack(spacing: 0) {
            ForEach(sketch.packages.indices, id: \.self) { index in
                if index > 0 { link(lang.t("imports", "importa"), up: false, tint: Theme.secondary) }
                card(index, sketch, order, step)
            }
            if program == .cycle {
                link(lang.t("imports \(sketch.packages[2].imports!), up there", "importa \(sketch.packages[2].imports!), lá em cima"), up: true, tint: step.fails ? Theme.fail : Theme.secondary)
            }
        }
        .frame(width: 336 * scale.figureScale)
    }

    private func link(_ text: String, up: Bool, tint: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: up ? "arrow.turn.right.up" : "arrow.down").font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
            Text(text).font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
        }
        .foregroundStyle(tint)
        .padding(.vertical, 5)
    }

    private func card(_ index: Int, _ sketch: InitSketch, _ order: [Place], _ step: Step) -> some View {
        let package = sketch.packages[index], places = package.rows.indices.map { Place(package: index, row: $0) }
        let done = order.prefix(step.done), isReady = !order.isEmpty && places.allSatisfy(done.contains), isRunning = done.last.map(places.contains) ?? false
        let tint = step.fails && index > 0 ? Theme.fail : isReady ? Theme.pass : TokenPalette.identifier
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(verbatim: "package \(package.name)")
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(tint)
                Spacer(minLength: 6)
                Text(isReady ? lang.t("ready", "pronto") : isRunning ? lang.t("getting ready", "preparando") : step.waiting.contains(index) ? lang.t("waiting", "esperando") : " ")
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .medium)).foregroundStyle(isReady || isRunning ? tint : Theme.secondary)
            }
            .padding(.horizontal, 8)
            ForEach(package.rows.indices, id: \.self) { row(package.rows[$0], Place(package: index, row: $0), order, step) }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .tintedBox(tint, lit: isReady || isRunning || (step.fails && index > 0))
        .accessibilityElement(children: .contain)
    }

    private func row(_ row: InitSketch.Row, _ place: Place, _ order: [Place], _ step: Step) -> some View {
        let turn = order.firstIndex(of: place).map { $0 + 1 } ?? 0, ran = turn > 0 && turn <= step.done, isNow = turn == step.done && ran
        let s = scale.figureScale
        return HStack(spacing: 7) {
            Text(verbatim: ran ? "\(turn)" : "")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit())
                .foregroundStyle(isNow ? Theme.text : Theme.secondary)
                .frame(width: 18 * s, height: 18 * s)
                .background(Theme.pass.opacity(ran ? (isNow ? 0.45 : 0.18) : 0), in: Circle())
                .overlay(Circle().strokeBorder(ran ? Theme.pass.opacity(0.7) : Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: ran ? [] : [2, 2])))
            Text(verbatim: row.code)
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: isNow ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(ran || step.stuck == place ? Theme.text : Theme.secondary)
                .fixedSize()
            Spacer(minLength: 0)
            if step.stuck == place {
                Image(systemName: "hourglass").font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(Theme.warn)
                    .accessibilityLabel(lang.t("waiting", "esperando"))
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background((step.stuck == place ? Theme.warn : Theme.pass).opacity(isNow || step.stuck == place ? 0.16 : 0), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(row.code)
        .accessibilityValue(ran ? lang.t("ran in position \(turn)", "rodou na posição \(turn)") : lang.t("hasn't run", "ainda não rodou"))
    }

    // MARK: O que já vale, e a saída

    private func side(_ sketch: InitSketch, _ order: [Place], _ step: Step) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if order.isEmpty {
                FigureOutput(step.fails ? "import cycle\nnot allowed" : "\n", title: lang.t("Compiler", "Compilador"))
            } else {
                VStack(alignment: .leading, spacing: 6) { ForEach(variables(sketch, order), id: \.self) { value($0, sketch, order, step) } }
                let last = order.last!
                FigureOutput(step.done == order.count ? sketch.packages[last.package].rows[last.row].value : "")
            }
        }
    }

    /// Uma linha por variável, na ordem em que ficam prontas: o nome do pacote só entra onde há mais de um.
    private func variables(_ sketch: InitSketch, _ order: [Place]) -> [Place] {
        var seen: Set<String> = []
        return order.filter { place in sketch.packages[place.package].rows[place.row].variable.map { seen.insert("\(place.package) \($0)").inserted } ?? false }
    }

    private func value(_ place: Place, _ sketch: InitSketch, _ order: [Place], _ step: Step) -> some View {
        let package = sketch.packages[place.package], name = package.rows[place.row].variable!
        let last = order.prefix(step.done).last { $0.package == place.package && package.rows[$0.row].variable == name }
        let isNew = last != nil && last == order.prefix(step.done).last
        return HStack(spacing: 8) {
            Text(verbatim: package.name == "main" ? name : "\(package.name).\(name)")
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced)).foregroundStyle(Theme.secondary)
            Text(verbatim: last.map { package.rows[$0.row].value } ?? "–")
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(isNew ? TokenPalette.number : last == nil ? Theme.tertiary : Theme.text)
                .contentTransition(.numericText())
        }
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .combine)
    }

    // MARK: Os passos

    private func steps(_ sketch: InitSketch, _ order: [Place]) -> [Step] {
        let names = sketch.packages.map { "`\($0.name)`" }
        switch program {
        case .chain:
            let notes = [
                lang.t("\(names[2]) goes first, because it imports nobody. Its variable gets a value.", "O \(names[2]) vai primeiro, porque não importa ninguém. A variável dele recebe um valor."),
                lang.t("Still in \(names[2]): once its variables are set, its `init` runs. The package is ready.", "Ainda no \(names[2]): com as variáveis prontas, roda o `init` dele. O pacote está pronto."),
                lang.t("Now \(names[1]). It already reads 15, the value `init` left there, and not 10.", "Agora o \(names[1]). Ele já lê 15, o valor que o `init` deixou lá, e não 10."),
                lang.t("The `init` of \(names[1]) runs, and the second package is ready.", "Roda o `init` do \(names[1]), e o segundo pacote está pronto."),
                lang.t("\(names[0]) is the last to get ready, starting with its variable.", "O \(names[0]) é o último a se preparar, a começar pela variável."),
                lang.t("Even in \(names[0]), `init` comes before the `main` function.", "Até no \(names[0]), o `init` vem antes da função `main`."),
                lang.t("Only now does the `main` function start, with everything in place.", "Só agora a função `main` começa, com tudo no lugar."),
            ]
            return [Step(waiting: [0, 1], note: lang.t("\(names[0]) imports \(names[1]), which imports \(names[2]). Each one waits for whoever it imports.", "O \(names[0]) importa o \(names[1]), que importa o \(names[2]). Cada um espera por quem ele importa."))]
                + notes.enumerated().map { Step(done: $0.offset + 1, waiting: $0.offset < 2 ? [0, 1] : $0.offset < 4 ? [0] : [], note: $0.element) }
        case .dependent:
            let rows = sketch.packages[0].rows, name = rows.map { "`\($0.variable ?? "main")`" }
            let notes = [
                lang.t("\(name[1]) depends on nobody and gets its value.", "\(name[1]) não depende de ninguém e recebe o seu valor."),
                lang.t("\(name[0]) still needs \(name[2]), which goes next.", "\(name[0]) ainda precisa de \(name[2]), que vai em seguida."),
                lang.t("Now it does: 5 × 3 = 15, although it is the first line of the file.", "Agora sim: 5 × 3 = 15, embora seja a primeira linha do arquivo."),
                lang.t("With all the variables ready, `init` runs.", "Com todas as variáveis prontas, roda o `init`."),
                lang.t("And the `main` function starts.", "E a função `main` começa."),
            ]
            return [Step(stuck: Place(package: 0, row: 0), note: lang.t("\(name[0]) is declared first, but its value comes from the other two. It waits.", "\(name[0]) foi declarada primeiro, mas o valor dela vem das outras duas. Ela espera."))]
                + notes.enumerated().map { Step(done: $0.offset + 1, stuck: $0.offset < 2 ? Place(package: 0, row: 0) : nil, note: $0.element) }
        case .cycle:
            return [
                Step(waiting: [0], note: lang.t("\(names[0]) waits for \(names[1]).", "O \(names[0]) espera pelo \(names[1]).")),
                Step(waiting: [0, 1], note: lang.t("\(names[1]) waits for \(names[2]), which it imports.", "O \(names[1]) espera pelo \(names[2]), que ele importa.")),
                Step(waiting: [0, 1, 2], fails: true, note: lang.t("And \(names[2]) waits for \(names[1]). There is nowhere to start, and the compiler refuses the program.", "E o \(names[2]) espera pelo \(names[1]). Não há por onde começar, e o compilador recusa o programa.")),
            ]
        }
    }
}

// MARK: A versão escolhida

private struct VersionSelectionFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var asked = 3
    @State private var direct = false

    private static let other = 5, newest = 9
    private var asks: [Int] { [asked, Self.other] + (direct ? [Self.newest] : []) }
    private var chosen: Int { VersionSketch.chosen(asks) }

    var body: some View {
        VStack(spacing: 14) {
            FlowLayout(spacing: 14) {
                HStack(spacing: 8) {
                    Text(lang.t("\(report) asks for", "\(report) pede")).font(Theme.scaled(12, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                    FigurePicker(label: lang.t("Version \(report) asks for", "Versão que \(report) pede"), selection: $asked, options: [3, 5, 7].map { ($0, Self.version($0)) })
                }
                .fixedSize()
                Toggle(isOn: $direct) { Text(verbatim: "go get \(colors)@\(Self.version(Self.newest))").font(.system(size: 12, weight: .medium, design: .monospaced)) }
                    .toggleStyle(.button)
                    .controlSize(.small)
            }
            drawing
            FigureNote(note(asks, direct: direct), reserving: [false, true].flatMap { direct in [3, 5, 7].map { note([$0, Self.other] + (direct ? [Self.newest] : []), direct: direct) } }, lines: .center)
                .frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.45), value: asks)
    }

    private var report: String { lang.t("report", "relatorio") }
    private var chart: String { lang.t("chart", "grafico") }
    private var colors: String { lang.t("colors", "cores") }
    private static func version(_ minor: Int) -> String { "v1.\(minor).0" }

    private var drawing: some View {
        let s = scale.figureScale
        return GeometryReader { box in
            let width = box.size.width, module = CGSize(width: min(126 * s, width * 0.3), height: 48 * s), cell = CGSize(width: min(104 * s, width / 4 - 8), height: 58 * s)
            // Fora do centro, para a seta até a v1.9.0 não passar por trás de ninguém.
            let mine = CGPoint(x: width * 0.56, y: module.height / 2)
            let left = CGPoint(x: width * 0.15, y: 112 * s), right = CGPoint(x: width * 0.47, y: 112 * s)
            let row = 224 * s
            let place = { (minor: Int) in CGPoint(x: width * (0.125 + 0.25 * CGFloat(VersionSketch.published.firstIndex(of: minor)!)), y: row) }
            ZStack {
                arrow(mine, module, left, module, tint: Theme.secondary)
                arrow(mine, module, right, module, tint: Theme.secondary)
                if direct { arrow(mine, module, place(Self.newest), cell, tint: tint(Self.newest)).transition(.opacity) }
                arrow(left, module, place(asked), cell, tint: tint(asked))
                arrow(right, module, place(Self.other), cell, tint: tint(Self.other))
                label(lang.t("shop", "loja"), lang.t("your module", "o seu módulo"), size: module).position(mine)
                label(report, "v1.2.0", size: module).position(left)
                label(chart, "v1.0.0", size: module).position(right)
                ForEach(VersionSketch.published, id: \.self) { published($0, size: cell).position(place($0)) }
                Text(lang.t("the published versions of \(colors)", "as versões publicadas de \(colors)"))
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                    .position(x: width / 2, y: row + cell.height / 2 + 12 * s)
            }
        }
        .frame(maxWidth: 520 * s)
        .frame(height: 276 * s)
    }

    private func tint(_ minor: Int) -> Color { minor == chosen ? Theme.pass : Theme.warn }

    private func arrow(_ from: CGPoint, _ fromSize: CGSize, _ to: CGPoint, _ toSize: CGSize, tint: Color) -> some View {
        // Chega pela borda de cima, onde a caixa tem o número da versão.
        let end = CGPoint(x: to.x, y: to.y - toSize.height / 2 - 4)
        return StraightArrow(from: boxEdge(from, fromSize, toward: end, gap: 1), to: end)
            .stroke(tint, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            .accessibilityHidden(true)
    }

    private func label(_ name: String, _ detail: String, size: CGSize) -> some View {
        VStack(spacing: 1) {
            Text(verbatim: name).font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.text)
            Text(detail).font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.85)
        .padding(.horizontal, 4)
        .frame(width: size.width, height: size.height)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .tintedBox(TokenPalette.identifier)
        .accessibilityElement(children: .combine)
    }

    private func published(_ minor: Int, size: CGSize) -> some View {
        let isAsked = asks.contains(minor), isChosen = minor == chosen, tint = isAsked ? tint(minor) : Theme.tertiary
        return VStack(spacing: 2) {
            Text(verbatim: Self.version(minor))
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: isChosen ? .bold : .medium, design: .monospaced))
                .foregroundStyle(isAsked ? Theme.text : Theme.secondary)
            Text(isChosen ? lang.t("goes in", "entra") : isAsked ? lang.t("asked for", "pedida") : lang.t("nobody asked", "ninguém pediu"))
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .medium))
                .foregroundStyle(isAsked ? tint : Theme.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(width: size.width, height: size.height)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .tintedBox(tint, lit: isAsked, dashed: !isAsked)
        .accessibilityElement(children: .combine)
    }

    private func note(_ asks: [Int], direct: Bool) -> String {
        let first = Self.version(asks[0]), second = Self.version(Self.other), newest = Self.version(Self.newest)
        if direct {
            return lang.t("Now your own module asks for \(newest). It is the highest request, so it goes in, and the other two get a newer version than they asked for.",
                          "Agora o seu próprio módulo pede a \(newest). É o maior pedido, então ela entra, e os outros dois ficam com uma versão mais nova que a que pediram.")
        }
        if asks[0] == Self.other {
            return lang.t("Both ask for at least \(second), and that is the one that goes in. \(newest) exists, but nobody asked for it.", "Os dois pedem pelo menos a \(second), e é ela que entra. A \(newest) existe, mas ninguém pediu.")
        }
        return lang.t("`\(report)` asks for at least \(first), and `\(chart)`, at least \(second). The higher of the two goes in: \(Self.version(max(asks[0], Self.other))). \(newest) exists, but nobody asked for it.",
                      "O `\(report)` pede pelo menos a \(first), e o `\(chart)`, pelo menos a \(second). Entra a maior das duas: \(Self.version(max(asks[0], Self.other))). A \(newest) existe, mas ninguém pediu.")
    }
}
