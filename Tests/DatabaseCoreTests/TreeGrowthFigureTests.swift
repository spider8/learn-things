import Foundation
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// A árvore de brinquedo das figuras contra as peças de referência, numa página de 64 bytes. Com um rowid
/// de 8 bytes e um registro de 3, cabem nela exatamente 4 linhas por folha e 3 chaves por página interna.
private struct Dump: Decodable, Sendable {
    struct Page: Decodable, Sendable { let number: Int; let keys: [Int]; let children: [Int] }
    let pages: [Page]
    let free: Int

    var tree: [Int: ToyTree.Page] {
        Dictionary(uniqueKeysWithValues: pages.map { ($0.number, .init(keys: $0.keys, children: $0.children)) })
    }
}

private func toyDumps(_ script: String) async throws -> [Dump] {
    try await runPieces("""
    const pager = new Pager(Disk.fromBytes(new Uint8Array(PAGE_SIZE)), 1000), base = 2 ** 49, out = [];
    const root = pager.allocate();
    root.init(PageKind.TABLE_LEAF);
    const dump = () => {
      const pages = [], visit = n => {
        const page = pager.page(n), cells = page.cells();
        const children = page.isLeaf ? [] : [...cells.map(interiorChild), page.rightChild];
        pages.push({ number: n, keys: cells.map(page.isLeaf ? leafRowid : interiorKey).map(k => k - base), children });
        children.forEach(visit);
      };
      visit(root.number);
      out.push({ pages, free: getU32(pager.page(1).data, Header.FREELIST_COUNT) });
    };
    const insert = id => insertRow(pager, root.number, base + id, [null, null]);
    \(script)
    return out;
    """, pageSize: 64, as: [Dump].self)
}

@Test(arguments: [TreeStory.ordered, .shuffled])
func theGrowingFigureSplitsLikeInsertRow(_ story: TreeStory) async throws {
    let dumps = try await toyDumps("for (const id of \(story.rows)) { insert(id); dump(); }")
    var tree = ToyTree()
    for (row, dump) in zip(story.rows, dumps) {
        _ = tree.insert(row)
        #expect(tree.pages == dump.tree, "linha \(row)")
    }
    #expect(story.frames.last!.tree == tree)
}

@Test func theShrinkingFigureTidiesLikeDeleteRow() async throws {
    let removed = [13, 14, 10, 11, 12, 1, 2, 4, 5, 7, 8]
    let dumps = try await toyDumps("for (let id = 1; id <= 14; id++) insert(id); for (const id of \(removed)) { deleteRow(pager, root.number, base + id); dump(); }")
    var tree = ToyTree()
    for row in 1...14 { _ = tree.insert(row) }
    #expect(TreeStory.shrinking[0].tree == tree)
    for (row, dump) in zip(removed, dumps) {
        _ = tree.remove(row)
        #expect(tree.pages == dump.tree, "linha \(row)")
        #expect(tree.free.count == dump.free)
    }
    #expect(TreeStory.shrinking.last!.tree == tree)
}

/// O desenho e as notas contam a mesma história: o que se vê a cada passo tem de levar ao seguinte.
@Test(arguments: TreeStory.allCases)
func theGrowingFigureLosesNoRow(_ story: TreeStory) {
    var seen = 0
    for frame in story.frames {
        #expect(frame.tree.rows == frame.tree.rows.sorted())
        #expect(frame.tree.rows.count >= seen)
        seen = frame.tree.rows.count
        let depth = frame.tree.levels
        #expect(depth.dropLast().joined().allSatisfy { !frame.tree.pages[$0]!.isLeaf } && depth.last!.allSatisfy { frame.tree.pages[$0]!.isLeaf })
    }
    #expect(seen == 16)
}

/// O atalho do SQLite: a maior linha de todas não parte a folha cheia. O `sqlite3` confirma, com páginas de
/// 512 bytes em que cabem 4 linhas.
@Test func theQuickSplitIsWhatSQLiteDoes() throws {
    let sql = """
    PRAGMA page_size=512; CREATE TABLE t(x INTEGER PRIMARY KEY, s TEXT);
    WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM n WHERE i<16) INSERT INTO t SELECT i, printf('%.*c', 100, 'x') FROM n;
    SELECT group_concat(ncell, ' ') FROM (SELECT ncell FROM dbstat WHERE name='t' AND pagetype='leaf' ORDER BY path);
    """
    let tree = TreeStory.likeSQLite.frames.last!.tree
    #expect(try sqlite3(sql) == tree.leaves.map { "\(tree.pages[$0]!.keys.count)" }.joined(separator: " "))
}

@Test func theFifthEntryIsCopiedInATableAndPromotedInAnIndex() async throws {
    // Com textos de 900 letras, uma página de 4 KB guarda quatro entradas, como as da figura.
    let trees = try await runPieces("""
    const pager = new Pager(new Disk(), 64), table = pager.allocate(), index = pager.allocate();
    table.init(PageKind.TABLE_LEAF);
    index.init(PageKind.INDEX_LEAF);
    for (let i = 1; i <= 5; i++) {
      const text = String.fromCharCode(96 + i).repeat(900);
      insertRow(pager, table.number, i, [text]);
      indexInsert(pager, index.number, [text, i]);
    }
    const levels = (n, key) => {
      const page = pager.page(n), below = page.isLeaf ? [] : [...page.cells().map(interiorChild), page.rightChild];
      return [page.cells().map((cell, i) => key(page, cell, i)), ...below.flatMap(child => levels(child, key))];
    };
    return [
      levels(table.number, (page, cell) => page.isLeaf ? leafRowid(cell) : interiorKey(cell)),
      levels(index.number, (page, cell, i) => indexKey(page, i)[1]),
    ];
    """, as: [[[Int]]].self)
    for (tree, frames) in zip(trees, [EntrySplit.table, EntrySplit.index]) {
        let drawn = frames.last!.tree
        #expect(tree == drawn.levels.joined().map { drawn.pages[$0]!.keys })
    }
}
