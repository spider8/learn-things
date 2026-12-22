import Foundation
import Testing
import LearnCore

/// Os blocos `cola`, `pastas` e `alinhamento` dos capítulos.
struct ChapterDrawingTests {
    @Test func theLastPartOfALineIsTheExplanation() throws {
        let sheet = try CheatSheet("cut -d, -f2     o campo 2\nNF  NR   nº de campos\ncut | tr\ni\\  a\\   insere\n         (no macOS, embaixo)")
        #expect(sheet.rows.map(\.commands) == [["cut -d, -f2"], ["NF", "NR"], ["cut | tr"], ["i\\", "a\\"]])
        #expect(sheet.rows.map(\.explanation) == ["o campo 2", "nº de campos", nil, "insere (no macOS, embaixo)"])
    }

    @Test func cheatSheetErrors() {
        #expect(throws: DrawingParseError.self) { try CheatSheet("\n") }
        let error = #expect(throws: DrawingParseError.self) { try CheatSheet("ls\n   resto", language: .pt) }
        #expect(error?.description == "linha 2: não há explicação acima para continuar")
    }

    @Test func treeKnowsWhereARailGoesOn() throws {
        let tree = try FolderTree("loja/\n  a/\n    x.go   package a\n  b.go")
        #expect(tree.entries.map(\.name) == ["loja/", "a/", "x.go", "b.go"])
        #expect(tree.entries.map(\.depth) == [0, 1, 2, 1])
        #expect(tree.entries.map(\.note) == [nil, nil, "package a", nil])
        #expect(tree.goesOn(after: 2, depth: 1))
        #expect(!tree.goesOn(after: 2, depth: 2))
        #expect(!tree.goesOn(after: 3, depth: 1))
    }

    @Test(arguments: [
        ("a.go\n  b.go", "line 2: a.go is a file: a folder ends in /"),
        ("a/\n    b.go", "line 2: skipped a level"),
        ("a/\n b.go", "line 2: each level is two spaces"),
        ("  a/", "line 1: the first line has no indent"),
        ("", "empty tree"),
    ])
    func treeErrors(_ text: String, _ message: String) {
        let error = #expect(throws: DrawingParseError.self) { try FolderTree(text) }
        #expect(error?.description == message)
    }

    /// Os tamanhos que o `unsafe.Sizeof` do Go dá para as mesmas structs.
    @Test(arguments: [
        ("a: bool 1\nb: int64 8\nc: bool 1", 24, [1, -7, 8, 1, -7]),
        ("b: int64 8\na: bool 1\nc: bool 1", 16, [8, 1, 1, -6]),
        ("a: bool 1\nb: int16 2\nc: bool 1\nd: int32 4", 12, [1, -1, 2, 1, -3, 4]),
        ("a: bool 1", 1, [1]),
    ])
    func fieldsStartAtAMultipleOfTheirSize(_ fields: String, _ size: Int, _ segments: [Int]) throws {
        let layout = try #require(try StructLayout.parse("--- S\n" + fields).first)
        #expect(layout.size == size)
        #expect(layout.words.joined().map { $0.field == nil ? -$0.count : $0.count } == segments)
    }

    @Test(arguments: [
        ("a: bool 1", "linha 1: esperava `--- nome` antes"),
        ("--- S\na: bool", "linha 2: esperava `campo: tipo bytes`"),
        ("--- S\na: string 16", "linha 2: um campo tem 1, 2, 4 ou 8 bytes"),
        ("--- S", "linha 1: S não tem campos"),
    ])
    func layoutErrors(_ text: String, _ message: String) {
        let error = #expect(throws: DrawingParseError.self) { try StructLayout.parse(text, language: .pt) }
        #expect(error?.description == message)
    }
}
