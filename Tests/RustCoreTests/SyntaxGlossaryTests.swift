import CodeCore
import LearnCore
@testable import RustCore
import Testing

/// Each explanation of an error without a code, provoked with a real program: the message is the
/// one the installed rustc writes today, and a new version that changes the wording shows up here.
@Suite struct RustSyntaxGlossaryTests {
    /// The code goes inside `main`; with a leading `@`, it's the whole file.
    static let provoked: [(id: String, code: String)] = [
        ("falta-ponto-e-virgula", "let x = 5\nprintln!(\"{x}\");"),
        ("falta-ponto-e-virgula", "println!(\"a\")\nlet x = 1;"),
        ("falta-ponto-e-virgula", "let x = 5\nlet y = 6;"),
        ("falta-ponto-e-virgula", "let x = 5 let y = 2;"),
        ("falta-ponto-e-virgula", "@use std::fs\nfn main() {}"),
        ("falta-fechar", "@fn main() {\n    println!(\"a\");\n"),
        ("falta-fechar", "if true {\n    println!(\"a\");"),
        ("fecho-trocado", "println!(\"a\";"),
        ("fecho-trocado", "let v = [1, 2);"),
        ("fecho-sobrando", "println!(\"a\"));"),
        ("fecho-sobrando", "}"),
        ("aspas-simples", "let s = 'abc';"),
        ("aspas-simples", "println!('abc');"),
        ("aspas-simples", "let c = 'a;"),
        ("aspas-simples", "let a = '';"),
        ("aspas-curvas", "println!(“a”);"),
        ("campos-com-virgula", "struct P { x: i32; y: i32; }"),
        ("for-de-outra-linguagem", "for i 0..3 { }"),
        ("for-de-outra-linguagem", "for (int i = 0; i < 3; i++) { }"),
        ("falta-virgula", "struct P {\n    x: i32\n    y: i32\n}"),
        ("falta-virgula", "struct P { x: i32, y: i32 }\nlet p = P { x: 1 y: 2 };"),
        ("falta-virgula", "fn f(a: i32, b: i32) {}\nf(1 2);"),
        ("falta-virgula", "fn f(a: i32 b: i32) {}"),
        ("falta-virgula", "let x = 1;\nprintln!(\"{}\" x);"),
        ("falta-virgula", "match 1 {\n    1 => println!(\"a\")\n    _ => println!(\"b\")\n}"),
        ("falta-virgula", "let a = [1 2];"),
        ("parametro-sem-tipo", "fn f(a) {}"),
        ("seta-do-retorno", "fn f() : i32 { 1 }"),
        ("seta-do-match", "match 1 {\n    1 -> println!(\"a\"),\n    _ => {}\n}"),
        ("palavra-de-outra-linguagem", "@function f() {}\nfn main() {}"),
        ("palavra-de-outra-linguagem", "@func main() {}"),
        ("palavra-de-outra-linguagem", "@def main() {}"),
        ("palavra-de-outra-linguagem", "@class A {}\nfn main() {}"),
        ("fora-de-funcao", "@let x = 5;\nfn main() {}"),
        ("fora-de-funcao", "@import std;\nfn main() {}"),
        ("variavel-sem-let", "var x = 5;"),
        ("variavel-sem-let", "mut x = 5;"),
        ("let-incompleto", "let x 5;"),
        ("let-incompleto", "let i32 x = 5;"),
        ("let-incompleto", "let x: i32 5;"),
        ("nome-invalido", "let type = 5;"),
        ("nome-invalido", "let 1a = 5;"),
        ("nome-invalido", "@fn (a: i32) {}\nfn main() {}"),
        ("falta-valor", "let x = ;"),
        ("falta-valor", "do { } while true;"),
        ("falta-abrir-chave", "if true println!(\"a\");"),
        ("falta-abrir-chave", "if true { } else println!(\"a\");"),
        ("sem-incremento", "let mut x = 1;\nx++;"),
        ("sem-incremento", "let mut x = 1;\nx--;"),
        ("sem-incremento", "let mut x = 1;\n++x;"),
        ("operadores-logicos", "if true and false { }"),
        ("operadores-logicos", "if true or false { }"),
        ("operadores-logicos", "if not true { }"),
        ("operadores-logicos", "let x = true;\nif not x { }"),
        ("operador-inexistente", "if 1 === 1 { }"),
        ("sem-ternario", "let x = true ? 1 : 2;"),
        ("comparacao-em-cadeia", "let a = 1 < 2 < 3;"),
        ("comparacao-em-cadeia", "let v = Vec<i32>::new();"),
        ("const-sem-tipo", "@const X = 5;\nfn main() {}"),
        ("const-sem-tipo", "@static X = 5;\nfn main() {}"),
        ("println-sem-modelo", "let x = 1;\nprintln!(x);"),
        ("println-contagem", "println!(\"{} {}\", 1);"),
        ("println-contagem", "println!(\"a\", 1);"),
        ("println-contagem", "println!(\"{}\", 1, 2, 3);"),
        ("println-chaves", "println!(\"{\");"),
        ("println-chaves", "println!(\"a }\");"),
        ("esperava-outra-coisa", "if true {} elseif false {}"),
        ("esperava-outra-coisa", "let x = 1;\nx y;"),
        ("E0423", "println(\"a\");"),
        ("E0423", "struct P { x: i32 }\nlet p = P;"),
        ("E0601", "@fn Main() {}"),
        ("E0758", "@/* a\nfn main() {}"),
        ("E0765", "println!(\"a);"),
    ]

    @Test(.enabled(if: toolchain != nil), arguments: provoked) func everySyntaxErrorHasItsExplanation(_ item: (id: String, code: String)) async throws {
        let code = item.code.hasPrefix("@") ? String(item.code.dropFirst()) : "fn main() {\n" + item.code + "\n}\n"
        let error = try #require(await RustRunner(toolchain: toolchain!).run(code).errors.first, "compilou: \(code)")
        for language in AppLanguage.allCases {
            #expect(RustLanguage().glossary(for: error, in: language)?.id == item.id, "\(error.message)\n\(code)")
        }
    }

    @Test func everyExplanationIsProvoked() {
        #expect(Set(ErrorGlossary.patterns.map(\.key)).isSubset(of: Self.provoked.map(\.id)))
    }

    /// A warning, or an error with a code the glossary doesn't have, doesn't get another one's explanation.
    @Test func onlySyntaxErrorsAreReadByTheirMessage() {
        func entry(_ level: Diagnostic.Level, _ code: String?) -> GlossaryEntry? {
            RustLanguage().glossary(for: Diagnostic(id: 1, level: level, message: "expected `;`, found `x`", code: code), in: .pt)
        }
        #expect(entry(.error, nil)?.id == "falta-ponto-e-virgula")
        #expect(entry(.error, "E9999") == nil)
        #expect(entry(.warning, nil) == nil)
    }
}
