import Foundation
import JavaScriptCore
import PieceCore
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// O que as figuras dos checkpoints da árvore mostram é o que as peças de referência fazem.

/// Lê uma árvore das páginas: as chaves de cada interna e o rowid da primeira linha de cada folha.
private let readTree = """
const read = n => {
  const page = pager.page(n);
  if (page.isLeaf) return { keys: page.cells().map(leafRowid), children: [] };
  const cells = page.cells();
  return { keys: cells.map(interiorKey), children: [...cells.map(interiorChild), page.rightChild].map(read) };
};
"""

private struct Node: Decodable, Sendable {
    let keys: [Int]
    let children: [Node]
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

/// Uma folha por rowid, como no teste do checkpoint. O 35 é a folha que se esvazia.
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
    let names = [10: "A", 20: "B", 30: "C", 40: "D", 50: "E", 60: "F"]
    func drawn(_ node: Node) -> KeyTree {
        node.children.isEmpty ? .leaf(names[node.keys[0]] ?? "?") : .interior(node.keys, node.children.map(drawn))
    }
    // A foto de antes ainda tem a folha do 35; a figura mostra a página depois de perdê-la.
    guard case .interior(let rootKeys, var children) = drawn(trees[0]) else { Issue.record("a raiz é interna"); return }
    #expect(children[1] == .interior([35], [.leaf("?"), .leaf("D")]))
    children[1] = .interior([], [.leaf("D")])
    #expect(KeyTree.interior(rootKeys, children) == .beforeLending)
    #expect(drawn(trees[1]) == .afterLending)
}

@Test func cutFigureMatchesInsertRow() async throws {
    let cut = SplitCut.example
    struct Split: Decodable, Sendable { let cell: Int; let tree: Node }
    let split = try await evaluate("""
    const root = pager.allocate();
    root.init(PageKind.TABLE_LEAF);
    for (let id = 1; id <= \(cut.count); id++) insertRow(pager, root.number, id, ['s'.repeat(100)]);
    return { cell: leafCell(1, encodeRecord(['s'.repeat(100)])).length + 2, tree: read(root.number) };
    """, as: Split.self)
    #expect(split.cell == cut.cell)
    #expect(split.tree.children.map(\.keys.count) == [cut.left, cut.right])
    #expect(cut.total == 4173 && cut.half == 2086.5)
}
