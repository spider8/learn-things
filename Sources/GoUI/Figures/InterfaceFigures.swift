import CodeUI
import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// As duas metades de uma interface, e o que se faz com cada uma.
enum InterfaceFigures: String, FigureGroup {
    case pair = "interface-pair"
    case dispatch = "dynamic-dispatch"
    case typeSwitch = "type-switch"

    var body: some View {
        switch self {
        case .pair: InterfacePairFigure()
        case .dispatch: DispatchFigure()
        case .typeSwitch: TypeSwitchFigure()
        }
    }
}

// MARK: - Tipo e valor

private struct InterfacePairFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var chosen = InterfacePair.rectangle

    private var pair: InterfacePair { photographed.map { InterfacePair.allCases[min($0, 4)] } ?? chosen }

    var body: some View {
        VStack(spacing: 16) {
            SnippetChoice(selection: Binding(get: { pair }, set: { chosen = $0 }), options: InterfacePair.allCases.map { ($0, $0.statement(lang)) })
            FittedSketch(sketch: sketch, size: CGSize(width: 350, height: 74), spoken: note(pair))
                .environment(\.figureNote, note(pair))
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 7) {
                answer("f == nil", pair.isNil ? "true" : "false", tint: Theme.text)
                answer("fmt.Printf(\"%T\", f)", pair.type(lang) ?? "<nil>", tint: pair.type(lang) == nil ? Theme.text : GoInk.type)
                answer("f.Area()", pair.area ?? "panic: nil pointer dereference", tint: pair.area == nil ? Theme.fail : GoInk.value)
            }
            FigureNote(note(pair), reserving: InterfacePair.allCases.map(note), lines: .center).frame(maxWidth: 520)
        }
        .glides(pair)
    }

    private func answer(_ code: String, _ result: String, tint: Color) -> some View {
        GridRow {
            GoSnippet(code: code)
            Text(verbatim: result)
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(tint)
                .contentTransition(.opacity)
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ pair: InterfacePair) -> String {
        switch pair {
        case .empty: lang.t("Declared and nothing more: both halves are empty, and that is `nil`.", "Declarada e mais nada: as duas metades vazias, e isso é `nil`.")
        case .rectangle: lang.t("The first half says the type. The second points to a copy of the rectangle.", "A primeira metade diz o tipo. A segunda aponta para uma cópia do retângulo.")
        case .circle: lang.t("The same variable, another type inside.", "A mesma variável, outro tipo dentro.")
        case .nilPointer: lang.t("There is a type in the first half, so the interface is **not** `nil`, even with a `nil` pointer in the second.",
                                 "Há um tipo na primeira metade, então a interface **não** é `nil`, mesmo com um ponteiro `nil` na segunda.")
        case .cleared: lang.t("`nil` empties both halves, and it goes back to the start.", "O `nil` esvazia as duas metades, e ela volta ao começo.")
        }
    }

    private var sketch: Sketch {
        var sketch = Sketch()
        let type = pair.type(lang)
        sketch.labels = [
            .init(id: "f", text: "f", at: CGPoint(x: 8, y: 45), anchor: .center, tint: GoInk.function, size: 14, strong: true, mono: true),
            .init(id: "type-name", text: lang.t("type", "tipo"), at: CGPoint(x: 94, y: 12), anchor: .center, size: 11.5),
            .init(id: "value-name", text: lang.t("value", "valor"), at: CGPoint(x: 202, y: 12), anchor: .center, size: 11.5),
        ]
        sketch.boxes = [.init(id: "box", rect: CGRect(x: 20, y: 0, width: 220, height: 74), look: pair.isNil ? .hollow : .plain)]
        sketch.cells = [
            .init(id: "type", text: type ?? "nil", rect: CGRect(x: 28, y: 24, width: 132, height: 40), tint: GoInk.type, look: type == nil ? .hollow : pair == .nilPointer ? .lit : .plain, size: 12.5),
            .init(id: "value", text: pair.value == nil ? "nil" : "", rect: CGRect(x: 166, y: 24, width: 66, height: 40), tint: GoInk.pointer, look: pair.value == nil ? .hollow : .plain, size: 12.5),
        ]
        if let value = pair.value {
            sketch.wires = [.init(id: "wire", from: CGPoint(x: 199, y: 44), to: CGPoint(x: 273, y: 44), tail: true)]
            sketch.cells.append(.init(id: "data", text: value, rect: CGRect(x: 276, y: 26, width: 72, height: 36), size: 14))
        }
        return sketch
    }
}

// MARK: - A tabela

private struct DispatchFigure: View {
    @Environment(\.appLanguage) private var lang

    private struct Step {
        let line: Int
        /// 0 para o retângulo, 1 para o círculo; nulo fora do laço.
        var shape: Int?
        /// Até onde a chamada chegou: 0 o par, 1 a tabela, 2 o código, 3 o receptor, 4 o resultado.
        var stage = 0
        let total: String
        let note: String
    }

    private var steps: [Step] {
        let rectangle = lang.t("Rectangle", "Retangulo"), circle = lang.t("Circle", "Circulo")
        return [
            Step(line: 3, shape: 0, total: "0", note: lang.t("First iteration: `f` receives the pair of the rectangle.", "Primeira volta: `f` recebe o par do retângulo.")),
            Step(line: 4, shape: 0, stage: 1, total: "0", note: lang.t("The first half points to the table of this pair, `Shape` and `\(rectangle)`.", "A primeira metade aponta para a tabela deste par, `Forma` e `\(rectangle)`.")),
            Step(line: 4, shape: 0, stage: 2, total: "0", note: lang.t("In the `Area` line of the table is the address of the code to call.", "Na linha `Area` da tabela está o endereço do código a chamar.")),
            Step(line: 4, shape: 0, stage: 3, total: "0", note: lang.t("The second half brings the value, which goes in as the receiver.", "A segunda metade traz o valor, que entra como receptor.")),
            Step(line: 4, shape: 0, stage: 4, total: "10", note: lang.t("The method returns 10.", "O método devolve 10.")),
            Step(line: 3, shape: 1, total: "10", note: lang.t("Second iteration: `f` receives another pair.", "Segunda volta: `f` recebe outro par.")),
            Step(line: 4, shape: 1, stage: 3, total: "10", note: lang.t("The same line of code, another table: now `\(circle).Area` runs.", "A mesma linha de código, outra tabela: agora roda `\(circle).Area`.")),
            Step(line: 4, shape: 1, stage: 4, total: "13.14", note: lang.t("It returns 3.14, and the total goes to 13.14.", "Ele devolve 3.14, e o total vai a 13.14.")),
        ]
    }

    var body: some View {
        let steps = steps
        FigureSteps(notes: steps.map(\.note)) { index in
            SketchStage(program: Dispatch.program(lang).code, line: steps[index].line, sketch: sketch(steps[index]), size: CGSize(width: 350, height: 232), spoken: steps[index].note)
        }
    }

    private func sketch(_ step: Step) -> Sketch {
        var sketch = Sketch()
        let shape = step.shape ?? 0, stage = step.stage
        // A variável do laço.
        sketch.labels.append(.init(id: "f", text: "f", at: CGPoint(x: 8, y: 33), anchor: .center, tint: GoInk.function, size: 14, strong: true, mono: true))
        sketch.boxes.append(.init(id: "pair", rect: CGRect(x: 20, y: 0, width: 156, height: 54), look: stage == 0 ? .lit : .plain))
        for (i, name) in [lang.t("table", "tabela"), lang.t("value", "valor")].enumerated() {
            let x = 26 + CGFloat(i) * 74
            sketch.labels.append(.init(id: "half-\(i)", text: name, at: CGPoint(x: x + 35, y: 10), anchor: .center, size: 11))
            sketch.cells.append(.init(id: "half-\(i)", text: "", rect: CGRect(x: x, y: 19, width: 70, height: 28), tint: GoInk.pointer))
        }
        sketch.cells.append(.init(id: "data", text: shape == 0 ? "{2 5}" : "{1}", rect: CGRect(x: 206, y: 19, width: 60, height: 28), look: stage == 3 ? .lit : .plain))
        sketch.wires.append(.init(id: "to-data", from: CGPoint(x: 134, y: 33), to: CGPoint(x: 203, y: 33), look: stage == 3 ? .lit : .plain, tail: true))
        sketch.labels.append(.init(id: "total", text: "total \(step.total)", at: CGPoint(x: 350, y: 33), anchor: .trailing, tint: stage == 4 ? GoInk.now : Theme.secondary, size: 12, strong: true, mono: true))

        // Uma tabela por par de interface e tipo, e o código de cada método.
        let types = [lang.t("Rectangle", "Retangulo"), lang.t("Circle", "Circulo")]
        let bodies = [lang.t("r.Width * r.Height", "r.Largura * r.Altura"), lang.t("3.14 * c.Radius²", "3.14 * c.Raio²")]
        let receivers = ["r = {2 5}", "c = {1}"], results = ["10", "3.14"]
        for i in 0...1 {
            let x = CGFloat(i) * 180, on = i == shape
            sketch.boxes.append(.init(id: "table-\(i)", rect: CGRect(x: x, y: 84, width: 170, height: 58), look: on ? (stage == 1 ? .lit : .plain) : .dim, title: "\(lang.t("Shape", "Forma")) · \(types[i])"))
            sketch.cells.append(.init(id: "method-\(i)", text: "Area", rect: CGRect(x: x + 8, y: 106, width: 154, height: 28), tint: GoInk.function, look: on ? (stage == 2 ? .lit : .plain) : .dim, size: 12, alignment: .leading))
            sketch.boxes.append(.init(id: "code-\(i)", rect: CGRect(x: x, y: 166, width: 170, height: 66), tint: GoInk.function, look: on ? (stage >= 3 ? .lit : .plain) : .dim, title: "\(types[i]).Area", titleTint: GoInk.function))
            sketch.labels.append(.init(id: "body-\(i)", text: bodies[i], at: CGPoint(x: x + 9, y: 197), anchor: .leading, tint: on ? Theme.text : Theme.tertiary, size: 11.5, mono: true))
            sketch.labels.append(.init(id: "receiver-\(i)", text: on && stage == 3 ? receivers[i] : on && stage == 4 ? lang.t("returns \(results[i])", "devolve \(results[i])") : " ", at: CGPoint(x: x + 9, y: 216), anchor: .leading, tint: GoInk.now, size: 11.5, strong: true, mono: true))
            sketch.wires.append(.init(id: "to-code-\(i)", from: CGPoint(x: x + 140, y: 120), to: CGPoint(x: x + 140, y: 164), look: on ? (stage == 2 ? .lit : .plain) : .dim, tail: true))
        }
        if stage > 0 || step.shape != nil {
            sketch.wires.append(.init(id: "to-table", from: CGPoint(x: 61, y: 33), to: CGPoint(x: CGFloat(shape) * 180 + 61, y: 82), look: stage == 1 ? .lit : .plain, bend: .down, tail: true))
        }
        return sketch
    }
}

// MARK: - switch de tipos

private struct TypeSwitchFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureStep) private var photographed
    @State private var chosen = TypeSwitch.int

    private var value: TypeSwitch { photographed.map { TypeSwitch.allCases[min($0, 5)] } ?? chosen }

    var body: some View {
        VStack(spacing: 14) {
            SnippetChoice(selection: Binding(get: { value }, set: { chosen = $0 }), options: TypeSwitch.allCases.map { ($0, $0.argument(lang)) })
            CodeStage(TypeSwitch.code(lang), line: value.line) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        FigureNote(lang.t("in there, `x` is", "lá dentro, `x` é"), color: Theme.text).fixedSize()
                        ValueChip(name: "x", value: value.staticType, tint: value.staticType == "any" ? GoInk.now : GoInk.type)
                    }
                    ZStack(alignment: .topLeading) {
                        ForEach(TypeSwitch.allCases, id: \.self) { FigureOutput($0.result(lang)).hidden().accessibilityHidden(true) }
                        FigureOutput(value.result(lang))
                    }
                }
            }
            FigureNote(note(value), reserving: TypeSwitch.allCases.map(note), lines: .center).frame(maxWidth: 520)
        }
        .glides(value, over: 0.3)
    }

    private func note(_ value: TypeSwitch) -> String {
        switch value {
        case .int: lang.t("One type in the `case`: `x` is an `int`, and you can do math with it.", "Um tipo só no `case`: `x` é um `int`, e dá para fazer conta com ele.")
        case .string: lang.t("Here `x` is a `string`, and `len(x)` is allowed.", "Aqui `x` é uma `string`, e o `len(x)` pode.")
        case .float, .bool: lang.t("Two types in the same `case`: the compiler doesn't know which one arrived, and `x` stays `any`.", "Dois tipos no mesmo `case`: o compilador não sabe qual chegou, e `x` continua `any`.")
        case .nil: lang.t("Both halves empty: no type matches, and it falls into `default`. A `case nil` would catch it.", "As duas metades vazias: nenhum tipo bate, e ele cai no `default`. Um `case nil` o pegaria.")
        case .function: lang.t("A function has a type too, `func(any) string`, which nobody listed.", "Uma função também tem tipo, `func(any) string`, que ninguém listou.")
        }
    }
}
