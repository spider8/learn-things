import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// O que uma closure guarda, e quem puxa os itens de um iterador.
enum ClosureFigures: String, FigureGroup {
    case capture = "closure-capture"
    case pull = "iterator-pull"

    var body: some View {
        switch self {
        case .capture: CaptureFigure()
        case .pull: PullFigure()
        }
    }
}

// MARK: A closure é uma struct

/// Cinco closures sobre as mesmas duas variáveis: o campo que cada uma guarda e como pode ser chamada.
nonisolated enum Capture: String, CaseIterable, Sendable {
    case nothing, reads, changes, consumes, moves

    enum Field: Sendable { case shared, exclusive, owned }
    /// Do mais exigente ao menos: quem é `Fn` serve também de `FnMut` e de `FnOnce`.
    enum Call: Int, CaseIterable, Sendable {
        case fn, fnMut, fnOnce
        var name: String { ["Fn", "FnMut", "FnOnce"][rawValue] }
    }

    func body(_ lang: AppLanguage) -> String {
        let name = lang.t("name", "nome"), clicks = lang.t("clicks", "cliques")
        return switch self {
        case .nothing: "|x: i32| x + 1"
        case .reads: "|| \(name).len()"
        case .changes: "|| \(clicks) += 1"
        case .consumes: "|| \(name)"
        case .moves: "move || \(name).len()"
        }
    }

    var field: Field? {
        switch self {
        case .nothing: nil
        case .reads: .shared
        case .changes: .exclusive
        case .consumes, .moves: .owned
        }
    }

    /// Em 64 bits: uma referência são 8 bytes, e um `String`, 24.
    var bytes: Int {
        switch field {
        case nil: 0
        case .shared, .exclusive: 8
        case .owned: 24
        }
    }

    var call: Call {
        switch self {
        case .nothing, .reads, .moves: .fn
        case .changes: .fnMut
        case .consumes: .fnOnce
        }
    }
}

private struct CaptureFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @Namespace private var value
    @State private var capture = Capture.reads

    private var name: String { lang.t("name", "nome") }
    private var clicks: String { lang.t("clicks", "cliques") }
    private var moved: Bool { capture.field == .owned }

    var body: some View {
        VStack(spacing: 16) {
            FigurePicker(label: "Closure", selection: $capture, options: Capture.allCases.map { ($0, $0.body(lang)) })
            HStack(alignment: .top, spacing: 44 * scale.figureScale) {
                variables
                closure
            }
            .links(link)
            calls
            FigureNote(note(capture), reserving: Capture.allCases.map(note), lines: .center).frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.4), value: capture)
    }

    private var link: [FigureLink] {
        switch capture.field {
        case .shared: [FigureLink("field", to: "name", tint: RoleInk.shared, route: .back)]
        case .exclusive: [FigureLink("field", to: "clicks", tint: RoleInk.exclusive, route: .back)]
        default: []
        }
    }

    private var variables: some View {
        NamedBox("main") {
            VStack(alignment: .leading, spacing: 6) {
                row(name) {
                    if moved { Caption(lang.t("moved", "movido"), size: 12, color: Theme.warn) } else { text }
                }
                .linkEnd("name")
                row(clicks) { FieldChip("0", tint: RoleInk.value) }
                    .linkEnd("clicks")
            }
        }
    }

    private var text: some View {
        FieldChip("\"Ana\"", tint: RoleInk.owner, lit: moved).matchedGeometryEffect(id: "text", in: value)
    }

    private func row(_ name: String, @ViewBuilder value: () -> some View) -> some View {
        HStack(spacing: 6) {
            Mono(name, size: 12).frame(width: 52 * scale.figureScale, alignment: .leading)
            value()
        }
        .frame(width: 122 * scale.figureScale, height: 28 * scale.figureScale, alignment: .leading)
    }

    private var closure: some View {
        NamedBox("closure", detail: lang.many(capture.bytes, "byte", "bytes", "byte", "bytes"), tint: RoleInk.owner) {
            ZStack(alignment: .topLeading) {
                Color.clear.frame(width: 122 * scale.figureScale, height: 62 * scale.figureScale)
                switch capture.field {
                case nil: Caption(lang.t("no field", "nenhum campo"), size: 12).padding(.top, 6)
                case .shared: fieldRow(name) { FieldChip("&String", tint: RoleInk.shared, lit: true) }
                case .exclusive: fieldRow(clicks) { FieldChip("&mut", tint: RoleInk.exclusive, lit: true) }
                case .owned: fieldRow(name) { text }
                }
            }
        }
    }

    private func fieldRow(_ name: String, @ViewBuilder value: () -> some View) -> some View {
        row(name, value: value).linkEnd("field")
    }

    /// As três traits, da que mais exige da closure à que menos exige.
    private var calls: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(Capture.Call.allCases, id: \.self) { call in
                let fits = capture.call.rawValue <= call.rawValue
                VStack(spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: fits ? "checkmark.circle.fill" : "xmark.circle").font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(fits ? Theme.pass : Theme.tertiary)
                        Mono(call.name, color: fits ? Theme.text : Theme.secondary, weight: .semibold)
                    }
                    Caption(explain(call), size: 10.5).multilineTextAlignment(.center)
                }
                .frame(width: 108 * scale.figureScale)
                .padding(.vertical, 6)
                .background(fits ? Theme.pass.opacity(0.1) : .clear, in: RoundedRectangle(cornerRadius: Theme.rowRadius))
                .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius).strokeBorder(fits ? Theme.pass.opacity(0.5) : Theme.hairline))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(call.name): \(fits ? lang.t("yes", "sim") : lang.t("no", "não"))")
            }
        }
    }

    private func explain(_ call: Capture.Call) -> String {
        switch call {
        case .fn: lang.t("many times,\nchanging nothing", "várias vezes,\nsem alterar nada")
        case .fnMut: lang.t("many times,\nit may change", "várias vezes,\npode alterar")
        case .fnOnce: lang.t("at least once,\nit may consume", "ao menos uma vez,\npode consumir")
        }
    }

    private func note(_ capture: Capture) -> String {
        switch capture {
        case .nothing: lang.t("It uses nothing from outside. The struct has no fields and takes 0 bytes.", "Ela não usa nada de fora. A struct não tem campos e ocupa 0 bytes.")
        case .reads: lang.t("The body only reads, so a `&` is enough. `\(name)` is still in `main`, borrowed.", "O corpo só lê, e um `&` basta. `\(name)` continua no `main`, emprestado.")
        case .changes: lang.t("The body changes `\(clicks)`: the field is a `&mut`, and nobody else touches the variable while the closure is in use.",
                              "O corpo altera `\(clicks)`: o campo é um `&mut`, e ninguém mais mexe na variável enquanto a closure está em uso.")
        case .consumes: lang.t("The body gives `\(name)` away, so the closure needs to own it. On a second call there would be nothing left to give.",
                               "O corpo entrega `\(name)`, e por isso a closure precisa ser a dona. Numa segunda chamada não haveria mais o que entregar.")
        case .moves: lang.t("`move` changed how it captures: the whole `String` went in. What the body does is still only reading, and so it is still `Fn`.",
                            "O `move` mudou como ela captura: o `String` inteiro entrou. O que o corpo faz continua sendo só ler, e ela continua `Fn`.")
        }
    }
}

// MARK: Quem puxa os itens

/// `v.iter().filter(par).map(x * 10).take(2).collect()` sobre 1 a 6, um pedido de cada vez, e o mesmo
/// com um laço para cada etapa.
nonisolated struct PullRun: Sendable {
    enum Mode: String, CaseIterable, Sendable { case lazy, eager }
    enum Station: Int, CaseIterable, Sendable { case iter, filter, map, take, collect }

    struct Step: Sendable {
        /// O pedido que sobe, de quem pede a quem responde.
        var ask: (from: Station, to: Station)?
        /// O item que está andando e onde ele está.
        var item: (value: Int, at: Station, rejected: Bool)?
        /// Quantos itens da origem já saíram.
        var visited = 0
        var filtered = 0
        var mapped = 0
        /// Só no jeito de um laço por etapa: a lista que cada um monta.
        var lists: [Station: [Int]] = [:]
        var result: [Int] = []
        let note: String
    }

    static let source = Array(1...6)
    static let wanted = 2
    static func keeps(_ x: Int) -> Bool { x % 2 == 0 }
    static func changes(_ x: Int) -> Int { x * 10 }

    let steps: [Step]
    /// As chamadas às closures, na ordem.
    let calls: [String]

    init(_ mode: Mode, _ lang: AppLanguage) {
        var steps: [Step] = [], calls: [String] = []
        switch mode {
        case .lazy:
            steps.append(Step(note: lang.t("The four adapters are set up, and no closure has run. Everyone waits for a request.",
                                           "Os quatro adaptadores estão montados, e nenhuma closure rodou. Todos esperam um pedido.")))
            var visited = 0, filtered = 0, mapped = 0, result: [Int] = []
            func add(ask: (Station, Station)? = nil, item: (Int, Station, Bool)? = nil, _ note: String) {
                steps.append(Step(ask: ask, item: item, visited: visited, filtered: filtered, mapped: mapped, result: result, note: note))
            }
            while result.count < Self.wanted {
                add(ask: (.collect, .iter), result.isEmpty
                    ? lang.t("`collect` asks for an item. The request goes up from one to the next until it reaches the list.", "O `collect` pede um item. O pedido sobe de um para o outro até chegar à lista.")
                    : lang.t("There is still room, and `collect` asks for another one.", "Ainda cabe, e o `collect` pede outro."))
                while true {
                    let x = Self.source[visited]
                    visited += 1; filtered += 1
                    calls.append("filter \(x)")
                    if Self.keeps(x) {
                        add(item: (x, .filter, false), lang.t("\(x) is even, and `filter` lets it through.", "\(x) é par, e o `filter` o deixa passar."))
                        mapped += 1
                        calls.append("map \(x)")
                        add(item: (Self.changes(x), .map, false), lang.t("`map` turns \(x) into \(Self.changes(x)), before anyone looks at the next item.", "O `map` faz de \(x) um \(Self.changes(x)), antes de alguém olhar o item seguinte."))
                        result.append(Self.changes(x))
                        add(item: (Self.changes(x), .collect, false), lang.t("`take` counts \(result.count) of \(Self.wanted), and the item goes into the final list.", "O `take` conta \(result.count) de \(Self.wanted), e o item entra na lista final."))
                        break
                    }
                    add(item: (x, .filter, true), lang.t("\(x) is odd: `filter` drops it and asks for another one by itself. `map` never sees it.", "\(x) é ímpar: o `filter` o descarta e pede outro por conta própria. O `map` nem o vê."))
                }
            }
            add(ask: (.collect, .take), lang.t("`collect` asks again, and `take` answers `None` without asking anyone. 5 and 6 were never visited.",
                                               "O `collect` pede de novo, e o `take` responde `None` sem perguntar a ninguém. O 5 e o 6 nunca foram visitados."))
        case .eager:
            let kept = Self.source.filter(Self.keeps), changed = kept.map(Self.changes), result = Array(changed.prefix(Self.wanted))
            calls = Self.source.map { "filter \($0)" } + kept.map { "map \($0)" }
            steps = [
                Step(note: lang.t("Now each stage is a `for` of its own, which finishes before the next one starts.", "Agora cada etapa é um `for` próprio, que termina antes de o seguinte começar.")),
                Step(visited: 6, filtered: 6, lists: [.filter: kept], note: lang.t("The first `for` goes through all six and builds a list with the even ones.", "O primeiro `for` percorre os seis e monta uma lista com os pares.")),
                Step(visited: 6, filtered: 6, mapped: 3, lists: [.filter: kept, .map: changed], note: lang.t("The second one goes through that list and builds another. 60 will never be used.", "O segundo percorre essa lista e monta outra. O 60 nunca será usado.")),
                Step(visited: 6, filtered: 6, mapped: 3, lists: [.filter: kept, .map: changed], result: result,
                     note: lang.t("The last one takes two items. The same result cost 9 closure calls instead of 6, and two lists thrown away.", "O último pega dois itens. O mesmo resultado custou 9 chamadas de closure em vez de 6, e duas listas jogadas fora.")),
            ]
        }
        self.steps = steps
        self.calls = calls
    }
}

private struct PullFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var mode = PullRun.Mode.lazy

    var body: some View {
        let run = PullRun(mode, lang)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Way", "Jeito"), selection: $mode, options: [
                (.lazy, lang.t("Iterator chain", "Encadeamento")), (.eager, lang.t("One for per stage", "Um for por etapa")),
            ])
            FigureSteps(notes: run.steps.map(\.note)) { PullStage(step: run.steps[$0], isLast: $0 == run.steps.count - 1) }
                .id(mode)
        }
    }
}

private struct PullStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @Namespace private var token
    let step: PullRun.Step
    let isLast: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(PullRun.Station.allCases, id: \.self) { row($0) }
        }
        .links(step.ask.map { [FigureLink("slot\($0.from.rawValue)", to: "slot\($0.to.rawValue)", tint: accent, route: .up, id: "ask")] } ?? [])
    }

    private func row(_ station: PullRun.Station) -> some View {
        let s = scale.figureScale, asked = isAsked(station), here = step.item?.at == station
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Mono(name(station), size: 12.5, color: asked || here ? accent : Theme.text, weight: .semibold)
                if let detail = detail(station) { Mono(detail, size: 10.5, color: Theme.secondary) }
            }
            .frame(width: 108 * s, alignment: .leading)
            HStack(spacing: 4) { content(station) }
                .frame(width: 160 * s, height: 30 * s, alignment: station == .iter || station == .collect ? .leading : .center)
                // A seta do pedido passa pelo meio desta coluna.
                .background { Color.clear.frame(width: 2, height: 26 * s).linkEnd("slot\(station.rawValue)") }
            Mono(count(station) ?? "", size: 11.5, color: Theme.secondary).contentTransition(.numericText())
                .frame(width: 34 * s, alignment: .trailing)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(here || asked ? accent.opacity(0.1) : Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius))
        .accessibilityElement(children: .combine)
    }

    private func isAsked(_ station: PullRun.Station) -> Bool {
        step.ask.map { ($0.to.rawValue...$0.from.rawValue).contains(station.rawValue) } ?? false
    }

    private func name(_ station: PullRun.Station) -> String {
        ["iter", "filter", "map", "take", "collect"][station.rawValue]
    }

    private func detail(_ station: PullRun.Station) -> String? {
        switch station {
        case .iter, .collect: nil
        case .filter: "x % 2 == 0"
        case .map: "x * 10"
        case .take: "\(min(step.result.count, PullRun.wanted)) \(lang.t("of", "de")) \(PullRun.wanted)"
        }
    }

    private func count(_ station: PullRun.Station) -> String? {
        switch station {
        case .filter: "\(step.filtered)×"
        case .map: "\(step.mapped)×"
        default: nil
        }
    }

    @ViewBuilder private func content(_ station: PullRun.Station) -> some View {
        switch station {
        case .iter:
            ForEach(Array(PullRun.source.enumerated()), id: \.offset) { index, value in
                let gone = index < step.visited
                Mono("\(value)", color: gone ? Theme.tertiary : Theme.text, weight: .semibold)
                    .frame(width: 22 * scale.figureScale, height: 24 * scale.figureScale)
                    .background(RoleInk.value.opacity(gone ? 0.04 : 0.16), in: RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(RoleInk.value.opacity(gone ? 0.25 : 0.6), style: StrokeStyle(lineWidth: 1, dash: isLast && !gone ? [3, 3] : [])))
            }
        case .collect:
            Mono("[", color: Theme.secondary)
            ForEach(step.result, id: \.self) { value in
                if step.item?.at == .collect, value == step.result.last { chip(value).matchedGeometryEffect(id: "token", in: token) } else { chip(value) }
            }
            Mono("]", color: Theme.secondary)
        default:
            if let list = step.lists[station] {
                ForEach(list, id: \.self) { FieldChip("\($0)", tint: Theme.warn) }
            } else if let item = step.item, item.at == station {
                chip(item.value, rejected: item.rejected).matchedGeometryEffect(id: "token", in: token)
            }
        }
    }

    private func chip(_ value: Int, rejected: Bool = false) -> some View {
        HStack(spacing: 5) {
            FieldChip("\(value)", tint: rejected ? Theme.fail : RoleInk.value, lit: true)
            if rejected { Image(systemName: "xmark").font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .bold)).foregroundStyle(Theme.fail).accessibilityLabel(lang.t("rejected", "recusado")) }
        }
    }
}
