import Foundation
import Testing
@testable import DatabaseCore
@testable import DatabaseUI

/// Um arquivo feito pelas peças: sem os 12 bytes que o SQLite da Apple reserva no fim de cada página
/// dos arquivos que ele cria, e que mudariam todas as contas.
private func pocketFile(_ script: String, at url: URL) async throws {
    let base64 = try await engineShot("""
    const db = new Database(new Disk(), 5000);
    \(script)
    const bytes = db.disk.bytes(), digits = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
    let out = '';
    for (let i = 0; i < bytes.length; i += 3) {
      const n = bytes[i] << 16 | (bytes[i + 1] ?? 0) << 8 | (bytes[i + 2] ?? 0);
      out += digits[n >> 18] + digits[n >> 12 & 63] + (i + 1 < bytes.length ? digits[n >> 6 & 63] : '=') + (i + 2 < bytes.length ? digits[n & 63] : '=');
    }
    return out;
    """, as: String.self)
    try #require(Data(base64Encoded: base64)).write(to: url)
}

@Test func overflowFigureSplitsLikeSQLite() async throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "overflow-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let empty = folder.appending(path: "empty.db")
    try await pocketFile("db.exec('CREATE TABLE t(x TEXT)');", at: empty)

    for payload in [300, 4_061, 4_062, 4_580, 4_581, 8_153, 8_154, 8_400, 10_000, 16_000] {
        let split = OverflowSplit(payload: payload)
        let file = folder.appending(path: "\(payload).db")
        try FileManager.default.copyItem(at: empty, to: file)
        // O registro é o tamanho do cabeçalho, o tipo serial e o texto; o tipo é 2n + 13.
        let text = try #require((payload - 4..<payload).first { n in 1 + varint(2 * n + 13).count + n == payload })
        do {
            let db = try SQLiteConnection(file)
            #expect(db.run("INSERT INTO t VALUES (printf('%.*c', \(text), 'x'))") == 0)
        }
        let bytes = [UInt8](try Data(contentsOf: file))
        let page = { (n: Int) in Array(bytes[(n - 1) * 4_096..<n * 4_096]) }
        let number = { (b: ArraySlice<UInt8>) in b.reduce(0) { $0 << 8 | Int($1) } }
        let leaf = page(OverflowSplit.leaf)
        // A célula: o tamanho do registro, o rowid 1 e os bytes que ficaram.
        let cell = number(leaf[8..<10]), start = cell + varint(payload).count + 1
        #expect(Array(leaf[cell..<start]) == varint(payload) + [1])
        guard !split.chain.isEmpty else {
            #expect(start + payload <= 4_096 && bytes.count == 2 * 4_096)
            continue
        }
        #expect(leaf[(start + split.local - 1)] == UInt8(ascii: "x"))
        var next = number(leaf[(start + split.local)..<(start + split.local + 4)]), chain: [Int] = []
        while next != 0, chain.count < 10 {
            #expect(next == OverflowSplit.leaf + 1 + chain.count)
            let overflow = page(next)
            chain.append(overflow[4...].count { $0 == UInt8(ascii: "x") })
            next = number(overflow[0..<4])
        }
        #expect(chain == split.chain, "\(payload)")
    }
}

private func varint(_ value: Int) -> [UInt8] {
    var bytes = [UInt8(value & 127)], rest = value >> 7
    while rest > 0 { bytes.insert(UInt8(rest & 127) | 128, at: 0); rest >>= 7 }
    return bytes
}

@Test func vacuumFigureCountsWhatTheFilesHave() async throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "vacuum-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let fill = """
    db.exec('CREATE TABLE t (id INTEGER PRIMARY KEY, v TEXT)');
    const pad = 'x'.repeat(90);
    for (let i = 0; i < 20000; i += 500) db.exec('INSERT INTO t VALUES ' + Array.from({ length: 500 }, (_, k) => `(${i + k + 1},'${pad}')`).join(','));
    """
    let remove = "const pager = db.connection('A').pager; for (let i = 1; i <= 20000; i++) if (i % 20) deleteRow(pager, 2, i); pager.flush();"
    let first = folder.appending(path: "first.db"), pocket = folder.appending(path: "pocket.db")
    try await pocketFile(fill, at: first)
    try await pocketFile(fill + remove, at: pocket)

    let expect = { (map: FileMap, db: SQLiteConnection) in
        #expect(db.ints("PRAGMA page_count") == [map.file])
        #expect(db.ints("PRAGMA freelist_count") == [map.free])
        #expect(Set(db.ints("SELECT pageno FROM dbstat WHERE name = 't'")) == map.table)
        #expect(Set(db.ints("SELECT pageno FROM dbstat WHERE name = 't' AND pagetype = 'internal'")) == map.interior)
        #expect(db.ints("SELECT count(*) FROM t") == [map.rows])
        #expect(db.ints("SELECT CAST(round(100.0 * avg(4096 - unused) / 4096) AS INTEGER) FROM dbstat WHERE name = 't' AND pagetype = 'leaf'") == [Int((map.full * 100).rounded())])
    }
    expect(.pocket, try SQLiteConnection(pocket))
    let db = try SQLiteConnection(first)
    expect(.filled, db)
    db.run("DELETE FROM t WHERE id % 20 <> 0")
    expect(.sqlite, db)
    db.run("VACUUM")
    expect(.vacuumed, db)
}
