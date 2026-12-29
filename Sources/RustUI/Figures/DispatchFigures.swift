import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// A tabela que um `dyn` leva junto e o caminho da chamada por ela.
enum DispatchFigures: String, FigureGroup {
    case vtable = "vtable-dispatch"

    var body: some View {
        switch self {
        case .vtable: VtableFigure()
        }
    }
}

/// Uma forma do capítulo atrás de um `Box<dyn Forma>`, com a tabela do tipo dela.
nonisolated struct DynShape: Identifiable, Sendable {
    struct Row: Sendable {
        let name: String
        let value: String
        /// A linha guarda o endereço de uma função do tipo.
        let isMethod: Bool
    }

    let variable: String
    let type: String
    let field: Double
    let formula: String
    let result: String
    let rows: [Row]
    var id: String { variable }

    static func all(_ lang: AppLanguage) -> [DynShape] {
        let (square, circle, name) = (lang.t("Square", "Quadrado"), lang.t("Circle", "Circulo"), lang.t("name", "nome"))
        return [("a", square, 3.0, "self.0 * self.0"), ("b", circle, 2.0, "PI * self.0 * self.0")].map { variable, type, field, formula in
            DynShape(variable: variable, type: type, field: field, formula: formula, result: variable == "a" ? "9.00" : "12.57", rows: [
                // Nenhum dos dois tem o que descartar, e a entrada fica vazia.
                Row(name: "drop", value: "0", isMethod: false),
                Row(name: lang.t("size", "tamanho"), value: "8", isMethod: false),
                Row(name: lang.t("alignment", "alinhamento"), value: "8", isMethod: false),
                Row(name: name, value: "\(type)::\(name)", isMethod: true),
                Row(name: "area", value: "\(type)::area", isMethod: true),
            ])
        }
    }
}

private struct VtableFigure: View {
    private enum Call: Hashable { case a, b, generic }

    @Environment(\.appLanguage) private var lang
    @State private var call = Call.b

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Call", "Chamada"), selection: $call, options: [
                (.a, "a.area()"), (.b, "b.area()"), (.generic, lang.t("generic", "genérico")),
            ])
            FigureSteps(notes: notes, start: 0) { step in
                VtableStage(shapes: DynShape.all(lang), called: call == .a ? 0 : 1, generic: call == .generic, step: step)
            }
            .id(call == .generic)
        }
    }

    private var notes: [String] {
        let shape = DynShape.all(lang)[call == .a ? 0 : 1], name = shape.variable
        if call == .generic {
            return [
                lang.t("Now the type is in the signature: `fn show<T: Shape>(item: &T)`. For `show(&Circle(2.0))` the compiler generates a copy of the function just for `Circle`.",
                       "Agora o tipo está na assinatura: `fn mostrar<T: Forma>(item: &T)`. Para `mostrar(&Circulo(2.0))` o compilador gera uma cópia da função só para `Circulo`."),
                lang.t("In that copy, `item.area()` is already the address of `Circle::area`. No table is read, and the compiler can even paste the body right there.",
                       "Nessa cópia, `item.area()` já é o endereço de `Circulo::area`. Nenhuma tabela é lida, e o compilador pode até colar o corpo ali mesmo."),
            ]
        }
        return [
            lang.t("`\(name)` is a `Box<dyn Shape>`: two words. Whoever calls `\(name).area()` doesn't know which type is behind it.",
                   "`\(name)` é um `Box<dyn Forma>`: duas palavras. Quem chama `\(name).area()` não sabe que tipo está atrás dele."),
            lang.t("So the call reads the second word, which leads to the table of the type.", "Então a chamada lê a segunda palavra, que leva à tabela do tipo."),
            lang.t("The compiler knows which row holds `area`: it is the same one in every table of `Shape`.", "O compilador sabe em que linha está `area`: é a mesma em todas as tabelas de `Forma`."),
            lang.t("The row has an address, and the call jumps to it with the first word as `&self`. The result is \(shape.result).",
                   "A linha tem um endereço, e a chamada salta para ele com a primeira palavra como `&self`. O resultado é \(shape.result)."),
        ]
    }
}

private struct VtableStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    let shapes: [DynShape]
    let called: Int
    let generic: Bool
    let step: Int

    private var shape: DynShape { shapes[called] }
    private var tableLit: Bool { !generic && step >= 1 }
    private var rowLit: Bool { !generic && step >= 2 }
    private var running: Bool { step == (generic ? 1 : 3) }

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 24 * s) {
            HStack(alignment: .top, spacing: 14 * s) {
                ForEach(Array(shapes.enumerated()), id: \.element.id) { index, item in column(item, on: index == called) }
            }
            function
        }
        .links(links)
    }

    private var links: [FigureLink] {
        var links = shapes.enumerated().map { index, item in
            FigureLink("\(item.variable).data", to: "\(item.variable).value", tint: index == called ? RoleInk.value : Theme.tertiary, route: .down)
        }
        if !generic {
            links += shapes.enumerated().map { index, item in
                FigureLink("\(item.variable).vtable", to: "\(item.variable).table", tint: index == called && tableLit ? accent : Theme.tertiary, dashed: index != called, route: .down)
            }
        }
        if running { links.append(FigureLink(generic ? "copy" : "\(shape.variable).area", to: "function", tint: accent, route: .down, id: "jump")) }
        return links
    }

    private func column(_ item: DynShape, on: Bool) -> some View {
        let s = scale.figureScale, fade = generic || !on
        return VStack(alignment: .leading, spacing: 22 * s) {
            NamedBox(item.variable, detail: generic && on ? "&\(item.type)" : "Box<dyn \(lang.t("Shape", "Forma"))>", tint: on ? RoleInk.owner : nil) {
                HStack(spacing: 5) {
                    FieldChip(lang.t("data", "dados"), tint: RoleInk.value, lit: on && (running || step == 0), width: 62).linkEnd("\(item.variable).data")
                    if !(generic && on) {
                        FieldChip("vtable", tint: accent, lit: on && step < 2, width: 62).linkEnd("\(item.variable).vtable")
                    }
                }
                .frame(width: 144 * s, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 14 * s) {
                HStack(spacing: 4) {
                    FieldChip(String(format: "%.1f", item.field), tint: RoleInk.value, lit: on && running, width: 62).linkEnd("\(item.variable).value")
                    Caption(generic && on ? lang.t("stack", "pilha") : "heap", size: 10.5)
                }
                .padding(.leading, 10)
                table(item, on: on && !generic).opacity(generic && on ? 0 : fade ? 0.5 : 1)
                    .overlay(alignment: .top) { if generic, on { copy(item) } }
                    // A seta desce reta da segunda palavra, sem cruzar o valor.
                    .overlay(alignment: .topLeading) { Color.clear.frame(width: 62 * s, height: 1).linkEnd("\(item.variable).table").padding(.leading, 15 + 62 * s) }
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// A cópia que o compilador gera de `mostrar` para um tipo só: o endereço já está escrito nela.
    private func copy(_ item: DynShape) -> some View {
        let s = scale.figureScale
        return NamedBox("\(lang.t("show", "mostrar"))::<\(item.type)>", tint: accent) {
            HStack(spacing: 5) {
                Caption(lang.t("calls", "chama"))
                Mono("\(item.type)::area", color: accent, weight: .semibold)
            }
            .frame(width: 144 * s, height: 24 * s, alignment: .leading)
        }
        .linkEnd("copy")
    }

    private func table(_ item: DynShape, on: Bool) -> some View {
        let s = scale.figureScale
        return NamedBox("vtable", detail: item.type, tint: on && tableLit ? accent : nil) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(item.rows, id: \.name) { row in
                    let lit = on && rowLit && row.name == "area"
                    HStack(spacing: 4) {
                        Caption(row.name, size: 11, color: lit ? Theme.text : Theme.secondary)
                        Spacer(minLength: 0)
                        if row.isMethod { Image(systemName: "arrow.turn.down.right").font(Theme.scaled(10, scale: scale, maxFactor: 1.4)).foregroundStyle(lit ? accent : Theme.tertiary).accessibilityLabel(row.value) }
                        else { Mono(row.value, size: 11, color: Theme.text) }
                    }
                    .padding(.horizontal, 6)
                    .frame(width: 144 * s, height: 20 * s)
                    .background { if lit { RoundedRectangle(cornerRadius: 4).fill(accent.opacity(0.22)) } }
                    .linkEnd("\(item.variable).\(row.name)")
                }
            }
        }
    }

    private var function: some View {
        HStack(spacing: 12) {
            CodeText("// \(shape.type)::area\nfn area(&self) -> f64 {\n    \(shape.formula)\n}")
            VStack(spacing: 3) {
                Caption(lang.t("result", "resultado"))
                Mono(running ? shape.result : "…", size: 15, color: running ? Theme.pass : Theme.tertiary, weight: .bold).contentTransition(.numericText())
            }
            .frame(width: 66 * scale.figureScale)
        }
        .padding(10)
        .background(accent.opacity(running ? 0.12 : 0), in: RoundedRectangle(cornerRadius: Theme.rowRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius).strokeBorder(running ? accent.opacity(0.7) : Theme.hairline))
        .opacity(running ? 1 : 0.55)
        .linkEnd("function")
        .accessibilityElement(children: .combine)
    }
}
