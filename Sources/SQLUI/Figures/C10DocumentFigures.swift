import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Capítulo 10: jsonb, busca textual, trigramas e intervalos.
enum C10DocumentFigures: String, FigureGroup {
    case inverted = "inverted-index"
    case search = "text-search-pipeline"
    case trigrams = "trigram-overlap"
    case exclusion = "range-exclusion"

    var body: some View {
        switch self {
        case .inverted: EventIndexFigure()
        case .search: SearchFigure()
        case .trigrams: TrigramFigure()
        case .exclusion: ExclusionFigure()
        }
    }
}

// MARK: O índice invertido

/// Os documentos de `eventos` e as duas classes de operadores do GIN de `jsonb`.
private struct EventIndexFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var of = EventSketch.Class.keysAndValues
    @State private var ask = EventSketch.Ask.contains

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Operator class", "Classe de operadores"), selection: $of, options: EventSketch.Class.allCases.map { ($0, $0.rawValue) })
            FigureMenu(lang.t("Condition", "Condição"), selection: $ask, options: EventSketch.Ask.allCases.map { ($0, $0.rawValue) })
            InvertedIndexView(sketch: EventSketch.index(of, ask), shown: shown, refusal: refusal).id("\(of) \(ask)")
        }
    }

    private var shown: [InvertedIndexSketch.Item] {
        switch of {
        case .keysAndValues: [.init(.key, "device"), .init(.key, "os"), .init(.value, "ios"), .init(.key, "valor"), .init(.key, "origem"), .init(.value, "BR")]
        case .paths: ["device.os = ios", "device.os = android", "device.os = linux", "origem = ios", "pais = BR"].map { .init(.path, $0) }
        }
    }

    private var refusal: String {
        ask == .greater
            ? lang.t("The lists say **who has** an item, and they have no order of value: no list answers “greater than”. The server reads all 7 documents.",
                     "As listas dizem **quem tem** um item, e não guardam ordem de valor: nenhuma responde “maior que”. O servidor lê os 7 documentos.")
            : lang.t("Each item here is a path **with its value**. There is no item for a key alone, so the index doesn't apply. The server reads all 7 documents.",
                     "Aqui cada item é um caminho **com o seu valor**. Não existe item para uma chave sozinha, e o índice não serve. O servidor lê os 7 documentos.")
    }
}

/// A figura do índice invertido, com os documentos de quem chama: as listas são colunas, e a interseção é uma coluna cheia.
struct InvertedIndexView: View {
    typealias Item = InvertedIndexSketch.Item

    private enum Stage { case index, items, lists, crossing, recheck, refused }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let sketch: InvertedIndexSketch
    /// As linhas do índice que a figura mostra; as outras viram uma contagem.
    let shown: [Item]
    /// Por que o índice não serve, para uma pergunta sem itens.
    var refusal = ""

    private var stages: [Stage] {
        guard let items = sketch.question.items else { return [.index, .refused] }
        return items.count > 1 ? [.index, .items, .lists, .crossing, .recheck] : [.index, .items, .lists, .recheck]
    }

    var body: some View {
        let stages = stages
        FigureSteps(notes: stages.map(note), pace: .milliseconds(3000)) { step in
            SideBySide(minimum: 660, spacing: 20) {
                documents(stages[step])
                index(stages[step])
            }
        }
    }

    private var asked: [Item] { sketch.question.items ?? [] }

    // MARK: Os documentos

    private func documents(_ stage: Stage) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            FigureTitle(lang.t("the documents", "os documentos"))
            ForEach(sketch.documents) { document in
                let look = look(document.id, stage)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(document.id)").fontWeight(.bold).foregroundStyle(RowInk.key).frame(width: 14 * scale.figureScale)
                    Text(marked(document, stage)).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .medium))
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(look.tint.opacity(look.on ? 0.14 : 0.05), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(look.tint.opacity(look.on ? 0.7 : 0.25)))
                .opacity(look.faded ? 0.5 : 1)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func look(_ id: Int, _ stage: Stage) -> (tint: Color, on: Bool, faded: Bool) {
        let candidate = sketch.candidates.contains(id), match = sketch.question.matches.contains(id)
        switch stage {
        case .index, .items, .lists: return (Theme.tertiary, false, false)
        case .crossing: return candidate ? (RowInk.work, true, false) : (Theme.tertiary, false, true)
        case .recheck: return candidate ? (match ? RowInk.kept : RowInk.dropped, true, false) : (Theme.tertiary, false, true)
        case .refused: return match ? (RowInk.kept, true, false) : (Theme.tertiary, false, false)
        }
    }

    /// Os pedaços pedidos acesos dentro do documento: é onde se vê o `ios` fora do lugar.
    private func marked(_ document: InvertedIndexSketch.Document, _ stage: Stage) -> AttributedString {
        var text = AttributedString(document.text)
        text.foregroundColor = Theme.text
        guard stage != .index, stage != .refused else { return text }
        for word in Set(asked.filter(document.items.contains).flatMap(words)) {
            var from = text.startIndex
            while let range = text[from...].range(of: "\"\(word)\"") {
                text[range].foregroundColor = RowInk.work
                text[range].inlinePresentationIntent = .stronglyEmphasized
                from = range.upperBound
            }
        }
        return text
    }

    private func words(_ item: Item) -> [String] {
        item.kind == .path ? item.text.replacingOccurrences(of: " = ", with: ".").split(separator: ".").map(String.init) : [item.text]
    }

    // MARK: O índice

    private static let cell: CGFloat = 23

    private func index(_ stage: Stage) -> some View {
        let rest = sketch.itemCount - shown.count
        return VStack(alignment: .leading, spacing: 5) {
            FigureTitle(lang.t("the index: one list per item", "o índice: uma lista por item"))
            ForEach(shown, id: \.self) { item in
                let hit = asked.contains(item)
                let lit = hit && stage != .index
                row(ids: sketch.postings(item), tint: lit ? RowInk.work : Theme.tertiary, lit: lit && stage != .items) {
                    HStack(spacing: 5) {
                        if let kind = name(item.kind) { FigureNote(kind).fixedSize() }
                        RowChip(text: item.text, tint: lit ? RowInk.work : RowInk.left, look: lit ? .lit : .idle)
                    }
                }
                .opacity(stage == .refused || (stage != .index && !hit) ? 0.45 : 1)
            }
            if rest > 0 { FigureNote(lang.many(rest, "other item", "other items", "outro item", "outros itens")) }
            VStack(alignment: .leading, spacing: 5) {
                if asked.count > 1 {
                    row(ids: sketch.candidates, tint: RowInk.work, lit: true) { FigureTitle(lang.t("in all \(asked.count) lists", "nas \(asked.count) listas")) }
                        .opacity(stage == .crossing || stage == .recheck ? 1 : 0)
                }
                row(ids: sketch.candidates, tint: RowInk.kept, lit: true, dropped: Set(sketch.dropped)) { FigureTitle(lang.t("after the recheck", "depois do recheck")) }
                    .opacity(stage == .recheck ? 1 : 0)
            }
            .padding(.top, 5)
            .overlay(alignment: .top) { Rectangle().fill(Theme.hairline).frame(height: 1) }
        }
        .fixedSize()
        .frame(maxWidth: .infinity)
    }

    private func row(ids: [Int], tint: Color, lit: Bool, dropped: Set<Int> = [], @ViewBuilder label: () -> some View) -> some View {
        HStack(spacing: 4) {
            label().frame(width: 156 * scale.figureScale, alignment: .leading)
            ForEach(sketch.documents) { document in
                if ids.contains(document.id) {
                    let gone = dropped.contains(document.id)
                    ValueBox(text: "\(document.id)", tint: gone ? RowInk.dropped : tint, look: gone ? .gone : lit ? .lit : .idle, width: Self.cell, height: Self.cell, size: 12)
                } else {
                    Circle().fill(Theme.hairline).frame(width: 4, height: 4).frame(width: Self.cell * scale.figureScale, height: Self.cell * scale.figureScale)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func name(_ kind: InvertedIndexSketch.Kind) -> String? {
        switch kind {
        case .key: lang.t("key", "chave")
        case .value: lang.t("value", "valor")
        case .path, .word: nil
        }
    }

    // MARK: As notas

    private func list(_ ids: [Int]) -> String { ids.map(String.init).joined(separator: ", ") }

    private func note(_ stage: Stage) -> String {
        switch stage {
        case .index: return lang.t("For each item found in the documents, the index keeps the list of those that contain it.", "Para cada item encontrado nos documentos, o índice guarda a lista dos que o contêm.")
        case .refused: return refusal
        case .items:
            let names = asked.map { "`\($0.text)`" }.joined(separator: ", ")
            return asked.count == 1 ? lang.t("The condition becomes one item: \(names).", "A condição vira um item: \(names).")
                : lang.t("The condition is broken into \(lang.many(asked.count, "item", "items", "item", "itens")): \(names). Nothing in them says that one was **inside** the other.", "A condição é quebrada em \(lang.many(asked.count, "item", "items", "item", "itens")): \(names). Nada neles diz que um estava **dentro** do outro.")
        case .lists: return asked.count == 1 ? lang.t("The index delivers one list, without reading a single document.", "O índice entrega uma lista, sem ler nenhum documento.")
            : lang.t("The index delivers \(asked.count) lists, without reading a single document.", "O índice entrega \(asked.count) listas, sem ler nenhum documento.")
        case .crossing: return lang.t("Only the documents that are in all the lists go on: \(list(sketch.candidates)).", "Só segue quem está em todas as listas: \(list(sketch.candidates)).")
        case .recheck:
            guard let gone = sketch.dropped.first else {
                return lang.t("The **recheck** opens \(list(sketch.kept)) and has nothing to throw away.", "O **recheck** abre \(list(sketch.kept)) e não tem nada a descartar.")
            }
            return lang.t("The **recheck** opens the \(sketch.candidates.count) documents and throws \(gone) away: it has the \(asked.count) items, but in the wrong places.",
                          "O **recheck** abre os \(sketch.candidates.count) documentos e descarta o \(gone): ele tem os \(asked.count) itens, mas nos lugares errados.")
        }
    }
}

// MARK: O funil da busca textual

/// O documento e a busca pelo mesmo caminho: palavras numeradas, dicionário, lexemas.
private struct SearchFigure: View {
    typealias Query = SearchSketch.Query

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var configuration = SearchSketch.Configuration.portuguese
    @State private var query = Query.cancelamento

    var body: some View {
        let sketch = SearchSketch(configuration)
        VStack(spacing: 14) {
            FlowLayout(spacing: 16) {
                FigureMenu(lang.t("Configuration", "Configuração"), selection: $configuration.animation(.smooth), options: SearchSketch.Configuration.allCases.map { ($0, $0.rawValue) })
                FigureMenu(lang.t("Search", "Busca"), selection: $query.animation(.smooth), options: Query.allCases.map { ($0, $0.rawValue) })
            }
            .fixedSize()
            FigureSteps(notes: (0..<5).map { note(sketch, $0) }, pace: .milliseconds(3000)) { step in
                VStack(spacing: 14) {
                    SideBySide(minimum: 620, spacing: 24) {
                        funnel(lang.t("the document", "o documento"), SearchSketch.words, sketch, column: step) {
                            FlowLayout(spacing: 5) { ForEach(sketch.vector, id: \.position) { RowChip(text: "\($0.lexeme):\($0.position)", tint: RowInk.left, look: .lit) } }
                        }
                        funnel(lang.t("the search", "a busca"), query.words, sketch, column: step == 3 || step == 4 ? 2 : -1) {
                            RowChip(text: sketch.tsquery(query), tint: RowInk.work, look: .lit)
                        }
                    }
                    results(sketch).opacity(step == 4 ? 1 : 0).accessibilityHidden(step != 4)
                }
            }
        }
    }

    private func funnel(_ title: String, _ words: [String], _ sketch: SearchSketch, column: Int, @ViewBuilder out: () -> some View) -> some View {
        let s = scale.figureScale
        return VStack(alignment: .leading, spacing: 5) {
            FigureTitle(title)
            ForEach(Array(words.enumerated()), id: \.offset) { i, word in
                let lexeme = sketch.lexeme(word)
                HStack(spacing: 8) {
                    Text("\(i + 1)").fontWeight(.bold).foregroundStyle(RowInk.key).frame(width: 14 * s)
                    Text(word)
                        .strikethrough(column >= 1 && lexeme == nil)
                        .foregroundStyle(column >= 1 && lexeme == nil ? RowInk.dropped : Theme.text)
                        .frame(width: 104 * s, alignment: .leading)
                    Group {
                        if let lexeme { RowChip(text: lexeme, tint: RowInk.right, look: .idle) } else { Text(lang.t("stop word, leaves", "stop word, sai")).foregroundStyle(RowInk.dropped) }
                    }
                    .frame(width: 118 * s, height: 22 * s, alignment: .leading)
                    .opacity(column >= 1 ? 1 : 0)
                }
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .medium))
                .accessibilityElement(children: .combine)
            }
            out()
                .frame(maxWidth: 268 * s, alignment: .leading)
                .padding(.top, 4)
                .opacity(column >= 2 ? 1 : 0)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 268 * s, alignment: .leading)
        .opacity(column < 0 ? 0 : 1)
        .accessibilityHidden(column < 0)
    }

    private func results(_ sketch: SearchSketch) -> some View {
        TileGrid(minimum: 230) {
            hits("faq @@ \(sketch.tsquery(query))", sketch.found(query), tint: RowInk.work)
            hits("ILIKE '%\(query.words.joined(separator: " "))%'", SearchSketch.like(query), tint: Theme.secondary)
        }
        .frame(maxWidth: 620 * scale.figureScale)
    }

    private func hits(_ title: String, _ ids: [Int], tint: Color) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 4) {
                FigureTitle(title, color: tint, mono: true)
                ZStack(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 4) { ForEach([3, 6, 11], id: \.self) { hit($0) } }.hidden().accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        if ids.isEmpty { FigureNote(lang.t("finds nothing in the `faq`", "não acha nada no `faq`"), color: RowInk.dropped) }
                        ForEach(ids, id: \.self) { hit($0) }
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func hit(_ id: Int) -> some View {
        FigureNote("**\(id)**  \(SearchSketch.faq[id] ?? "")", color: Theme.text)
    }

    // MARK: As notas

    private func note(_ sketch: SearchSketch, _ step: Int) -> String {
        switch step {
        case 0: return lang.t("The parser breaks the text into words and numbers each one.", "O parser quebra o texto em palavras e numera cada uma.")
        case 1:
            let gone = SearchSketch.words.filter { sketch.lexeme($0) == nil }
            if configuration == .simple { return lang.t("The `simple` dictionary only lowercases. Every word goes on as it is.", "O dicionário `simple` só passa para minúsculas. Toda palavra segue como está.") }
            if gone.isEmpty { return lang.t("The English dictionary takes off the plural and doesn't know the Portuguese stop words: `os` and `não` stay.", "O dicionário do inglês tira o plural e não conhece as stop words do português: `os` e `não` ficam.") }
            return configuration == .noAccent
                ? lang.t("`unaccent` comes first. `não` becomes `nao`, which is no longer a stop word, and stays.", "O `unaccent` vem antes. `não` vira `nao`, que já não é uma stop word, e fica.")
                : lang.t("The dictionary cuts each word down to its stem and throws the stop words away.", "O dicionário reduz cada palavra ao radical e joga fora as stop words.")
        case 2: return lang.t("What is left is the `tsvector`. The numbers don't change: a word that left keeps its place empty.", "O que sobra é o `tsvector`. Os números não mudam: quem saiu deixa o lugar vago.")
        case 3: return lang.t("The search goes through the same dictionary, and comes out as a `tsquery`.", "A busca passa pelo mesmo dicionário e sai como `tsquery`.")
        default: return insight(sketch, query)
        }
    }

    private func insight(_ sketch: SearchSketch, _ query: Query) -> String {
        let stems = sketch.configuration == .portuguese || sketch.configuration == .noAccent
        switch query {
        case .cancelamento: return stems
            ? lang.t("Question 6 says “cancelar” and “cancelados”, never “cancelamento”. All three have the same stem, `cancel`.", "A pergunta 6 diz “cancelar” e “cancelados”, nunca “cancelamento”. As três têm o mesmo radical, `cancel`.")
            : lang.t("Here “cancelamento” stays whole, and no question has that word.", "Aqui “cancelamento” continua inteira, e nenhuma pergunta tem essa palavra.")
        case .cartao: return sketch.configuration == .noAccent
            ? lang.t("Both sides lose the accent before the stem is cut, and meet at `carta`.", "Os dois lados perdem o acento antes do radical, e se encontram em `carta`.")
            : sketch.configuration == .portuguese
            ? lang.t("Without the accent, the search becomes `carta`. The documents hold `cartã`, from “cartão”.", "Sem o acento, a busca vira `carta`. Os documentos guardam `cartã`, de “cartão”.")
            : lang.t("For this dictionary, “cartao” and “cartão” are two different words.", "Para este dicionário, “cartao” e “cartão” são duas palavras diferentes.")
        case .notebook: return sketch.configuration == .english
            ? lang.t("The English stemmer takes the “s” off “notebooks”, and question 7 shows up too.", "O stemmer do inglês tira o “s” de “notebooks”, e a pergunta 7 também aparece.")
            : lang.t("Question 7 has “notebooks”, which is another lexeme here. The `ILIKE` finds it because it compares characters.", "A pergunta 7 tem “notebooks”, que aqui é outro lexema. O `ILIKE` a acha porque compara caracteres.")
        case .phrase: return stems
            ? lang.t("“de” left, but its place counts: `<2>` asks for `entreg` two positions after `praz`.", "“de” saiu, mas o lugar dela conta: `<2>` pede `entreg` duas posições depois de `praz`.")
            : lang.t("“de” isn't a stop word here. The search asks for the three words in a row.", "“de” não é stop word aqui. A busca pede as três palavras em seguida.")
        case .reversed: return lang.t("Question 1 has both words, but not in this order.", "A pergunta 1 tem as duas palavras, mas não nesta ordem.")
        }
    }
}

// MARK: Os trigramas

/// Duas palavras do leitor, os trigramas de cada uma e a fração em comum.
private struct TrigramFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var left = "Cavalcanti"
    @State private var right = "Cavalcante"

    private static let presets = [("Cavalcanti", "Cavalcante"), ("Cavalcanti", "Cavaucanti"), ("Notebook", "Notbook"), ("João", "Joao")]
    private static let threshold = 0.3

    var body: some View {
        let sketch = TrigramSketch(left, right), shared = sketch.shared, all = sketch.left.union(sketch.right).count
        VStack(spacing: 14) {
            FigureMenu(lang.t("Pair", "Par"), selection: Binding(get: { Self.presets.firstIndex { $0 == (left, right) } ?? -1 }, set: { i in if i >= 0 { withAnimation(.smooth) { (left, right) = Self.presets[i] } } }),
                       options: Self.presets.indices.map { ($0, "\(Self.presets[$0].0), \(Self.presets[$0].1)") } + (Self.presets.contains { $0 == (left, right) } ? [] : [(-1, lang.t("your pair", "o seu par"))]))
            FlowLayout(spacing: 12) {
                field(lang.t("first word", "primeira palavra"), $left, RowInk.left)
                field(lang.t("second word", "segunda palavra"), $right, RowInk.right)
            }
            .fixedSize()
            VStack(alignment: .leading, spacing: 10) {
                group(lang.t("only in the first", "só na primeira"), sketch.left.subtracting(shared), RowInk.left)
                group(lang.t("in both", "nas duas"), shared, RowInk.kept)
                group(lang.t("only in the second", "só na segunda"), sketch.right.subtracting(shared), RowInk.right)
            }
            .frame(maxWidth: 520 * scale.figureScale)
            ruler(sketch.similarity)
            FigureNote(lang.t("\(shared.count) in both ÷ \(all) different ones in all = **\(lang.decimal(sketch.similarity, digits: 2))**. The `%` operator \(sketch.similarity >= Self.threshold ? "says **yes**" : "says **no**").",
                              "\(shared.count) nas duas ÷ \(all) diferentes ao todo = **\(lang.decimal(sketch.similarity, digits: 2))**. O operador `%` responde \(sketch.similarity >= Self.threshold ? "**sim**" : "**não**")."), color: Theme.text, lines: .center)
        }
    }

    private func field(_ name: String, _ text: Binding<String>, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            FigureNote(name, color: tint)
            TextField(name, text: Binding(get: { text.wrappedValue }, set: { new in withAnimation(.smooth) { text.wrappedValue = String(new.prefix(12)) } }))
                .accessibilityLabel(name)
                .textFieldStyle(.roundedBorder)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, design: .monospaced))
                .autocorrectionDisabled()
                .frame(width: 138 * scale.figureScale)
        }
    }

    private func group(_ name: String, _ trigrams: Set<String>, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            FigureTitle("\(name) · \(trigrams.count)", color: tint)
            FlowLayout(spacing: 5) {
                if trigrams.isEmpty { FigureNote(lang.t("none", "nenhum")) }
                // O espaço conta como caractere, e precisa aparecer.
                ForEach(trigrams.sorted(), id: \.self) { RowChip(text: $0.replacingOccurrences(of: " ", with: "␣"), tint: tint, look: .lit) }
            }
            .frame(minHeight: 24 * scale.figureScale)
        }
        .accessibilityElement(children: .combine)
    }

    private func ruler(_ value: Double) -> some View {
        let s = scale.figureScale
        return GeometryReader { box in
            let w = box.size.width, y = 26 * s
            ZStack(alignment: .topLeading) {
                Capsule().fill(Theme.fill).frame(width: w, height: 10 * s).position(x: w / 2, y: y)
                Capsule().fill(value >= Self.threshold ? RowInk.kept : RowInk.dropped).frame(width: max(w * value, 1), height: 10 * s).position(x: max(w * value, 1) / 2, y: y)
                Rectangle().fill(Theme.text).frame(width: 2, height: 20 * s).position(x: w * Self.threshold, y: y)
                FigureNote(lang.t("threshold \(lang.decimal(Self.threshold, digits: 1))", "limiar \(lang.decimal(Self.threshold, digits: 1))"), color: Theme.text).fixedSize().position(x: w * Self.threshold, y: 7 * s)
                FigureNote("0").fixedSize().position(x: 4, y: 43 * s)
                FigureNote("1").fixedSize().position(x: w - 4, y: 43 * s)
            }
        }
        .frame(maxWidth: 420 * s)
        .frame(height: 50 * s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Similarity \(lang.decimal(value, digits: 2)), threshold 0.3", "Semelhança \(lang.decimal(value, digits: 2)), limiar 0,3"))
    }
}

// MARK: A restrição de exclusão

/// Uma reserva que o leitor arrasta, contra as que já existem.
private struct ExclusionFigure: View {
    typealias Sketch = BookingSketch

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var start = 22
    @State private var end = 24
    @State private var room = 1
    @State private var closed = false
    /// O período no começo do arrasto da barra inteira.
    @State private var grabbed: Sketch.Period?

    var body: some View {
        let sketch = Sketch(period: .init(start, end), room: room, closed: closed)
        VStack(spacing: 14) {
            FlowLayout(spacing: 16) {
                FigureMenu(lang.t("Try", "Experimente"), selection: Binding(get: { "\(start) \(end) \(room) \(closed)" }, set: choose), options: presets)
                FigureMenu(lang.t("Room", "Sala"), selection: $room.animation(.smooth), options: [(1, "1"), (2, "2")])
                FigureMenu(lang.t("Bounds, for all", "Limites, em todas"), selection: $closed.animation(.smooth), options: [(false, lang.t("[ )  end left out", "[ )  sem o fim")), (true, lang.t("[ ]  end included", "[ ]  com o fim"))])
            }
            timeline(sketch)
            FlowLayout(spacing: 14) {
                Stepper(value: Binding(get: { start }, set: { new in withAnimation(.smooth) { start = min(max(new, Sketch.day.start), end - 1) } })) { FigureNote(lang.t("starts at **\(Sketch.clock(start))**", "começa às **\(Sketch.clock(start))**"), color: Theme.text) }
                    .accessibilityLabel(lang.t("Start", "Começo"))
                    .accessibilityValue(Sketch.clock(start))
                Stepper(value: Binding(get: { end }, set: { new in withAnimation(.smooth) { end = max(min(new, Sketch.day.end), start + 1) } })) { FigureNote(lang.t("ends at **\(Sketch.clock(end))**", "termina às **\(Sketch.clock(end))**"), color: Theme.text) }
                    .accessibilityLabel(lang.t("End", "Fim"))
                    .accessibilityValue(Sketch.clock(end))
            }
            .figureControls()
            table(sketch)
            FigureNote(verdict(sketch), color: Theme.text, reserving: reserving, lines: .center).frame(maxWidth: 560 * scale.figureScale)
        }
    }

    private var presets: [(String, String)] {
        let cases = [(22, 24, 1, false), (23, 25, 1, false), (23, 25, 1, true), (28, 30, 2, false)]
        let named = cases.map { c in
            ("\(c.0) \(c.1) \(c.2) \(c.3)", "\(Sketch.clock(c.0)) – \(Sketch.clock(c.1)), " + lang.t("room", "sala") + " \(c.2)" + (c.3 ? ", [ ]" : ""))
        }
        let now = "\(start) \(end) \(room) \(closed)"
        return named + (named.contains { $0.0 == now } ? [] : [(now, lang.t("your booking", "a sua reserva"))])
    }

    private func choose(_ key: String) {
        let parts = key.split(separator: " ")
        withAnimation(.smooth) {
            start = Int(parts[0])!
            end = Int(parts[1])!
            room = Int(parts[2])!
            closed = parts[3] == "true"
        }
    }

    // MARK: A régua

    private func timeline(_ sketch: Sketch) -> some View {
        let s = scale.figureScale, lane = 30 * s, gap = 6 * s, top = 18 * s, tag = 46 * s
        let day = Sketch.day, slots = CGFloat(day.end - day.start)
        return GeometryReader { box in
            let slot = (box.size.width - tag - 8) / slots
            let x = { (half: Int) in tag + CGFloat(half - day.start) * slot }
            let y = { (row: Int) in top + CGFloat(row) * (lane + gap) + lane / 2 }
            ZStack(alignment: .topLeading) {
                ForEach(Array(stride(from: day.start, through: day.end, by: 4)), id: \.self) { half in
                    FigureNote("\(half / 2)h").fixedSize().position(x: x(half), y: 7 * s)
                    Rectangle().fill(Theme.hairline).frame(width: 1, height: 4 * (lane + gap)).position(x: x(half), y: top + 2 * (lane + gap))
                }
                ForEach(1...2, id: \.self) { n in
                    FigureNote(lang.t("room \(n)", "sala \(n)"), color: n == room ? Theme.text : Theme.secondary).fixedSize().position(x: tag / 2 - 3, y: y(n - 1))
                }
                FigureNote(lang.t("new", "nova"), color: RowInk.work).fixedSize().position(x: tag / 2 - 3, y: y(2))
                FigureNote(lang.t("free", "livre"), color: RowInk.kept).fixedSize().position(x: tag / 2 - 3, y: y(3))
                ForEach(Sketch.bookings) { booking in
                    let hit = sketch.conflicts(booking)
                    bar(booking.name, x(booking.period.start), x(booking.period.end), y(booking.room - 1), lane, tint: hit ? RowInk.dropped : RowInk.left, lit: hit)
                        .opacity(booking.room == room ? 1 : 0.5)
                }
                ForEach(sketch.free, id: \.self) { span in
                    bar("", x(span.period.start), x(span.period.end), y(3), lane * 0.5, tint: RowInk.kept, lit: false)
                }
                ForEach([start, end], id: \.self) { half in
                    Path { $0.move(to: CGPoint(x: x(half), y: y(room - 1))); $0.addLine(to: CGPoint(x: x(half), y: y(2))) }
                        .stroke(RowInk.work.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                Color.clear.contentShape(.rect)
                    .frame(width: x(end) - x(start), height: lane + 8)
                    .pointerStyle(.grabIdle)
                    .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("day"))
                        .onChanged { drag in
                            let from = grabbed ?? Sketch.Period(start, end), length = from.end - from.start
                            grabbed = from
                            let moved = from.start + Int((drag.translation.width / slot).rounded())
                            withAnimation(.snappy(duration: 0.15)) {
                                start = min(max(moved, day.start), day.end - length)
                                end = start + length
                            }
                        }
                        .onEnded { _ in grabbed = nil })
                    .position(x: (x(start) + x(end)) / 2, y: y(2))
                bar(lang.t("new", "nova"), x(start), x(end), y(2), lane, tint: RowInk.work, lit: true).allowsHitTesting(false)
                handle(x(start), y(2), lane) { start = min(max(half(at: $0, tag, slot), day.start), end - 1) }
                handle(x(end), y(2), lane) { end = max(min(half(at: $0, tag, slot), day.end), start + 1) }
            }
            .coordinateSpace(.named("day"))
        }
        .frame(maxWidth: 640 * s)
        .frame(height: top + 4 * (lane + gap))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("New booking from \(Sketch.clock(start)) to \(Sketch.clock(end)) in room \(room). Free: \(free(sketch))", "Reserva nova das \(Sketch.clock(start)) às \(Sketch.clock(end)) na sala \(room). Livre: \(free(sketch))"))
    }

    private func half(at x: CGFloat, _ tag: CGFloat, _ slot: CGFloat) -> Int { Sketch.day.start + Int(((x - tag) / slot).rounded()) }

    private func bar(_ name: String, _ from: CGFloat, _ to: CGFloat, _ y: CGFloat, _ height: CGFloat, tint: Color, lit: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return shape.fill(tint.opacity(lit ? 0.32 : 0.18))
            .overlay(shape.strokeBorder(tint.opacity(lit ? 1 : 0.6), lineWidth: lit ? 1.6 : 1))
            .overlay { Text(name).font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(Theme.text).fixedSize() }
            .frame(width: max(to - from, 1), height: height)
            .position(x: (from + to) / 2, y: y)
    }

    private func handle(_ x: CGFloat, _ y: CGFloat, _ height: CGFloat, move: @escaping (CGFloat) -> Void) -> some View {
        Capsule().fill(RowInk.work)
            .frame(width: 5, height: height * 0.8)
            .frame(width: 18, height: height + 8)
            .contentShape(.rect)
            .pointerStyle(.columnResize)
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("day")).onChanged { drag in withAnimation(.snappy(duration: 0.15)) { move(drag.location.x) } })
            .position(x: x, y: y)
    }

    // MARK: Os operadores

    private func table(_ sketch: Sketch) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 5) {
            GridRow {
                FigureNote(lang.t("booking", "reserva"))
                FigureTitle("sala_id =", mono: true)
                FigureTitle("&&", mono: true)
                FigureTitle("-|-", mono: true)
            }
            ForEach(Sketch.bookings) { booking in
                let hit = sketch.conflicts(booking)
                GridRow {
                    FigureNote("**\(booking.name)**  \(text(booking.period, starts: true, ends: closed))", color: hit ? RowInk.dropped : Theme.text).fixedSize()
                    TruthBox(value: booking.room == room ? .yes : .no, look: hit ? .lit : .idle, size: 10.5)
                    TruthBox(value: sketch.overlaps(booking.period, sketch.period) ? .yes : .no, look: hit ? .lit : .idle, size: 10.5)
                    TruthBox(value: sketch.touches(booking.period, sketch.period) ? .yes : .no, size: 10.5)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func text(_ period: Sketch.Period, starts: Bool, ends: Bool) -> String {
        (starts ? "[" : "(") + "\(Sketch.clock(period.start)),\u{00A0}\(Sketch.clock(period.end))" + (ends ? "]" : ")")
    }

    private func free(_ sketch: Sketch) -> String {
        sketch.free.map { text($0.period, starts: $0.startsClosed, ends: $0.endsClosed) }.joined(separator: "  ")
    }

    private var reserving: [String] {
        [(22, 24, 1, false), (23, 25, 1, true), (28, 30, 2, false), (16, 36, 1, true), (16, 36, 2, false)].map { verdict(Sketch(period: .init($0.0, $0.1), room: $0.2, closed: $0.3)) }
    }

    private func verdict(_ sketch: Sketch) -> String {
        let names = sketch.conflict.map(\.name).joined(separator: ", ")
        let free = lang.t(" Free in room \(sketch.room): \(free(sketch)).", " Livre na sala \(sketch.room): \(free(sketch)).")
        let both = sketch.closed && sketch.room == 1 ? lang.t(" With `[ ]`, not even Ana and Bruno could coexist: both hold 10:00.", " Com `[ ]`, nem a Ana e o Bruno caberiam juntos: os dois incluem as 10:00.") : ""
        if !names.isEmpty {
            return lang.t("**Rejected** (`23P01`): with \(names), `=` and `&&` are both true.", "**Recusada** (`23P01`): com \(names), `=` e `&&` são verdadeiros ao mesmo tempo.") + both + free
        }
        return lang.t("**Accepted**: no booking makes `=` and `&&` true at the same time.", "**Aceita**: nenhuma reserva torna `=` e `&&` verdadeiros ao mesmo tempo.") + both + free
    }
}
