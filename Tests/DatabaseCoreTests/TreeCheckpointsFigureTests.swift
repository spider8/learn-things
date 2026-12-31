import Foundation
import JavaScriptCore
import PieceCore
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// What the figures of the tree checkpoints show is what the reference pieces do.

/// Reads a tree from the pages: each interior page's keys and the rowid of each leaf's first row.
private let readTree = """
const read = n => {
  const page = pager.page(n);
  if (page.isLeaf) return { keys: page.cells().map(leafRowid), children: [] };
  const cells = page.cells();
  return { keys: cells.map(interiorKey), children: [...cells.map(interiorChild), page.rightChild].map(read) };
};
"""

private struct Node: Decodable, Equatable, Sendable {
    let keys: [Int]
    let children: [Node]

    init(_ tree: ToyTree, page: Int = ToyTree.root) {
        keys = tree.pages[page]!.keys
        children = tree.pages[page]!.children.map { Node(tree, page: $0) }
    }
}

private func evaluate<T: Decodable & Sendable>(_ script: String, as type: T.Type) async throws -> T {
    let output = await engine.pieces.perform { () -> String? in
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else { return nil }
        for (name, source) in [("kernel", sources.kernel), ("pieces", sources.pieces)] {
            guard let js = try? engine.pieces.compiled(PieceScript(name: name, source: source)) else { return nil }
            ctx.evaluateScript(js)
        }
        let value = ctx.evaluateScript("JSON.stringify((function () { const pager = new Pager(new Disk(), 64); \(readTree) \(script) })())")
        return ctx.exception.map { "exception: \($0)" } ?? value?.toString()
    }
    return try JSONDecoder().decode(type, from: Data(try #require(output).utf8))
}

/// One leaf per rowid, as in the checkpoint test. 35 is the leaf that empties.
@Test func lendingFigureMatchesDeleteRow() async throws {
    let trees = try await evaluate("""
    const leaf = id => fill(pager.allocate(), PageKind.TABLE_LEAF, [leafCell(id, encodeRecord([id]))], 0).number;
    const inner = ids => {
      const pages = ids.map(leaf);
      return fill(pager.allocate(), PageKind.TABLE_INTERIOR, pages.slice(0, -1).map((n, i) => interiorCell(n, ids[i])), pages[pages.length - 1]).number;
    };
    const [a, b, c] = [[10, 20, 30], [35, 40], [50, 60]].map(inner);
    const root = fill(pager.allocate(), PageKind.TABLE_INTERIOR, [interiorCell(a, 30), interiorCell(b, 40)], c).number;
    const before = read(root);
    deleteRow(pager, root, 35);
    return [before, read(root)];
    """, as: [Node].self)
    let frames = TreeStory.lending
    #expect(Node(frames[0].tree) == trees[0])
    #expect(Node(frames.last!.tree) == trees[1])
    guard case .lent(_, _, let up, let down, _) = frames.last!.event else { Issue.record("a última cena é a do empréstimo"); return }
    #expect((up, down) == (20, 30))
}

@Test func cutFigureMatchesInsertRow() async throws {
    struct Split: Decodable, Sendable { let cells: [Int]; let tree: Node }
    for sample in SplitCut.Sample.allCases {
        let cut = SplitCut.sample(sample)
        let split = try await evaluate("""
        const letters = \(SplitCut.letters[sample]!);
        const root = pager.allocate();
        root.init(PageKind.TABLE_LEAF);
        letters.forEach((n, i) => insertRow(pager, root.number, i + 1, ['s'.repeat(n)]));
        return { cells: letters.map((n, i) => leafCell(i + 1, encodeRecord(['s'.repeat(n)])).length + 2), tree: read(root.number) };
        """, as: Split.self)
        #expect(split.cells == cut.cells)
        #expect(split.tree.children.map(\.keys.count) == [cut.left, cut.right], "\(sample)")
    }
    #expect(SplitCut.sample(.even).total == 4173)
    let large = SplitCut.sample(.largeFirst)
    #expect(large.total == 4148 && large.sum(11) == 3078)
}
