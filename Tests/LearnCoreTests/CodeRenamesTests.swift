import Foundation
import Testing
@testable import LearnCore

/// Code saved before the version with English names, swapped on opening.
@MainActor
struct CodeRenamesTests {
    private func renames(_ course: CourseID, _ names: [String: [String: String]]) throws -> CodeRenames {
        CodeRenames(names: names, grammar: try #require(CodeRenames.Grammar(course)))
    }

    @Test func onlyTheNamesChange() throws {
        let rust = try renames(.rust, ["a": ["somar": "add", "nome": "name"]])
        #expect(rust.rename("fn somar(nome: &str) { // somar o nome\n    println!(\"nome: {nome}, {{nome}}\", );\n}", in: "a")
            == "fn add(name: &str) { // somar o nome\n    println!(\"nome: {name}, {{nome}}\", );\n}")
        #expect(rust.rename("fn somar() {}", in: "b") == "fn somar() {}")
        let shell = try renames(.shell, ["a": ["notas.txt": "grades.txt"]])
        #expect(shell.rename("sort \"notas.txt\" # notas.txt\n", in: "a") == "sort \"grades.txt\" # notas.txt\n")
    }

    /// Two names don't become one, unless the course itself does that.
    @Test func aNameAlreadyTakenStays() throws {
        let go = try renames(.go, ["a": ["texto": "text", "soma": "!sum"]])
        #expect(go.rename("text := texto; sum(soma)", in: "a") == "text := texto; sum(sum)")
        #expect(go.rename("x := texto", in: "a") == "x := text")
    }

    @Test func anObjectKeyCanHaveItsOwnName() throws {
        let parsers = try renames(.parsers, ["regex": ["classe": "charClass", "classe:": "class"]])
        #expect(parsers.rename("return { classe: classe() }; `${classe()}`", in: "regex") == "return { class: charClass() }; `${charClass()}`")
    }

    @Test func sqlIgnoresCaseAndReadsNamesInStrings() throws {
        let sql = try renames(.sql, ["": ["pedidos": "orders", "valor": "amount"], "c01-x1": ["valor": "value", "'pedidos'": "'orders'"]])
        #expect(sql.rename("SELECT Valor FROM PEDIDOS WHERE s = 'pedidos' -- pedidos") == "SELECT amount FROM ORDERS WHERE s = 'pedidos' -- pedidos")
        #expect(sql.rename("SELECT valor, 'pedidos'::regclass", in: "c01-x1") == "SELECT value, 'orders'::regclass")
    }

    struct State: Codable, RenamableProgress {
        var code: [String: String] = [:]
        var hasEnglishNames = true
        mutating func renameCode(_ rename: (String, String) -> String) {
            for (id, text) in code { code[id] = rename(text, id) }
        }
    }

    /// Only once, with the earlier file kept alongside; the English one, which never had Portuguese
    /// names, stays as it is.
    @Test func aSavedFileIsRenamedOnce() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("learn-things-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let old = Data(#"{"code":{"estoque-baixo":"SELECT nome FROM produtos"},"hasEnglishNames":false}"#.utf8)
        let pt = root.appendingPathComponent("progresso.json"), en = root.appendingPathComponent("progress-en.json")
        for url in [pt, en] { try old.write(to: url) }

        let file = ProgressFile<State>(url: pt, course: .sql)
        #expect(file.load()?.code == ["estoque-baixo": "SELECT name FROM products"])
        file.flush()
        #expect(try Data(contentsOf: root.appendingPathComponent("progresso.before-english-names.json")) == old)

        // What the learner writes afterwards stays as written.
        file.save(State(code: ["estoque-baixo": "SELECT 1 AS produtos"]))
        file.flush()
        #expect(ProgressFile<State>(url: pt, course: .sql).load()?.code == ["estoque-baixo": "SELECT 1 AS produtos"])
        #expect(ProgressFile<State>(url: en, course: .sql).load()?.code == ["estoque-baixo": "SELECT nome FROM produtos"])
    }

    @Test(arguments: [CourseID.rust, .go, .shell, .parsers, .sql]) func everyCourseHasItsNames(_ course: CourseID) {
        #expect(CodeRenames(for: course) != nil)
    }
}
