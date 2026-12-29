import CodeUI
import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// Os bytes de uma struct, onde o Go acha cada nome e a cópia do receptor.
enum StructFigures: String, FigureGroup {
    case promotion = "method-promotion"
    case receiver = "receiver-copy"
    case padding = "struct-padding"

    var body: some View {
        switch self {
        case .promotion: MethodPromotionFigure()
        case .receiver: ReceiverCopyFigure()
        case .padding: StructPaddingFigure()
        }
    }
}

// MARK: - Bytes vazios

private struct StructPaddingFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var moved = PaddingSketch()

    private var sketch: PaddingSketch { photographed == 1 ? PaddingSketch([.balance, .level, .active, .paused]) : moved }

    var body: some View {
        let sketch = sketch
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 28) { parts(sketch) }
                VStack(spacing: 16) { parts(sketch) }
            }
            FlowLayout(spacing: 8) {
                counter(lang.t("used", "usados"), sketch.used)
                counter(lang.t("empty", "vazios"), sketch.size - sketch.used, tint: Theme.warn)
                counter("unsafe.Sizeof", sketch.size)
            }
            FigureNote(note(sketch), reserving: [PaddingSketch(), PaddingSketch([.balance, .level, .active, .paused])].map(note), lines: .center).frame(maxWidth: 520)
        }
        .glides(sketch, over: 0.35)
    }

    @ViewBuilder private func parts(_ sketch: PaddingSketch) -> some View {
        fields(sketch)
        bytes(sketch)
    }

    private func tint(_ field: PaddingSketch.Field) -> Color {
        switch field {
        case .active: GoInk.type
        case .balance: GoInk.value
        case .paused: GoInk.text
        case .level: GoInk.function
        }
    }

    private func fields(_ sketch: PaddingSketch) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            GoSnippet.text("struct {", 13 * scale.figureScale)
            ForEach(Array(sketch.order.enumerated()), id: \.element) { index, field in
                let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                HStack(spacing: 7) {
                    RoundedRectangle(cornerRadius: 2).fill(tint(field)).frame(width: 4, height: 18 * scale.figureScale)
                    Text(verbatim: field.name(lang)).frame(width: 66 * scale.figureScale, alignment: .leading)
                    Text(verbatim: field.type).foregroundStyle(GoInk.value).frame(width: 46 * scale.figureScale, alignment: .leading)
                    arrow("chevron.up", lang.t("Move \(field.name(lang)) up", "Subir \(field.name(lang))"), enabled: index > 0) { moved.move(index, by: -1) }
                    arrow("chevron.down", lang.t("Move \(field.name(lang)) down", "Descer \(field.name(lang))"), enabled: index < 3) { moved.move(index, by: 1) }
                }
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(tint(field).opacity(0.1), in: shape)
                .overlay(shape.strokeBorder(tint(field).opacity(0.4)))
            }
            GoSnippet.text("}", 13 * scale.figureScale)
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
        .fixedSize()
    }

    private func arrow(_ symbol: String, _ label: String, enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).frame(width: 18 * scale.figureScale, height: 18 * scale.figureScale).contentShape(Rectangle()) }
            .buttonStyle(.borderless)
            .disabled(!enabled)
            .accessibilityLabel(label)
            .help(label)
    }

    private func bytes(_ sketch: PaddingSketch) -> some View {
        let zoom = scale.figureScale, cell = 36 * zoom, row = 46 * zoom, left = 26 * zoom
        func place(_ offset: Int) -> CGPoint { CGPoint(x: left + CGFloat(offset % 8) * cell, y: CGFloat(offset / 8) * row + 18 * zoom) }
        func small(_ text: String) -> some View {
            Text(verbatim: text).font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced)).foregroundStyle(Theme.tertiary).fixedSize()
        }
        return PinBoard(size: CGSize(width: left + cell * 8, height: row * 3 + 14 * zoom)) {
            ForEach(0..<8, id: \.self) { small("+\($0)").pinned(CGPoint(x: left + (CGFloat($0) + 0.5) * cell, y: 7 * zoom), .center) }
            ForEach(0..<3, id: \.self) { word in
                small("\(word * 8)").opacity(word * 8 < sketch.size ? 1 : 0.35).pinned(CGPoint(x: left - 6 * zoom, y: place(word * 8).y + 19 * zoom), .trailing)
                if word * 8 >= sketch.size {
                    RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                        .strokeBorder(Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                        .frame(width: cell * 8 - 3, height: 38 * zoom)
                        .pinned(place(word * 8), .topLeading)
                        .transition(.opacity)
                }
            }
            ForEach(sketch.gaps, id: \.lowerBound) { gap in
                let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                Stripes().stroke(Theme.warn.opacity(0.5), lineWidth: 1)
                    .background(Theme.warn.opacity(0.06))
                    .clipShape(shape)
                    .overlay(shape.strokeBorder(Theme.warn.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                    .frame(width: cell * CGFloat(gap.count) - 3, height: 38 * zoom)
                    .pinned(place(gap.lowerBound), .topLeading)
                    .transition(.opacity)
            }
            ForEach(sketch.slots, id: \.field) { slot in
                let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                Text(verbatim: slot.field.size == 1 ? String(slot.field.name(lang).prefix(1)) : slot.field.name(lang))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                    .frame(width: cell * CGFloat(slot.field.size) - 3, height: 38 * zoom)
                    .background(tint(slot.field).opacity(0.3), in: shape)
                    .overlay(shape.strokeBorder(tint(slot.field).opacity(0.8)))
                    .pinned(place(slot.offset), .topLeading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sketch.slots.map { "\($0.field.name(lang)): \($0.offset)" }.joined(separator: ", "))
    }

    private func counter(_ name: String, _ count: Int, tint: Color = Theme.text) -> some View {
        HStack(spacing: 6) {
            Text(verbatim: name).foregroundStyle(Theme.secondary)
            Text(verbatim: "\(count)").fontWeight(.bold).monospacedDigit().foregroundStyle(tint)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .fixedSize()
        .padding(.horizontal, 9).padding(.vertical, 5)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func note(_ sketch: PaddingSketch) -> String {
        sketch.size > 16
            ? lang.t("Each field starts at a multiple of its own size, and the total goes up to a multiple of 8. A million of these take \(sketch.size) MB.",
                     "Cada campo começa num múltiplo do próprio tamanho, e o total sobe até um múltiplo de 8. Um milhão destas ocupa \(sketch.size) MB.")
            : lang.t("16 is the minimum for 14 bytes. From largest to smallest, you always get there. A million of these take 16 MB.",
                     "16 é o mínimo para 14 bytes. Do maior para o menor, sempre se chega a ele. Um milhão destas ocupa 16 MB.")
    }
}

// MARK: - Onde o nome está

private struct MethodPromotionFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var chosen = NameLookup.promoted

    private var outer: String { chosen == .ambiguous ? lang.t("Contract", "Contrato") : lang.t("Employee", "Funcionario") }
    private var person: String { lang.t("Person", "Pessoa") }

    var body: some View {
        let notes = notes
        VStack(spacing: 14) {
            SnippetChoice(selection: $chosen, options: NameLookup.allCases.map { ($0, $0 == .repeated ? $0.code(lang) + lang.t(" // both have it", " // há nos dois") : $0.code(lang)) })
            FigureSteps(notes: notes) { step in
                FittedSketch(sketch: sketch(step, last: step == notes.count - 1), size: CGSize(width: 350, height: 188), growth: 1.2, spoken: notes[step])
            }
            .id(chosen)
        }
    }

    private var notes: [String] {
        let start = lang.t("Level 0: is there a name like this in `\(outer)` itself?", "Nível 0: há um nome assim na própria `\(outer)`?")
        let inside = lang.t("No. Level 1: what do the embedded structs have?", "Não. Nível 1: o que há nas structs embutidas?")
        switch chosen {
        case .own:
            return [start, lang.t("There is, and the search ends there.", "Há, e a busca acaba ali.")]
        case .promoted:
            return [start, inside, lang.t("`e.Name` is a shortcut for `e.Person.Name`, and gives `Ana`.", "`f.Nome` é um atalho para `f.Pessoa.Nome`, e dá `Ana`.")]
        case .repeated:
            return [start, lang.t("There is, and it wins: `Aninha`. The inner one is still reachable by the full path, `e.Person.Name`.",
                                  "Há, e ele vence: `Aninha`. O de dentro continua acessível pelo caminho inteiro, `f.Pessoa.Nome`.")]
        case .method:
            return [start, inside, lang.t("The method runs with the `Person` inside as the receiver. It doesn't know there is an `Employee` around it: that is why this isn't inheritance.",
                                          "O método roda com a `Pessoa` de dentro como receptor. Ela não sabe que há um `Funcionario` em volta: por isso não é herança.")]
        case .ambiguous:
            return [start, inside, lang.t("Two at the same level, and neither wins: `ambiguous selector c.Name`. It takes `c.Person.Name`.",
                                          "Dois no mesmo nível, e nenhum vence: `ambiguous selector c.Nome`. É preciso `c.Pessoa.Nome`.")]
        }
    }

    private func sketch(_ step: Int, last: Bool) -> Sketch {
        var sketch = Sketch()
        let shallow = chosen == .own || chosen == .repeated
        let name = lang.t("Name", "Nome")
        func item(_ id: String, _ text: String, _ rect: CGRect, look: Sketch.Look, tint: Color = GoInk.value) {
            sketch.cells.append(.init(id: id, text: text, rect: rect, tint: tint, look: look, size: 12.5, alignment: .leading))
        }
        func level(_ n: Int, y: CGFloat, x: CGFloat) {
            let on = step == n || (last && n == (shallow ? 0 : 1))
            sketch.labels.append(.init(id: "level-\(n)", text: lang.t("level \(n)", "nível \(n)"), at: CGPoint(x: x, y: y), anchor: .trailing, tint: on ? GoInk.now : Theme.tertiary, size: 11.5, strong: on))
        }
        let searching0 = step == 0
        sketch.boxes.append(.init(id: "outer", rect: CGRect(x: 0, y: 0, width: 350, height: 188), look: searching0 ? .lit : .plain, title: outer, titleTint: GoInk.type))
        level(0, y: 13, x: 340)
        if chosen == .ambiguous {
            sketch.labels.append(.init(id: "none", text: lang.t("no field of its own", "nenhum campo próprio"), at: CGPoint(x: 12, y: 46), anchor: .leading, tint: Theme.tertiary, size: 12))
        } else {
            item("department", lang.t("Department  Finance", "Setor  Financeiro"), CGRect(x: 12, y: 30, width: 160, height: 32), look: last && chosen == .own ? .right : .plain)
            if chosen == .repeated { item("own-name", "\(name)  Aninha", CGRect(x: 180, y: 30, width: 158, height: 32), look: last ? .right : .plain) }
        }
        let embedded = chosen == .ambiguous ? [person, lang.t("Company", "Empresa")] : [person]
        for (i, type) in embedded.enumerated() {
            let width: CGFloat = embedded.count == 1 ? 326 : 159, x = 12 + CGFloat(i) * 167
            sketch.boxes.append(.init(id: "inner-\(i)", rect: CGRect(x: x, y: 76, width: width, height: 100), look: shallow && last ? .dim : step == 1 && !shallow ? .lit : .plain, title: type, titleTint: GoInk.type))
            let found: Sketch.Look = switch chosen {
            case .promoted where last: .right
            case .ambiguous where last: .wrong
            case .repeated where last: .dim
            default: .plain
            }
            item("name-\(i)", "\(name)  \(i == 0 ? "Ana" : "Acme")", CGRect(x: x + 10, y: 104, width: 138, height: 28), look: found)
            if i == 0, embedded.count == 1 {
                item("method", lang.t("Signature()", "Assinatura()"), CGRect(x: x + 10, y: 139, width: 138, height: 28), look: last && chosen == .method ? .right : shallow && last ? .dim : .plain, tint: GoInk.function)
            }
        }
        level(1, y: 89, x: embedded.count == 1 ? 328 : 330)
        if last, chosen == .method {
            sketch.wires.append(.init(id: "receiver", from: CGPoint(x: 162, y: 153), to: CGPoint(x: 162, y: 118), look: .lit, bend: .around, tail: true))
            sketch.labels.append(.init(id: "receiver", text: lang.t("receiver: Person", "receptor: Pessoa"), at: CGPoint(x: 194, y: 136), anchor: .leading, tint: GoInk.now, size: 12, strong: true))
        }
        return sketch
    }
}

// MARK: - A cópia do receptor

private struct ReceiverCopyFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let program = ReceiverCopy.program(lang), en = lang == .en
        let coffee = en ? "  coffee: {Name: coffee, Price: 5}" : "  cafe: {Nome: café, Preco: 5}"
        let method = en ? "Raise" : "Reajusta"
        func copy(_ price: Int) -> String { en ? "\n\(method)\n  p: {Name: coffee, Price: \(price)}\n  amount: 10" : "\n\(method)\n  p: {Nome: café, Preco: \(price)}\n  aumento: 10" }
        let lines = program.output.components(separatedBy: "\n")
        return ProgramPlayer(program.code, steps: [
            ProgramStep(line: 7, memory: "main\n\(coffee)", output: "", note: lang.t("One struct, in the frame of `main`.", "Uma struct, no quadro da `main`.")),
            ProgramStep(line: 1, memory: "main\n\(coffee)" + copy(5), output: "", note: lang.t("The call opens a frame, and the receiver `p` is born as a copy.", "A chamada abre um quadro, e o receptor `p` nasce como uma cópia.")),
            ProgramStep(line: 2, memory: "main\n\(coffee)" + copy(15), output: lines[0], note: lang.t("The 10 goes into the copy. The one in `main` doesn't move.", "Os 10 entram na cópia. A da `main` não se mexe.")),
            ProgramStep(line: 9, memory: "main\n\(coffee)", output: program.output, note: lang.t("The method ends, and the copy goes away with its frame. The price is still 5.", "O método termina, e a cópia some com o quadro dela. O preço continua 5.")),
        ])
    }
}
