import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Capítulo 12: a mesma árvore guardada de quatro jeitos.
enum C12TreeFigures: String, FigureGroup {
    case treeRepresentations = "tree-representations"

    var body: some View {
        switch self {
        case .treeRepresentations: TreeStoreFigure()
        }
    }
}

private struct TreeStoreFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var shape = TreeStore.Shape.adjacency
    @State private var operation = TreeStore.Operation.subtree

    private var reads: Bool { operation == .subtree || operation == .ancestors }

    var body: some View {
        let store = TreeStore(shape, operation)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Stored as", "Guardada como"), selection: $shape, options: TreeStore.Shape.allCases.map { ($0, name($0)) })
                FigurePicker(label: lang.t("Operation", "Operação"), selection: $operation, options: TreeStore.Operation.allCases.map { ($0, name($0)) })
            }
            FigureSteps(notes: notes(shape, operation)) { step in
                VStack(spacing: 12) {
                    QueryText(step == 0 ? "-- " + wish(operation) : store.stages[step].sql, reserving: ["INSERT INTO cat_closure\nVALUES (1, 16, 2), (2, 16, 1), (16, 16, 0)"])
                    StoredTree(shape: shape, stage: store.stages[step])
                }
            }
            .id("\(shape)\(operation)")
            VStack(spacing: 6) {
                Text(reads ? lang.t("index searches to answer", "buscas no índice para responder") : lang.t("rows written", "linhas gravadas"))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                ScoreRow {
                    ForEach(TreeStore.Shape.allCases, id: \.self) { other in
                        let cost = TreeStore(other, operation).cost
                        ScoreTile(cost.names == 0 ? "\(cost.main)" : "\(cost.main) + \(cost.names)", name(other), tint: reads ? AccessInk.kept : AccessInk.now, lit: other == shape, minimum: 72)
                    }
                }
            }
        }
        .animation(.snappy, value: operation)
    }

    private func name(_ shape: TreeStore.Shape) -> String {
        switch shape {
        case .adjacency: lang.t("adjacency", "adjacência")
        case .path: "ltree"
        case .nested: "nested sets"
        case .closure: "closure"
        }
    }

    private func name(_ operation: TreeStore.Operation) -> String {
        switch operation {
        case .subtree: lang.t("subtree", "subárvore")
        case .ancestors: lang.t("ancestors", "ancestrais")
        case .insert: lang.t("insert", "inserir")
        case .move: lang.t("move", "mover")
        }
    }

    private func wish(_ operation: TreeStore.Operation) -> String {
        switch operation {
        case .subtree: lang.t("Eletrônicos and everything below it", "Eletrônicos e tudo abaixo dela")
        case .ancestors: lang.t("the path from the root to Escritório", "o caminho da raiz até Escritório")
        case .insert: lang.t("Tablets (16), under Computadores", "Tablets (16), embaixo de Computadores")
        case .move: lang.t("Computadores moves to Casa", "Computadores vai para Casa")
        }
    }

    private func notes(_ shape: TreeStore.Shape, _ operation: TreeStore.Operation) -> [String] {
        let start = switch shape {
        case .adjacency: lang.t("Each category stores the id of its parent, and nothing else.", "Cada categoria guarda o id do pai, e mais nada.")
        case .path: lang.t("Each category stores the whole path from the root to it.", "Cada categoria guarda o caminho inteiro, da raiz até ela.")
        case .nested: lang.t("Each category stores a stretch of the ruler, and the stretch of a parent contains the ones of its children.", "Cada categoria guarda um trecho da régua, e o trecho do pai contém os dos filhos.")
        case .closure: lang.t("A separate table stores one pair for each ancestor of each category, itself included: 29 pairs.", "Uma tabela à parte guarda um par para cada ancestral de cada categoria, ela mesma inclusive: 29 pares.")
        }
        let work: [String] = switch (operation, shape) {
        case (.subtree, .adjacency): [
            lang.t("The recursive CTE starts from the category itself.", "A CTE recursiva começa pela própria categoria."),
            lang.t("Then come the children. The grandchildren can't be asked for yet: their parents weren't known.", "Depois vêm as filhas. As netas ainda não dá para pedir: ninguém sabia quem eram as mães delas."),
            lang.t("One more round, with one search for each category found in the previous one.", "Mais uma volta, com uma busca para cada categoria achada na volta anterior."),
            lang.t("No one else: it only stops after a round that finds nothing. **7 searches, one level at a time.**", "Mais ninguém: ela só para depois de uma volta que não acha nada. **7 buscas, um nível de cada vez.**"),
        ]
        case (.subtree, .path): [lang.t("“Below Eletrônicos” became “the path starts with 1”: **a single search**, whatever the depth.", "“Abaixo de Eletrônicos” virou “o caminho começa com 1”: **uma busca só**, qualquer que seja a profundidade.")]
        case (.subtree, .nested): [
            lang.t("First, the stretch of Eletrônicos: from 1 to 12.", "Primeiro, o trecho de Eletrônicos: de 1 a 12."),
            lang.t("Everything that starts inside it is below it. The subtree is **one cut of the ruler**.", "Tudo que começa dentro dele está abaixo dela. A subárvore é **um corte da régua**."),
        ]
        case (.subtree, .closure): [
            lang.t("The answer was already written: the six pairs with ancestor 1, side by side in the index.", "A resposta já estava escrita: os seis pares com o ancestral 1, vizinhos no índice."),
            lang.t("The pairs only have ids. To show the names, the join looks up each category: 6 more searches.", "Os pares só têm ids. Para mostrar os nomes, o join procura cada categoria: mais 6 buscas."),
        ]
        case (.ancestors, .adjacency): [
            lang.t("It starts from the category, and reads who its parent is.", "Começa pela categoria, e lê quem é o pai dela."),
            lang.t("One search per level, going up.", "Uma busca por nível, subindo."),
            lang.t("Casa has no parent: it's a root. **3 searches**, one for each level of the path.", "Casa não tem pai: é uma raiz. **3 buscas**, uma por nível do caminho."),
        ]
        case (.ancestors, .path): [lang.t("The path of Escritório already says who they are: 7, 9 and 10. **One search** brings the three rows.", "O caminho de Escritório já diz quem são: 7, 9 e 10. **Uma busca** traz as três linhas.")]
        case (.ancestors, .nested): [
            lang.t("First, the stretch of Escritório: it starts at 17.", "Primeiro, o trecho de Escritório: ele começa em 17."),
            lang.t("The ancestors are the stretches that contain 17. The index finds the ones that end after it, and **5 of the 8 rows read** started after it too: they are thrown away.", "Os ancestrais são os trechos que contêm o 17. O índice acha os que terminam depois dele, e **5 das 8 linhas lidas** também começavam depois: são descartadas."),
        ]
        case (.ancestors, .closure): [
            lang.t("The same table, by the other index: the three pairs with descendant 10.", "A mesma tabela, pelo outro índice: os três pares com o descendente 10."),
            lang.t("And one more search for each name.", "E mais uma busca para cada nome."),
        ]
        case (.insert, .adjacency): [lang.t("**One row.** No other category needs to know about it.", "**Uma linha.** Nenhuma outra categoria precisa saber dela.")]
        case (.insert, .path): [
            lang.t("The new path is the path of the parent plus the id: it needs to be read first.", "O caminho novo é o do pai mais o id: é preciso lê-lo antes."),
            lang.t("**One row**, because Tablets has no one below it.", "**Uma linha**, porque Tablets não tem ninguém embaixo."),
        ]
        case (.insert, .nested): [
            lang.t("To open space at 7, everything to the right moves two places: **13 of the 15 categories** are rewritten.", "Para abrir espaço no 7, tudo que está à direita anda duas casas: **13 das 15 categorias** são regravadas."),
            lang.t("Only then does Tablets go in, from 7 to 8. Any other insertion was waiting for these locks.", "Só então Tablets entra, de 7 a 8. Qualquer outra inserção estava esperando esses locks."),
        ]
        case (.insert, .closure): [
            lang.t("Whoever is above Computadores will also be above Tablets: 1 and 2.", "Quem está acima de Computadores também vai estar acima de Tablets: 1 e 2."),
            lang.t("**Three pairs**, one per ancestor plus the one with itself, and the row of the category.", "**Três pares**, um por ancestral e mais o dela com ela mesma, além da linha da categoria."),
        ]
        case (.move, .adjacency): [lang.t("Only the parent of Computadores changes. The two below it come along **without being touched**.", "Só o pai de Computadores muda. As duas de baixo vão junto **sem serem tocadas**.")]
        case (.move, .path): [lang.t("The old path was inside the path of each descendant: the **whole subtree** is rewritten. Here it's 3 rows; in a big branch, thousands.", "O caminho antigo estava dentro do caminho de cada descendente: a **subárvore inteira** é regravada. Aqui são 3 linhas; num ramo grande, milhares.")]
        case (.move, .nested): [lang.t("The branch goes to the end of Casa, and everything between the old place and the new one closes the gap: **10 rows**.", "O ramo vai para o fim de Casa, e tudo que estava entre o lugar antigo e o novo fecha o buraco: **10 linhas**.")]
        case (.move, .closure): [
            lang.t("The pairs that linked the branch to what was above it leave: 3.", "Saem os pares que ligavam o ramo ao que estava acima dele: 3."),
            lang.t("And in come the ones with the new ancestors: 1 ancestor × 3 categories. The pairs inside the branch didn't change.", "E entram os pares com os ancestrais novos: 1 ancestral × 3 categorias. Os pares de dentro do ramo não mudaram."),
        ]
        }
        return [start] + work
    }
}

/// A árvore, uma categoria por linha, com o que a representação guarda dela do lado.
private struct StoredTree: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let shape: TreeStore.Shape
    let stage: TreeStore.Stage

    private static let ruler = 32

    private var s: CGFloat { scale.figureScale }
    private var line: CGFloat { 22 * s }
    private var font: Font { Theme.scaled(12, scale: scale, maxFactor: 1.4) }
    private var mono: Font { Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 0) {
                Text("id").frame(width: 28 * s, alignment: .leading)
                Text(lang.t("category", "categoria")).frame(width: 128 * s, alignment: .leading)
                Text(title).lineLimit(1).minimumScaleFactor(0.8)
            }
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(Theme.secondary)
            .padding(.horizontal, 8)
            VStack(spacing: 0) {
                ForEach(stage.rows) { row($0) }
                // O lugar da linha que ainda vai entrar.
                if stage.rows.count == TreeStore.stored.count { Color.clear.frame(height: line) }
            }
            legend
        }
        .frame(maxWidth: 440 * s)
    }

    private var title: String {
        switch shape {
        case .adjacency: "pai_id"
        case .path: "caminho"
        case .nested: "lft · rgt"
        case .closure: lang.t("pairs: ancestor → descendant", "pares: ancestral → descendente")
        }
    }

    private func ink(_ cell: TreeStore.Cell) -> Color? {
        stage.written.contains(cell) ? AccessInk.now : stage.erased.contains(cell) || stage.discarded.contains(cell) ? AccessInk.wasted : stage.read.contains(cell) ? AccessInk.kept : nil
    }

    private func row(_ row: TreeStore.Row) -> some View {
        let tint = ink(.node(row.id))
        return HStack(spacing: 0) {
            Text(verbatim: "\(row.id)").font(mono.monospacedDigit()).foregroundStyle(Theme.secondary).frame(width: 28 * s, alignment: .leading)
            HStack(spacing: 5) {
                if row.depth > 0 {
                    Elbow().stroke(Theme.tertiary, lineWidth: 1.25).frame(width: 9 * s, height: line).padding(.leading, (CGFloat(row.depth - 1) * 14 + 4) * s)
                }
                Text(row.name).font(font).fontWeight(tint == nil ? .regular : .semibold).foregroundStyle(tint == nil ? Theme.text : tint!).lineLimit(1).fixedSize()
            }
            .frame(width: 128 * s, alignment: .leading)
            stored(row, tint).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 8)
        .frame(height: line)
        .background((tint ?? .clear).opacity(0.1))
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 0.5) }
        .transition(.opacity)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func stored(_ row: TreeStore.Row, _ tint: Color?) -> some View {
        switch shape {
        case .adjacency:
            Text(verbatim: row.parent.map(String.init) ?? "NULL").font(mono).foregroundStyle(tint ?? (row.parent == nil ? Theme.tertiary : Theme.text))
        case .path:
            Text(row.path).font(mono).foregroundStyle(tint ?? Theme.text)
        case .nested:
            HStack(spacing: 8) {
                Text(verbatim: "\(row.left) · \(row.right)").font(mono.monospacedDigit()).foregroundStyle(tint ?? Theme.text).lineLimit(1).fixedSize().frame(width: 58 * s, alignment: .leading)
                span(row, tint ?? AccessInk.index)
            }
        case .closure:
            HStack(spacing: 4) {
                ForEach(row.ancestors, id: \.self) { ancestor in
                    let pair = ink(.pair(ancestor: ancestor, row.id))
                    Text(verbatim: "\(ancestor)→\(row.id)")
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: pair == nil ? .regular : .bold, design: .monospaced))
                        .strikethrough(stage.erased.contains(.pair(ancestor: ancestor, row.id)))
                        .foregroundStyle(pair == nil ? Theme.secondary : Theme.text).lineLimit(1).fixedSize()
                        .padding(.horizontal, 4).padding(.vertical, 1.5)
                        .background((pair ?? AccessInk.index).opacity(pair == nil ? 0.1 : 0.3), in: RoundedRectangle(cornerRadius: 4))
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder((pair ?? AccessInk.index).opacity(pair == nil ? 0.25 : 1)))
                        .transition(.opacity)
                }
            }
        }
    }

    /// O trecho da categoria numa régua de 1 a 32. O trecho pedido atravessa todas as linhas.
    private func span(_ row: TreeStore.Row, _ tint: Color) -> some View {
        GeometryReader { proxy in
            let unit = proxy.size.width / CGFloat(Self.ruler)
            ZStack(alignment: .leading) {
                if let band = stage.band {
                    Rectangle().fill(AccessInk.now.opacity(0.22))
                        .overlay(alignment: .leading) { Rectangle().fill(AccessInk.now).frame(width: 1) }
                        .overlay(alignment: .trailing) { Rectangle().fill(AccessInk.now).frame(width: 1) }
                        .frame(width: CGFloat(band.count) * unit, height: line).offset(x: CGFloat(band.lowerBound - 1) * unit)
                }
                RoundedRectangle(cornerRadius: 3).fill(tint.opacity(0.4)).overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(tint))
                    .frame(width: CGFloat(row.right - row.left + 1) * unit, height: line * 0.55).offset(x: CGFloat(row.left - 1) * unit)
            }
            .frame(height: line)
        }
        .frame(height: line)
    }

    private var legend: some View {
        HStack(spacing: 14) {
            swatch(AccessInk.kept, lang.t("read", "lida"))
            swatch(AccessInk.now, lang.t("written", "gravada"))
            swatch(AccessInk.wasted, lang.t("thrown away or erased", "descartada ou apagada"))
        }
        .padding(.horizontal, 8).padding(.top, 2)
        .accessibilityHidden(true)
    }

    private func swatch(_ tint: Color, _ name: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2.5).fill(tint.opacity(0.4)).overlay(RoundedRectangle(cornerRadius: 2.5).strokeBorder(tint)).frame(width: 11 * s, height: 11 * s)
            Text(name).font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary).lineLimit(1).fixedSize()
        }
    }
}

private struct Elbow: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.move(to: CGPoint(x: rect.minX, y: rect.minY + 1)); $0.addLine(to: CGPoint(x: rect.minX, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
    }
}
