import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// The tree that grows, shrinks and splits, step by step.
enum TreeGrowthFigures: String, FigureGroup {
    case grows = "tree-grows"
    case shrinks = "tree-shrinks"
    case copyOrPromote = "split-copy-or-promote"

    var body: some View {
        switch self {
        case .grows: TreeGrowsFigure()
        case .shrinks: TreeShrinksFigure()
        case .copyOrPromote: CopyOrPromoteFigure()
        }
    }
}

extension AppLanguage {
    /// "1, 2 e 3" or "1, 2 and 3".
    func list(_ items: [Int], _ text: (Int) -> String = { "\($0)" }) -> String {
        let words = items.map(text)
        guard words.count > 1 else { return words.first ?? "" }
        return words.dropLast().joined(separator: ", ") + t(" and ", " e ") + words.last!
    }
}

/// What is counted of a tree at each step.
private struct TreeTally: View {
    @Environment(\.appLanguage) private var lang
    let tree: ToyTree

    var body: some View {
        FlowLayout(spacing: 8) {
            ValueChip(name: lang.t("pages", "páginas"), value: "\(tree.pages.count)")
            ValueChip(name: lang.t("levels", "níveis"), value: "\(tree.levels.count)", tint: TokenPalette.keyword)
            ValueChip(name: lang.t("leaves full", "folhas cheias"), value: "\(Int((tree.fill * 100).rounded()))%", tint: TokenPalette.string)
        }
        .monospacedDigit()
    }
}

private struct TreeGrowsFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var story = TreeStory.ordered

    var body: some View {
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("Arrival order and split", "Ordem de chegada e divisão"), selection: $story, options: [
                (.ordered, lang.t("In order", "Em ordem")),
                (.likeSQLite, lang.t("In order, SQLite's way", "Em ordem, como o SQLite")),
                (.shuffled, lang.t("Shuffled", "Embaralhadas")),
            ])
            let frames = story.frames, stage = TreeStaging(words: .init(lang))
            // The same size in the three stories: switching from one to another doesn't move the
            // rest of the page.
            let size = stage.size(TreeStory.allCases.flatMap(\.frames))
            FigureSteps(notes: frames.map(note), pace: .milliseconds(2200)) { step in
                VStack(spacing: 12) {
                    StageView(scene: stage.scene(frames[step], in: size), size: size, spoken: TreeStaging.spoken(frames[step].tree, lang))
                    TreeTally(tree: frames[step].tree)
                }
            }
            .id(story)
        }
    }

    private func note(_ frame: TreeFrame) -> String {
        switch frame.event {
        case .fits(let rows) where rows.count == 4 && frame.tree.pages.count == 1:
            return lang.t("Rows \(lang.list(rows)) go in. A leaf of this toy tree holds 4 rows, so the whole table is one page, page 2.",
                          "Entram as linhas \(lang.list(rows)). Uma folha desta árvore de brinquedo guarda 4 linhas, então a tabela inteira é uma página só, a 2.")
        case .fits(let rows):
            return rows.count == 1
                ? lang.t("Row \(rows[0]) fits in the leaf where it belongs. No other page changes.", "A linha \(rows[0]) cabe na folha onde deve ficar. Nenhuma outra página muda.")
                : lang.t("Rows \(lang.list(rows)) fit in the leaves where they belong. No other page changes.", "As linhas \(lang.list(rows)) cabem nas folhas onde devem ficar. Nenhuma outra página muda.")
        case .crowded(let row, let page, let left, let right):
            if story == .likeSQLite {
                return lang.t("Row **\(row)** arrives, the largest in the table, and leaf \(page) is full. SQLite does not cut in the middle: it leaves the leaf as it is and sets only the new row apart.",
                              "Chega a linha **\(row)**, a maior da tabela, e a folha \(page) está cheia. O SQLite não corta no meio: deixa a folha como está e separa só a linha nova.")
            }
            return lang.t("Row **\(row)** arrives and leaf \(page) is full. The cut falls on the row where the sum reaches half: \(lang.list(left)) on one side, \(lang.list(right)) on the other.",
                          "Chega a linha **\(row)**, e a folha \(page) está cheia. O corte cai na linha em que a soma chega à metade: \(lang.list(left)) de um lado, \(lang.list(right)) do outro.")
        case .rootHalves(let left, let right):
            return lang.t("The page that filled is the root, and its number cannot change. So the two parts go to new pages, \(left) and \(right), and page 2 is left to hold keys.",
                          "Quem encheu foi a raiz, e o número dela não pode mudar. Então as duas partes vão para páginas novas, a \(left) e a \(right), e a página 2 fica para guardar chaves.")
        case .halves(let page, let new, let moved):
            return moved.count == 1
                ? lang.t("Row \(moved[0]) goes to a new page, \(new). The parent does not know about it yet.", "A linha \(moved[0]) vai para uma página nova, a \(new). O pai ainda não sabe que ela existe.")
                : lang.t("Rows \(lang.list(moved)) go to a new page, \(new), and page \(page) keeps the others. The parent does not know about \(new) yet.",
                         "As linhas \(lang.list(moved)) vão para uma página nova, a \(new), e a \(page) fica com as outras. O pai ainda não sabe da \(new).")
        case .copied(let key, let to, nil):
            return lang.t("A **copy** of \(key), the largest rowid left behind, goes up to page \(to). Row \(key) itself stays in its leaf, and page \(to) now separates one more pair of children.",
                          "Sobe para a página \(to) uma **cópia** do \(key), o maior rowid que ficou à esquerda. A linha \(key) continua na folha, e a página \(to) passa a separar mais um par de filhos.")
        case .copied(let key, _, let rising?):
            return lang.t("The copy of \(key) goes up, and now the root is over the limit: four keys where three fit. In an interior page, the key at the cut, **\(rising)**, stays on neither side.",
                          "Sobe a cópia do \(key), e agora é a raiz que passa do limite: quatro chaves onde cabem três. Numa página interna, a chave do corte, a **\(rising)**, não fica em nenhum dos lados.")
        case .rose(let key, let left, let right):
            return lang.t("**\(key)** goes up and leaves no copy; pages \(left) and \(right) share the other keys. The new level appears on top, and every leaf gets one level deeper at the same time.",
                          "A **\(key)** sobe e não deixa cópia; as páginas \(left) e \(right) dividem as outras chaves. O nível novo nasce em cima, e todas as folhas ficam um nível mais fundas ao mesmo tempo.")
        default:
            return ending
        }
    }

    private var ending: String {
        switch story {
        case .ordered: lang.t("In order, each leaf that splits is never touched again and stays partly empty. With 4 KB pages and 100,000 rows, the pocket database ends up with 4,761 leaves, 52% full.",
                              "Em ordem, cada folha que se divide nunca mais recebe nada e fica com vagas. Com páginas de 4 KB e 100.000 linhas, o banco de bolso termina com 4.761 folhas, 52% cheias.")
        case .likeSQLite: lang.t("The same 16 rows in 5 pages and 2 levels. That is why a table filled in order in SQLite has nearly full leaves: 98.5% in one of a million rows.",
                                 "As mesmas 16 linhas em 5 páginas e 2 níveis. É por isso que uma tabela enchida em ordem no SQLite tem as folhas quase cheias: 98,5% numa de um milhão de linhas.")
        case .shuffled: lang.t("Out of order, the gaps a split leaves get filled later. With 100,000 shuffled rows, the pocket database uses 3,567 leaves, 70% full.",
                               "Fora de ordem, as vagas que uma divisão deixa são ocupadas depois. Com 100.000 linhas embaralhadas, o banco de bolso usa 3.567 folhas, 70% cheias.")
        }
    }
}

private struct TreeShrinksFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let frames = TreeStory.shrinking, stage = TreeStaging(tray: frames.last!.tree.free.count, words: .init(lang))
        let size = stage.size(frames)
        FigureSteps(notes: frames.indices.map { note(frames[$0], first: $0 == 0) }, pace: .milliseconds(2200)) { step in
            VStack(spacing: 12) {
                StageView(scene: stage.scene(frames[step], in: size), size: size, spoken: TreeStaging.spoken(frames[step].tree, lang))
                TreeTally(tree: frames[step].tree)
            }
        }
    }

    private func note(_ frame: TreeFrame, first: Bool) -> String {
        if first { return lang.t("The tree from the last figure with 14 rows. Rows leave from here on.", "A árvore da figura anterior com 14 linhas. Daqui em diante, saem linhas.") }
        return removalNote(frame, lang) ?? lang.t(
            "Three leaves with one row each, and nobody tidies them: the space stays taken. In the 20,000-row table that lost 19 of every 20, that is 956 pages, where SQLite ends up with 31.",
            "Três folhas com uma linha cada, e ninguém as arruma: o espaço continua ocupado. Na tabela de 20.000 linhas que perdeu 19 de cada 20, são 956 páginas, onde o SQLite fica com 31.")
    }
}

/// What each step of a removal does; nil in the last frame, which belongs to the figure.
func removalNote(_ frame: TreeFrame, _ lang: AppLanguage) -> String? {
    switch frame.event {
    case .removed(let rows):
        rows.count == 1
            ? lang.t("Row \(rows[0]) leaves. The leaf still has rows, so nothing else changes.", "Sai a linha \(rows[0]). A folha ainda tem linhas, então nada mais muda.")
            : lang.t("Rows \(lang.list(rows)) leave. Every leaf still has rows, so nothing else changes.", "Saem as linhas \(lang.list(rows)). Toda folha ainda tem linhas, então nada mais muda.")
    case .emptied(let page, let row):
        lang.t("Row \(row) leaves, and leaf \(page) has no rows left. A table that is not empty cannot have an empty leaf.",
               "Sai a linha \(row), e a folha \(page) fica sem nenhuma. Uma tabela que não está vazia não pode ter folha vazia.")
    case .unlinked(let page, let from, let childless):
        childless
            ? lang.t("Page \(page) goes to the free list, and page \(from) loses the key next to it. It has a single child left and **no key**, which the format does not allow.",
                     "A página \(page) vai para a lista de livres, e a \(from) perde a chave do lado. Sobra nela um filho só e **nenhuma chave**, o que o formato não aceita.")
            : lang.t("Page \(page) goes to the free list, and page \(from) loses the key next to it.", "A página \(page) vai para a lista de livres, e a \(from) perde a chave do lado.")
    case .lent(let by, let to, let up, let down, let child):
        lang.t("Its sibling, page \(by), has two keys and **lends** a child, page \(child). Key \(down) comes down from the parent to page \(to), and key \(up) goes up to take its place.",
               "A irmã, a página \(by), tem duas chaves e **empresta** um filho, a página \(child). A chave \(down) desce do pai para a página \(to), e a chave \(up) sobe para o lugar dela.")
    case .joined(let page, let into, let down):
        lang.t("This time the sibling, page \(into), has a single key and cannot lend. The two **merge** in it: key \(down) comes down from the parent between their children, and page \(page) is free.",
               "Desta vez a irmã, a página \(into), tem uma chave só e não pode emprestar. As duas **se juntam** nela: a chave \(down) desce do pai para o meio dos filhos, e a página \(page) fica livre.")
    case .shorter(let child):
        lang.t("The root has a single child, so it takes that child's place and keeps number 2. Page \(child) is free, and the tree loses a level **from the top**, the way it gained it.",
               "A raiz ficou com um filho só, então toma o lugar dele e continua sendo a página 2. A página \(child) fica livre, e a árvore perde um nível **por cima**, como o ganhou.")
    default: nil
    }
}

private struct CopyOrPromoteFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        FigureSteps(notes: notes, tallest: [0], pace: .milliseconds(2400)) { step in
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 36) { sides(step) }.frame(minWidth: 620, idealWidth: 620)
                VStack(spacing: 20) { sides(step) }
            }
        }
    }

    @ViewBuilder private func sides(_ step: Int) -> some View {
        side(lang.t("Table: page 2 is a B+tree", "Tabela: a página 2 é uma B+tree"), EntrySplit.table[step], entries: false, step)
        side(lang.t("Index: page 2 is a B-tree", "Índice: a página 2 é uma B-tree"), EntrySplit.index[step], entries: true, step)
    }

    private func side(_ title: String, _ frame: TreeFrame, entries: Bool, _ step: Int) -> some View {
        var stage = TreeStaging(slot: 24, keySlots: 1, levels: 2, pitch: 82, words: .init(lang))
        stage.entries = entries
        if entries {
            stage.leafTint = PagePalette.color(.indexLeaf)
            stage.interiorTint = PagePalette.color(.indexInterior)
            stage.text = EntrySplit.letter
        }
        let size = stage.size(EntrySplit.table + EntrySplit.index), key = entries ? 4 : 3
        let times = frame.tree.pages.values.reduce(0) { $0 + $1.keys.filter { $0 == key }.count }
        return VStack(spacing: 12) {
            FigureTitle(title, color: stage.interiorTint)
            StageView(scene: stage.scene(frame, in: size), size: size, growth: 1.2, spoken: TreeStaging.spoken(frame.tree, lang, text: stage.text))
            ValueChip(name: entries ? lang.t("entry d is stored", "a entrada d está gravada") : lang.t("key 3 is stored", "a chave 3 está gravada"),
                      value: lang.many(times, "time", "times", "vez", "vezes"), tint: Theme.warn)
        }
    }

    private var notes: [String] {
        [
            lang.t("Four entries in each root, and no room for a fifth: rowids in the table, names in the index.",
                   "Quatro entradas em cada raiz, e nenhuma vaga para a quinta: rowids na tabela, nomes no índice."),
            lang.t("The fifth arrives, and the cut falls in the same place on both sides, after the third.",
                   "Chega a quinta, e o corte cai no mesmo lugar dos dois lados, depois da terceira."),
            lang.t("The left part goes to page 3 and the right part to page 4. In the table all five rows are in the leaves. In the index, **d** is in neither.",
                   "A parte da esquerda vai para a página 3 e a da direita para a 4. Na tabela, as cinco linhas estão nas folhas. No índice, a **d** não está em nenhuma."),
            lang.t("The table's root gets a **copy** of 3, which only says where to turn. The index's root gets the entry **d** itself: a search for d ends right there.",
                   "A raiz da tabela ganha uma **cópia** da 3, que só diz para que lado ir. A do índice ganha a própria entrada **d**: uma busca por d termina ali mesmo."),
        ]
    }
}

/// The fifth entry of a full root, in a table and in an index, both with four frames.
nonisolated enum EntrySplit {
    static let table: [TreeFrame] = {
        var tree = ToyTree()
        for row in 1...4 { _ = tree.insert(row) }
        return [TreeFrame(tree: tree, event: .fits([1, 2, 3, 4]))] + tree.insert(5)
    }()

    static let index: [TreeFrame] = {
        let full = ToyTree(pages: [2: .init(keys: [1, 2, 3, 4])]), five = ToyTree(pages: [2: .init(keys: [1, 2, 3, 4, 5])])
        let halves: [Int: ToyTree.Page] = [3: .init(keys: [1, 2, 3]), 4: .init(keys: [5])]
        let lifted = ToyTree(pages: halves.merging([2: .init(keys: [], children: [3, 4])]) { $1 })
        let done = ToyTree(pages: halves.merging([2: .init(keys: [4], children: [3, 4])]) { $1 })
        return [
            TreeFrame(tree: full, event: .fits([1, 2, 3, 4])),
            TreeFrame(tree: five, event: .crowded(row: 5, page: 2, left: [1, 2, 3], right: [5]), fresh: [5], crowded: 2, cut: 3, moved: [4]),
            TreeFrame(tree: lifted, event: .rootHalves(left: 3, right: 4), waiting: [3, 4], lifting: 4),
            TreeFrame(tree: done, event: .rose(key: 4, left: 3, right: 4), moved: [4]),
        ]
    }()

    static func letter(_ entry: Int) -> String { String(UnicodeScalar(UInt8(96 + entry))) }
}
