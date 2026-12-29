import Foundation
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// O cache e a lista de livres das figuras, passo a passo, contra o `Pager` de referência.

private struct Moment: Decodable, Equatable, Sendable {
    let pages: [Int]
    let dirty: [Int]
    let reads: Int
    let writes: Int
}

private func pager(_ requests: [PageCache.Request], capacity: Int) async throws -> [Moment] {
    let calls = requests.map { request in
        switch request {
        case .page(let n): "() => pager.page(\(n))"
        case .change(let n): "() => pager.markDirty(pager.page(\(n)))"
        case .flush: "() => pager.flush()"
        }
    }.joined(separator: ", ")
    return try await runPieces("""
    const disk = new Disk(), first = new Pager(disk, 50);
    while (first.pageCount < 8) first.allocate();
    first.flush();
    const pager = new Pager(disk, \(capacity)), reads = disk.reads, writes = disk.writes;
    return [\(calls)].map(call => {
      call();
      const pages = pager.cachedPages();
      return { pages, dirty: pages.filter(n => pager.isDirty(n)), reads: disk.reads - reads, writes: disk.writes - writes };
    });
    """, as: [Moment].self)
}

@Test func pageCacheFigureIsThePager() async throws {
    let figure = PageCache.frames.dropFirst().map { frame in
        Moment(pages: frame.cache.pages, dirty: frame.cache.pages.filter(frame.cache.dirty.contains), reads: frame.cache.reads, writes: frame.cache.writes)
    }
    #expect(try await pager(PageCache.story, capacity: 3) == figure)
}

@Test(arguments: RepeatedScan.capacities)
func scanFigureIsThePager(capacity: Int) async throws {
    let figure = RepeatedScan.run(capacity)
    let engine = try await pager(RepeatedScan.requests.map(PageCache.Request.page), capacity: capacity)
    #expect(engine.map(\.pages) == figure.map(\.pages))
    #expect(engine.last?.reads == figure.filter { !$0.hit }.count)
    #expect(engine.last?.reads == (capacity < 4 ? 8 : 4))
}

/// A mesma regra, num arquivo de 512 bytes por página: cabem 120 folhas num tronco, e 130 livres pedem dois.
@Test func freelistFigureIsThePager() async throws {
    struct Step: Decodable, Equatable { let trunks: [[Int]]; let count: Int; let page: Int }
    let pages = Array(3...132)
    let real = try await runPieces("""
    const pager = new Pager(new Disk(), 500);
    while (pager.pageCount < 140) pager.allocate();
    const step = page => {
      const trunks = [];
      for (let n = getU32(pager.page(1).data, 32); n; n = getU32(pager.page(n).data, 0)) {
        const d = pager.page(n).data;
        trunks.push([n, ...Array.from({ length: getU32(d, 4) }, (_, i) => getU32(d, 8 + 4 * i))]);
      }
      return { trunks, count: getU32(pager.page(1).data, 36), page };
    };
    return \(pages).map(n => { pager.free(n); return step(n); }).concat(Array.from({ length: 131 }, () => step(pager.allocate().number)));
    """, pageSize: 512, as: [Step].self)

    var list = ToyFreelist(leavesPerTrunk: 512 / 4 - 8, pageCount: 140)
    func step(_ page: Int) -> Step { Step(trunks: list.trunks.map { [$0.id] + $0.leaves }, count: list.count, page: page) }
    var figure: [Step] = []
    for page in pages {
        list.free(page)
        figure.append(step(page))
    }
    for _ in 0..<131 {
        let page = list.allocate()
        figure.append(step(page))
    }
    #expect(real == figure)
    #expect(real[129].trunks.count == 2)
    #expect(ToyFreelist.full.trunks.map { [$0.id] + $0.leaves } == [[6, 10, 3, 8], [5, 9, 4, 7]])
}
