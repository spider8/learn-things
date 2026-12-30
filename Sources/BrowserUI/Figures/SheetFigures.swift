import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// As figuras de ler uma folha: a recuperação de erros, o casamento e a especificidade.
enum SheetFigures: String, FigureGroup {
    case cssRecovery = "css-recovery"
    case selectorMatch = "selector-match"
    case specificityColumns = "specificity-columns"

    var body: some View {
        switch self {
        case .cssRecovery: CssRecoveryFigure()
        case .selectorMatch: SelectorMatchFigure()
        case .specificityColumns: SpecificityFigure()
        }
    }
}

// MARK: - A recuperação

/// Uma folha com erros de propósito. Um clique num sinal o tira, e o estrago aparece em volta.
struct CssRecoveryFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var removed: Set<Int> = []

    nonisolated static func comment(_ lang: AppLanguage) -> String { lang.t("the title", "o título") }

    var body: some View {
        let s = scale.figureScale
        let whole = CssSketch(comment: Self.comment(lang))
        let sketch = CssSketch(comment: Self.comment(lang), removed: removed)
        VStack(spacing: 14) {
            legend
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 30) {
                    sheet(sketch).fixedSize()
                    result(sketch).frame(width: 220 * s)
                }
                VStack(spacing: 18) {
                    sheet(sketch).fixedSize()
                    result(sketch).frame(maxWidth: 340 * s)
                }
            }
            FigureNote(note(sketch, whole), color: Theme.text, reserving: [longest], lines: .center)
            Button(lang.t("Put everything back", "Pôr tudo de volta"), systemImage: "arrow.uturn.backward") { removed = [] }
                .figureControls()
                .disabled(removed.isEmpty)
        }
        .motionSafeAnimation(.snappy(duration: 0.3), value: removed)
    }

    private var legend: some View {
        FlowLayout(spacing: 8) {
            ForEach([CssSketch.Fate.stays, .parserDrops, .cascadeDrops, .comment], id: \.self) { fate in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(fate.tint.opacity(0.3))
                        .strokeBorder(fate.tint)
                        .frame(width: 13, height: 13)
                    PartLabel(fate.name(lang))
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: a folha

    private func sheet(_ sketch: CssSketch) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(0...(sketch.pieces.last?.line ?? 0), id: \.self) { line in
                HStack(spacing: 0) {
                    ForEach(sketch.pieces.filter { $0.line == line }) { piece in
                        if piece.isMark { mark(piece, sketch) } else { word(piece, sketch) }
                    }
                }
            }
        }
        .padding(12)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    private func word(_ piece: CssSketch.Piece, _ sketch: CssSketch) -> some View {
        let fate = sketch.fates[piece.id]
        return Text(piece.text)
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.3, design: .monospaced))
            .foregroundStyle(fate == .comment ? Theme.secondary : Theme.text)
            .strikethrough(fate == .parserDrops || fate == .cascadeDrops, color: fate?.tint)
            .padding(.vertical, 3)
            .background((fate?.tint ?? .clear).opacity(piece.isSpace && fate == nil ? 0 : 0.2))
    }

    private func mark(_ piece: CssSketch.Piece, _ sketch: CssSketch) -> some View {
        let gone = removed.contains(piece.id)
        let tint = sketch.fates[piece.id]?.tint ?? Theme.tertiary
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        return Button {
            if gone { removed.remove(piece.id) } else { removed.insert(piece.id) }
        } label: {
            Text(piece.text)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.3, weight: .bold, design: .monospaced))
                .foregroundStyle(gone ? Theme.tertiary.opacity(0.5) : Theme.text)
                .frame(minWidth: 17 * scale.figureScale)
                .padding(.vertical, 3)
                .background(tint.opacity(gone ? 0 : 0.3), in: shape)
                .overlay(shape.strokeBorder(gone ? Theme.fail : tint.opacity(0.9), style: StrokeStyle(lineWidth: 1.2, dash: gone ? [3, 2] : [])))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(gone ? lang.t("Put \(piece.text) back, line \(piece.line + 1)", "Pôr \(piece.text) de volta, linha \(piece.line + 1)")
                                 : lang.t("Remove \(piece.text), line \(piece.line + 1)", "Tirar \(piece.text), linha \(piece.line + 1)"))
    }

    // MARK: o que sobra

    private func result(_ sketch: CssSketch) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            PartLabel(lang.t("What each element gets", "O que cada elemento recebe"))
            ForEach(["p", "h1", "h2"], id: \.self) { tag in
                let mine = sketch.survivors.filter { $0.selector == tag }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    CodeChip(tag, tint: EngineInk.html)
                    if mine.isEmpty {
                        FigureNote(lang.t("nothing", "nada"))
                    } else {
                        FlowLayout(spacing: 4) {
                            ForEach(mine, id: \.property) { CodeChip("\($0.property): \($0.value)", tint: Theme.pass) }
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var longest: String {
        lang.t("Without the `;` on line 10, these are lost: `p margin: 1em`, `p height: 5px`, `h2 color: blue`. The rest of the sheet still stands.",
               "Sem o `;` da linha 10, perdem-se: `p margin: 1em`, `p height: 5px`, `h2 color: blue`. O resto da folha continua valendo.")
    }

    private func note(_ sketch: CssSketch, _ whole: CssSketch) -> String {
        guard let last = sketch.pieces.first(where: { removed.contains($0.id) }) else {
            return lang.t("Four mistakes, and three declarations still stand. Click a sign to take it out.", "Quatro erros, e três declarações continuam valendo. Clique num sinal para tirá-lo.")
        }
        let lost = whole.survivors.filter { !sketch.survivors.contains($0) }.map(\.shown)
        let gained = sketch.survivors.filter { !whole.survivors.contains($0) }.map(\.shown)
        let what = removed.count == 1 ? lang.t("Without the `\(last.text)` on line \(last.line + 1)", "Sem o `\(last.text)` da linha \(last.line + 1)")
            : lang.t("Without these \(removed.count) signs", "Sem estes \(removed.count) sinais")
        var parts: [String] = []
        if !lost.isEmpty { parts.append(lang.t(lost.count == 1 ? "this is lost: " : "these are lost: ", lost.count == 1 ? "perde-se " : "perdem-se ") + lost.joined(separator: ", ")) }
        if !gained.isEmpty { parts.append(lang.t("this now counts: ", "passa a valer ") + gained.joined(separator: ", ")) }
        if parts.isEmpty { return what + lang.t(", nothing that counted is lost.", ", nada do que valia se perde.") }
        return what + ", " + parts.joined(separator: lang.t(", and ", ", e ")) + "."
    }
}

private extension CssSketch.Survivor {
    var shown: String { "`\(selector) { \(property): \(value) }`" }
}

private extension CssSketch.Fate {
    var tint: Color {
        switch self {
        case .stays: Theme.pass
        case .parserDrops: Theme.fail
        case .cascadeDrops: Theme.warn
        case .comment: Theme.tertiary
        }
    }

    func name(_ lang: AppLanguage) -> String {
        switch self {
        case .stays: lang.t("stands", "vale")
        case .parserDrops: lang.t("dropped by the parser", "o parser joga fora")
        case .cascadeDrops: lang.t("dropped by the cascade", "a cascata joga fora")
        case .comment: lang.t("comment", "comentário")
        }
    }
}

// MARK: - O casamento

/// O seletor lido da direita para a esquerda, e o cursor que sobe a árvore.
struct SelectorMatchFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var example = Self.examples[0].selector
    @State private var typed = ""
    @State private var element = Self.examples[0].element

    nonisolated static let examples: [(selector: String, element: Int)] = [(".a > .b .c", 5), ("div p", 8), (".x > p", 8), (".a p", 8)]
    nonisolated static let page = "<div class=a><div class=b><div class=b><span class=c></span></div></div></div><section class=x><div><p></p></div></section>"
    nonisolated static let tree: [SelectorSketch.Element] = [
        .init(id: 0, parent: nil, tag: "html"),
        .init(id: 1, parent: 0, tag: "body"),
        .init(id: 2, parent: 1, tag: "div", classes: ["a"]),
        .init(id: 3, parent: 2, tag: "div", classes: ["b"]),
        .init(id: 4, parent: 3, tag: "div", classes: ["b"]),
        .init(id: 5, parent: 4, tag: "span", classes: ["c"]),
        .init(id: 6, parent: 1, tag: "section", classes: ["x"]),
        .init(id: 7, parent: 6, tag: "div"),
        .init(id: 8, parent: 7, tag: "p"),
    ]

    var body: some View {
        let own = !typed.isEmpty
        let source = own ? typed : example
        VStack(spacing: 14) {
            FlowLayout(spacing: 8) {
                FigurePicker(label: lang.t("Selector", "Seletor"), selection: Binding { own ? "" : example } set: { chosen in
                    example = chosen
                    typed = ""
                    element = Self.examples.first { $0.selector == chosen }?.element ?? element
                }, options: Self.examples.map { ($0.selector, $0.selector) } + (own ? [("", lang.t("yours", "o seu"))] : []))
                SketchField(prompt: lang.t("or type your own", "ou escreva o seu"), text: $typed, limit: 30)
            }
            if let selector = SelectorSketch(source) {
                MatchSteps(selector: selector, element: $element).id(source + "\(element)")
            } else {
                FigureNote(SelectorSketch.refusal(of: source, lang) ?? "", color: Theme.fail, lines: .center)
                    .padding(.vertical, 30)
            }
        }
    }
}

private struct MatchSteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @Namespace private var space
    let selector: SelectorSketch
    @Binding var element: Int

    var body: some View {
        let (checks, matches) = selector.checks(element, in: SelectorMatchFigure.tree)
        let notes = checks.indices.map { note(checks[$0], after: $0 > 0 ? checks[$0 - 1] : nil) } + [ending(matches)]
        FigureSteps(notes: notes, tallest: checks.indices.filter { checks[$0].returned } + [checks.count], pace: .milliseconds(1900)) { index in
            let check = index < checks.count ? checks[index] : nil
            let chosen = (check ?? checks[checks.count - 1]).chosen
            VStack(spacing: 18) {
                compounds(check, chosen: chosen, matches: matches)
                VStack(alignment: .leading, spacing: 6) {
                    PartLabel(lang.t("Click an element to ask about it", "Clique num elemento para perguntar por ele"))
                    tree(check, chosen: chosen, matches: matches)
                }
            }
        }
    }

    // MARK: o seletor

    private func compounds(_ check: SelectorSketch.Check?, chosen: [Int: Int], matches: Bool) -> some View {
        // Numa coluna estreita a fila quebra: numa linha só, um seletor comprido saía do cartão com a parte que está sendo lida.
        FlowLayout(spacing: 8, centered: true) {
            ForEach(selector.compounds.indices, id: \.self) { k in compoundView(k, check, chosen: chosen, matches: matches) }
        }
        .frame(maxWidth: .infinity, minHeight: 54 * scale.figureScale, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(check.map { lang.t("Reading \(selector.compounds[$0.compound].text)", "Lendo \(selector.compounds[$0.compound].text)") } ?? lang.t("Selector read", "Seletor lido"))
    }

    private func compoundView(_ k: Int, _ check: SelectorSketch.Check?, chosen: [Int: Int], matches: Bool) -> some View {
        let compound = selector.compounds[k]
        let now = check?.compound == k
        let tint = now ? (check!.fits ? Theme.pass : Theme.fail) : chosen[k] != nil && (check != nil || matches) ? Theme.pass : Theme.tertiary
        return HStack(alignment: .top, spacing: 8) {
            if let child = compound.child {
                VStack(spacing: 4) {
                    Text(child ? ">" : "␣")
                        .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .padding(.vertical, 5)
                    PartLabel(child ? lang.t("parent", "pai") : lang.t("ancestor", "ancestral"))
                }
                .fixedSize()
            }
            VStack(spacing: 4) {
                Text(compound.text)
                    .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(now || chosen[k] != nil ? Theme.text : Theme.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(tint.opacity(now ? 0.3 : 0.14), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(tint, lineWidth: now ? 2 : 1))
                if now {
                    Image(systemName: "arrowtriangle.up.fill")
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(accent)
                        .matchedGeometryEffect(id: "reading", in: space)
                }
            }
        }
    }

    // MARK: a árvore

    private func tree(_ check: SelectorSketch.Check?, chosen: [Int: Int], matches: Bool) -> some View {
        let ended = check == nil
        let players = ended && !matches ? [:] : Dictionary(uniqueKeysWithValues: chosen.map { ($1, $0) })
        return DomTree(SelectorMatchFigure.tree.map { node in
            let here = check?.element == node.id
            let tint = here ? (check!.fits ? Theme.pass : Theme.fail) : players[node.id] != nil ? Theme.pass : node.id == element && ended ? (matches ? Theme.pass : Theme.fail) : EngineInk.html
            return DomNode(id: node.id, depth: depth(node), title: node.label, tint: tint, lit: here || players[node.id] != nil || node.id == element, strong: here || node.id == element && ended)
        }, tap: { element = $0 }) { node in
            HStack(spacing: 6) {
                if check?.element == node.id {
                    Image(systemName: "arrowtriangle.left.fill")
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(accent)
                        .matchedGeometryEffect(id: "climbing", in: space)
                    PartLabel(verdict(check!), tint: check!.fits ? Theme.pass : Theme.fail).fixedSize()
                } else if let k = players[node.id] {
                    PartLabel(role(k), tint: Theme.pass).fixedSize()
                } else if node.id == element {
                    PartLabel(lang.t("the question", "a pergunta")).fixedSize()
                }
            }
        }
        .frame(minWidth: 270 * scale.figureScale, alignment: .leading)
    }

    private func depth(_ node: SelectorSketch.Element) -> Int {
        var depth = 0, parent = node.parent
        while let above = parent { depth += 1; parent = SelectorMatchFigure.tree[above].parent }
        return depth
    }

    private func role(_ k: Int) -> String {
        let text = selector.compounds[k].text
        return text.count > 12 ? lang.t("part \(k + 1)", "parte \(k + 1)") : lang.t("is the \(text)", "é o \(text)")
    }

    private func verdict(_ check: SelectorSketch.Check) -> String {
        let text = selector.compounds[check.compound].text
        // Um nome comprido passaria da borda ao lado do elemento, e a frase do passo já o diz.
        if text.count > 12 { return check.fits ? lang.t("fits", "serve") : lang.t("does not fit", "não serve") }
        return check.fits ? lang.t("fits \(text)", "serve para \(text)") : lang.t("does not fit \(text)", "não serve para \(text)")
    }

    private func note(_ check: SelectorSketch.Check, after last: SelectorSketch.Check?) -> String {
        let text = "`\(selector.compounds[check.compound].text)`"
        let name = "`\(SelectorMatchFigure.tree[check.element].label)`"
        let yes = check.fits
        guard let last else {
            return yes ? lang.t("The reading starts at the right end. \(name) fits \(text).", "A leitura começa pela ponta direita. O \(name) serve para \(text).")
                : lang.t("The reading starts at the right end, and \(name) does not fit \(text). One question, and it is over.", "A leitura começa pela ponta direita, e o \(name) não serve para \(text). Uma pergunta, e acabou.")
        }
        let end = yes ? "" : lang.t(" It does not fit.", " Não serve.")
        if check.returned {
            return lang.t("**Back up.** The choice of \(text) did not work out, so another one is tried higher up: \(name).", "**Volta atrás.** A escolha para \(text) não deu certo, e outra é tentada mais acima: o \(name).") + end
        }
        if check.compound == last.compound {
            return lang.t("Up one more: does \(name) fit \(text)?", "Mais um acima: o \(name) serve para \(text)?") + (yes ? lang.t(" It does.", " Serve.") : end)
        }
        return selector.compounds[last.compound].child == true
            ? lang.t("`>` asks for the parent and nobody else: \(name).", "O `>` pede o pai, e mais ninguém: o \(name).") + (yes ? lang.t(" It fits \(text).", " Serve para \(text).") : lang.t(" It does not fit \(text).", " Não serve para \(text)."))
            : lang.t("The space asks for any ancestor. The search climbs from the nearest: \(name).", "O espaço pede um ancestral qualquer. A busca sobe a partir do mais próximo: o \(name).") + (yes ? lang.t(" It fits \(text).", " Serve para \(text).") : lang.t(" It does not fit \(text).", " Não serve para \(text)."))
    }

    private func ending(_ matches: Bool) -> String {
        let counts = selector.specificity.map(String.init).joined(separator: ",")
        return matches ? lang.t("**It matches.** The rule applies to the element, with specificity `(\(counts))`.", "**Casa.** A regra vale para o elemento, com especificidade `(\(counts))`.")
            : lang.t("**It does not match.** There is nothing left to try.", "**Não casa.** Não sobrou nada para tentar.")
    }
}

// MARK: - A especificidade

/// Dois seletores comparados coluna por coluna.
struct SpecificityFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    /// O par pela posição, que é a mesma nos dois idiomas, ou o que o aluno digitou.
    @State private var chosen = 0
    @State private var typed: (left: String, right: String)?

    nonisolated static func pairs(_ lang: AppLanguage) -> [(String, String)] {
        let note = lang.t("note", "nota")
        return [("#main", ".a.b.c.d.e.f.g.h.i.j.k"), ("div p", "div > p"), ("* p", "p"), (".\(note)", "div div p"), ("#main p", ".a .b .c")]
    }

    private var left: String { typed?.left ?? Self.pairs(lang)[chosen].0 }
    private var right: String { typed?.right ?? Self.pairs(lang)[chosen].1 }

    private func type(_ left: String, _ right: String) {
        let known = Self.pairs(lang).firstIndex { $0 == (left, right) }
        chosen = known ?? chosen
        typed = known == nil ? (left, right) : nil
    }

    var body: some View {
        let s = scale.figureScale
        let pairs = Self.pairs(lang)
        let sides = [SelectorSketch(left), SelectorSketch(right)]
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("Pair", "Par"), selection: Binding { typed == nil ? chosen : -1 } set: { new in
                guard pairs.indices.contains(new) else { return }
                (chosen, typed) = (new, nil)
            }, options: pairs.indices.map { ($0, Self.short(pairs[$0])) } + (typed == nil ? [] : [(-1, lang.t("yours", "o seu"))]))
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 20) { side(0, sides[0]).frame(width: 300 * s); side(1, sides[1]).frame(width: 300 * s) }
                VStack(spacing: 12) { side(0, sides[0]); side(1, sides[1]) }
            }
            if let a = sides[0]?.specificity, let b = sides[1]?.specificity {
                Towers(left: a, right: b)
                FigureNote(verdict(a, b), color: Theme.text, reserving: [verdict([1, 1, 1], [0, 11, 0])], lines: .center)
            } else {
                FigureNote(refusal, color: Theme.fail, lines: .center).padding(.vertical, 40)
            }
        }
        .motionSafeAnimation(.snappy(duration: 0.35), value: left + "|" + right)
    }

    /// Dos dois lados, o que não deu para ler.
    private var refusal: String {
        [left, right].compactMap { source in SelectorSketch.refusal(of: source, lang).map { source.isEmpty ? lang.t("Type a selector on each side.", "Escreva um seletor de cada lado.") : "`\(source)`: \($0)" } }
            .joined(separator: "\n")
    }

    private static func short(_ pair: (String, String)) -> String {
        "\(pair.0) × \(pair.1.count > 12 ? String(pair.1.prefix(4)) + "…" : pair.1)"
    }

    private func side(_ index: Int, _ selector: SelectorSketch?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            let text = Binding { index == 0 ? left : right } set: { text in
                if index == 0 { type(text, right) } else { type(left, text) }
            }
            LimitedField(text, upTo: .characters(40)) {
                TextField(lang.t("a selector", "um seletor"), text: $0)
                    .accessibilityLabel(lang.t("a selector", "um seletor"))
                    .textFieldStyle(.roundedBorder)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .autocorrectionDisabled()
            }
            FlowLayout(spacing: 4) {
                ForEach(Array((selector?.parts ?? []).enumerated()), id: \.offset) { _, part in
                    CodeChip(part.text == " " ? "␣" : part.text, tint: part.kind.tint, lit: part.kind.counts)
                }
            }
            .frame(minHeight: 26 * scale.figureScale, alignment: .top)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func verdict(_ a: [Int], _ b: [Int]) -> String {
        guard let column = a.indices.first(where: { a[$0] != b[$0] }) else {
            return lang.t("All three columns are equal. **The one written later wins.**", "As três colunas empatam. **Vence o que foi escrito depois.**")
        }
        let name = [lang.t("ids", "ids"), lang.t("classes", "classes"), lang.t("types", "tipos")][column]
        let winner = a[column] > b[column] ? left : right
        let sums = (a.reduce(0, +), b.reduce(0, +))
        let trap = a[column] > b[column] ? sums.0 < sums.1 : sums.1 < sums.0
        let decided = lang.t("The \(name) column differs, and it decides: `\(winner)` wins.", "A coluna de \(name) é a primeira diferente, e ela decide: `\(winner)` vence.")
        return decided + (trap ? lang.t(" Adding the numbers up, ~~\(sums.0) against \(sums.1)~~, would give the other one.", " Quem soma os números, ~~\(sums.0) contra \(sums.1)~~, erra o vencedor.") : "")
    }
}

/// As três colunas, cada uma com as duas torres. A primeira diferente acende, e as seguintes se apagam.
private struct Towers: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let left: [Int]
    let right: [Int]
    private let tallest = 12

    var body: some View {
        let s = scale.figureScale
        let deciding = left.indices.first { left[$0] != right[$0] }
        HStack(alignment: .bottom, spacing: 12) {
            ForEach(left.indices, id: \.self) { column in
                let tint = [SelectorSketch.Kind.id, .className, .type][column].tint
                let decides = deciding == column
                let ignored = deciding.map { column > $0 } ?? false
                let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
                VStack(spacing: 6) {
                    HStack(alignment: .bottom, spacing: 14) {
                        tower(left[column], tint: tint, wins: decides && left[column] > right[column])
                        tower(right[column], tint: tint, wins: decides && right[column] > left[column])
                    }
                    .frame(height: (CGFloat(tallest) * 9 + 24) * s, alignment: .bottom)
                    FigureTitle([lang.t("ids", "ids"), lang.t("classes", "classes"), lang.t("types", "tipos")][column], color: tint)
                    PartLabel(decides ? lang.t("decides", "decide") : ignored ? lang.t("not even read", "nem se olha") : lang.t("a tie", "empate"),
                              tint: decides ? Theme.text : Theme.secondary)
                }
                .opacity(ignored ? 0.4 : 1)
                .padding(.vertical, 10)
                .frame(maxWidth: 122 * s)
                .background(tint.opacity(decides ? 0.12 : 0.03), in: shape)
                .overlay(shape.strokeBorder(tint.opacity(decides ? 0.9 : 0.2), lineWidth: decides ? 2 : 1))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(lang.t("\(["ids", "classes", "types"][column]): \(left[column]) against \(right[column])", "\(["ids", "classes", "tipos"][column]): \(left[column]) contra \(right[column])"))
            }
        }
    }

    private func tower(_ count: Int, tint: Color, wins: Bool) -> some View {
        let s = scale.figureScale
        return VStack(spacing: 2 * s) {
            VStack(spacing: 2 * s) {
                ForEach(0..<min(count, tallest), id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 2, style: .continuous).fill(tint.opacity(0.75)).frame(width: 26 * s, height: 7 * s)
                }
            }
            Text(verbatim: "\(count)")
                .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: wins ? .heavy : .semibold, design: .monospaced))
                .foregroundStyle(wins ? Theme.pass : Theme.text)
                .contentTransition(.numericText())
        }
        .frame(width: 30 * s)
    }
}

private extension SelectorSketch.Kind {
    var counts: Bool { self != .universal && self != .combinator }
    var tint: Color {
        switch self {
        case .id: TokenPalette.number
        case .className: TokenPalette.identifier
        case .type: TokenPalette.type
        case .universal, .combinator: Theme.tertiary
        }
    }
}
