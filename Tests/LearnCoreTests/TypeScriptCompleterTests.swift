import Foundation
@testable import LearnCore
import Testing

/// O autocomplete por texto e posição: `|` é o cursor.
struct TypeScriptCompleterTests {
    private static let scanner = """
    /** Percorre um texto. */
    declare class Scanner {
        #private;
        /** O texto. */
        readonly src: string;
        constructor(src: string);
        /**
         * Espia um caractere
         * SEM consumir.
         * @param k quantos à frente
         */
        peek(k?: number): string;
        eof(): boolean;
        match(p: string | RegExp): string | null;
        private secret: number;
        static from(text: string): Scanner;
    }
    interface Token { type: string; value: any; start: number }
    type Shape = { kind: 'circle'; radius: number } | { kind: 'box'; side: number; 'border-top': number };
    declare function lex(src: string): Token[];
    """
    private let completer = TypeScriptCompleter(language: .pt, libraries: [.init(scanner, showsDocs: true)])

    private func list(_ marked: String, requested: Bool = false) -> CompletionList? {
        // O último `|`: os de antes podem ser de uma união.
        let cursor = (marked as NSString).range(of: "|", options: .backwards)
        return completer.complete((marked as NSString).replacingCharacters(in: cursor, with: ""), at: cursor.location, requested: requested)
    }

    private func names(_ marked: String, requested: Bool = false) -> [String] { list(marked, requested: requested)?.items.map(\.name) ?? [] }

    /// O caso que o usuário relatou: o código inicial do primeiro exercício de Parsers.
    @Test func dotAfterTheScannerListsItsMethods() throws {
        let found = try #require(list("let s: Scanner;\nfunction digit(): void {\n  s.|\n}\n"))
        #expect(found.items.map(\.name) == ["src", "peek", "eof", "match"])
        #expect(found.range.length == 0)
        let peek = found.items[1]
        #expect(peek.signature == "peek(k?: number): string")
        #expect(peek.doc == "Espia um caractere SEM consumir.")
        #expect(peek.insertion == "peek()" && peek.caret == 5)
        #expect(found.items[2].insertion == "eof()" && found.items[2].caret == 5, "sem parâmetros, o cursor passa dos parênteses")
        #expect(found.items[0].insertion == "src")
    }

    @Test func typingFilters() throws {
        let code = "let s: Scanner;\ns.%|\n"
        func typed(_ word: String) -> [String] { names(code.replacingOccurrences(of: "%", with: word)) }
        #expect(typed("ma") == ["match"])
        #expect(typed("P") == ["peek"])
        #expect(typed("e") == ["eof", "peek"], "primeiro quem começa, depois quem contém")
        #expect(typed("zz").isEmpty)
        #expect(typed("src").isEmpty, "já escrito: o Enter volta a ser do editor")
        #expect(try #require(list("let s: Scanner;\ns.ma|")).range == NSRange(location: 18, length: 2))
    }

    @Test func theTypedCaseComesFirst() {
        #expect(Set(names("Math.s|").prefix(3)) == ["sign", "sin", "sqrt"])
        #expect(names("Math.S|").first == "SQRT2")
    }

    @Test func aGetterReadsAsAProperty() throws {
        let item = try #require(list("class P { get size(): number { return 1 } set size(v: number) {} } new P().|")?.items.first)
        #expect(item.signature == "size: number" && item.kind == .property && item.insertion == "size")
        #expect(names("class P { get size(): number { return 1 } set size(v: number) {} } new P().|") == ["size"])
    }

    /// Trocar o nome de uma chamada que já existe não duplica os parênteses.
    @Test func keepsTheParenthesesAlreadyThere() throws {
        #expect(try #require(list("let s: Scanner; s.pe|(1)")).items[0].insertion == "peek")
    }

    @Test(arguments: [
        ("const s = new Scanner('x'); s.|", "peek"),
        ("function f(s: Scanner) { s.| }", "peek"),
        ("const f = (s: Scanner) => { s.| }", "peek"),
        ("const f = (s: Scanner | null) => s?.|", "peek"),
        ("lex('a')[0].|", "start"),
        ("lex('a').|", "map"),
        ("lex('a').map(t => t.|)", "start"),
        ("lex('a').map(t => t.start).filter(n => n.|)", "toFixed"),
        ("for (const t of lex('a')) { t.| }", "start"),
        ("for (const t of lex('a')) t.|", "start"),
        ("const [first] = lex('a'); first.|", "start"),
        ("const { type } = lex('a')[0]; type.|", "slice"),
        ("const m = new Map<string, Token[]>(); m.get('a')!.|", "push"),
        ("const m = new Map<string, Token>(); for (const [k, t] of m) t.|", "start"),
        ("let s: Scanner; s.match('a')?.|", "length"),
        ("let s: Scanner; const t = s.match('a') ?? ''; t.|", "length"),
        ("'a,b'.|", "split"),
        ("/a/g.|", "test"),
        ("[1, 2].|", "push"),
        ("`a${lex('x')[0].|}`", "start"),
        ("Math.|", "floor"),
        ("JSON.|", "parse"),
        ("Scanner.|", "from"),
        ("const o = { a: 1, b: { c: 'x' } }; o.b.|", "c"),
        ("function f() { return new Scanner('') } f().|", "peek"),
        ("const n = 1 + 2; n.|", "toFixed"),
        ("(lex('a') as Token[]).|", "push"),
        ("class P { private toks: Token[] = []; go() { this.toks[0].| } }", "start"),
        ("class P { constructor(private readonly s: Scanner) {} go() { this.s.| } }", "peek"),
        ("class P { private a = 1; go() { this.| } }", "a"),
        ("class A { x = 1 } class B extends A { go() { this.| } }", "x"),
        ("let s: Scanner;\nfunction f() {\n  s.|\n  s.peek();\n}", "peek"),
        ("let s: Scanner;\nif (s.|", "peek"),
    ])
    func findsTheType(_ code: String, _ expected: String) {
        #expect(names(code).contains(expected), "\(code) → \(names(code))")
    }

    @Test(arguments: [
        "// s.|", "/* s.| */", "'s.|'", "`s.|`", "/s.|/", "let s: Scanner; '|", "1.|", "let x: any; x.|", "unknownThing.|", "let s: Scanner; s|", "s.|",
        "let s: Scanner; /* fim */ // s.|",
    ])
    func staysQuiet(_ code: String) {
        #expect(list(code) == nil, "\(code) → \(names(code))")
    }

    @Test func hidesWhatCannotBeReached() {
        #expect(!names("let s: Scanner; s.|").contains("secret"))
        #expect(names("class P { private a = 1; #b = 2; c = 3 } new P().|") == ["c"])
        #expect(names("let x: Shape; x.|") == ["kind", "radius", "side"])
    }

    /// Com o método aberto, a classe vai até o fim do arquivo, e o que vem depois não é membro dela.
    @Test func anOpenMethodDoesNotTurnTheRestOfTheFileIntoMembers() {
        let open = "class S {\n  pos = 0;\n  peek() {\n    return this.|\n\n  eof() { return true; }\n}\n"
        for rest in ["function parse(s: string) { let x = 1; return x; }", "async function parse() {}", "let a = 1;", "const a = 1;",
                     "type Comando = string;", "interface Comando { nome: string }", "class Outra { b = 1 }", "export function parse() {}"] {
            #expect(names(open + rest + "\nlet z = 1;\n") == ["pos", "peek"], "\(rest)")
        }
    }

    /// `type`, `let` e as outras também são nomes de campo e de método.
    @Test func aMemberNamedLikeADeclarationKeepsTheClassGoing() {
        let methods = "class P { type() { return 1 } function(): void {} static class() {} fim = 1; go() { this.| } }"
        #expect(names(methods) == ["type", "function", "fim", "go"])
        #expect(names("class P { let = 1; const: number = 2; type?: string; fim = 1; go() { this.| } }") == ["let", "const", "type", "fim", "go"])
        #expect(names("class P {\n  let\n  type\n  fim = 1\n  go() { this.| }\n}") == ["let", "type", "fim", "go"], "sem ponto e vírgula")
        #expect(names("interface T { type: string; let: number; fim: number } let t: T; t.|") == ["type", "let", "fim"])
    }

    /// O nome mais de dentro esconde o de fora, como no JavaScript.
    @Test func innerNamesWin() {
        #expect(names("let s: Scanner; function f(s: Token) { s.| }").contains("start"))
        #expect(names("let s: Scanner; function f(s: Token) {} s.|").contains("peek"))
        #expect(names("class Scanner { mine() {} } let s: Scanner; s.|") == ["mine"], "a classe do aluno vence a do curso")
    }

    @Test func genericSignaturesShowTheRealType() throws {
        let push = try #require(list("lex('a').pus|")?.items.first)
        #expect(push.signature.contains("Token[]"), "\(push.signature)")
    }

    @Test func controlSpaceListsTheNamesInScope() {
        let found = names("let total = 0; function soma(a: number) { const parte = 1; | }", requested: true)
        #expect(Array(found.prefix(2)) == ["parte", "a"])
        #expect(found.contains("total") && found.contains("soma") && found.contains("Scanner") && found.contains("Math"))
        #expect(names("let total = 0; to|", requested: true).first == "total")
    }

    /// Código pela metade, em qualquer ponto do corte, não pode travar nem derrubar o editor.
    @Test func survivesEveryPrefix() {
        let code = Self.scanner + "\nconst f = <T>(x: T[], g = (a, b) => a ? `x${b.c[0]}y` : { a, ...b }) => x.map(({ q: [w] }) => w as Map<string, T>);\nclass A<T> extends B<T> { get x() { return this.y } static { } }"
        let ns = code as NSString
        for length in 0...ns.length { _ = completer.complete(ns.substring(to: length), at: length, requested: true) }
    }

    /// As declarações da linguagem são as mesmas nos dois idiomas, todas com explicação.
    @Test func builtinsMatchAcrossLanguages() throws {
        let read = try AppLanguage.allCases.map {
            TSSource(id: 0, text: try String(contentsOf: LearnResources.typeScriptBuiltins($0), encoding: .utf8), isLibrary: true)
        }
        #expect(read[0].types.count > 15)
        #expect(Set(read[0].types.keys) == Set(read[1].types.keys))
        for (name, type) in read[0].types {
            #expect(type.members.map(\.signature) == read[1].types[name]?.members.map(\.signature), "\(name)")
            for member in type.members + (read[1].types[name]?.members ?? []) { #expect(!member.doc.isEmpty, "\(name).\(member.name)") }
        }
    }
}
