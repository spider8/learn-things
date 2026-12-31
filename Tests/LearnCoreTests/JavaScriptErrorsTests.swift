import Testing
@testable import LearnCore

struct JavaScriptErrorsTests {
    private func pt(_ raw: String, at marker: String, in code: String, line: Int? = nil) -> (message: String, line: Int?) {
        let position = marker.isEmpty ? code.utf16.count : code.range(of: marker, options: .backwards)!.lowerBound.utf16Offset(in: code)
        return JavaScriptErrors.syntax(raw, position: position, line: line, in: code, language: .pt)
    }

    /// The missing `}` is the `if`'s: the function's closed the `if`, and the file ends with the
    /// function open.
    @Test func aMissingBraceIsFoundByTheIndentation() {
        let error = pt("Unexpected token", at: "", in: "function f() {\n  if (a) {\n    b();\n}\n", line: 5)
        #expect(error.message == "falta um } para fechar o { da linha 2")
        #expect(error.line == 2)
        let method = pt("Unexpected token, expected \";\"", at: "{ return 2", in: "class A {\n  m() {\n    return 1;\n\n  n() { return 2; }\n}\n", line: 5)
        #expect(method.message == "falta um } para fechar o { da linha 2")
    }

    @Test func theOnlyOpenBraceIsTheFunction() {
        #expect(pt("Unexpected token", at: "", in: "function f() {\n  b();\n", line: 3).line == 1)
    }

    @Test func parenthesesAndBrackets() {
        #expect(pt("Unexpected token, expected \",\"", at: ";", in: "const x = (1 + 2;").message == "falta um ) para fechar o ( da linha 1")
        #expect(pt("Unexpected token, expected \",\"", at: ";", in: "const x = [1, 2;").message == "falta um ] para fechar o [ da linha 1")
        #expect(pt("Unexpected token, expected \")\"", at: "{", in: "while (true {\n}\n").message == "falta um ) para fechar o ( da linha 1")
    }

    @Test func aBraceTooMany() {
        #expect(pt("Unexpected token", at: "}", in: "function f() { return 1; }}").message == "sobra um }: não há nada aberto para ele fechar")
        let inside = pt("Unexpected token, expected \";\"", at: "{ return 2", in: "class A {\n  m() {\n    f();\n    }\n  }\n  n() { return 2; }\n}\n", line: 6)
        #expect(inside.line == 4)
    }

    /// Braces inside strings, RegExps and comments don't count.
    @Test func bracesInTextDoNotCount() {
        let code = "const a = '{'; // {\nconst b = /[{(]/;\nconst c = `{${a}`;\nconst d = 3 3;\n"
        let error = pt("Unexpected token, expected \";\"", at: "3;", in: code, line: 4)
        #expect(error.message == "3 não pode vir logo depois de 3: falta um operador ou um ; entre os dois, ou uma palavra está escrita errado")
        #expect(error.line == 4)
    }

    @Test func whatWasFoundAndWhatIsMissing() {
        #expect(pt("Unexpected token, expected \",\"", at: "b:", in: "const x = {a: 1 b: 2};").message == "falta , ou } antes de \"b\"")
        #expect(pt("Unexpected token, expected \":\"", at: "return", in: "switch (a) { case 1 return 2; }").message == "falta : antes de \"return\"")
        #expect(pt("Unexpected token", at: ";", in: "a = 1 +;").message == "; não pode vir depois de +")
        #expect(pt("Unexpected token", at: "else", in: "else { }").message == "\"else\" não pode começar uma instrução")
    }

    @Test func englishSaysWhatIsMissingToo() {
        let error = JavaScriptErrors.syntax("Unexpected token", position: 15, line: 2, in: "function f() {\n", language: .en)
        #expect(error.message == "a } is missing to close the { on line 1")
    }

    @Test(arguments: [
        ("Can't find variable: foo", "não existe nada com o nome \"foo\""),
        ("undefined is not an object (evaluating 'o.a.b')", "algo aqui é undefined, e não um objeto: o.a.b"),
        ("x.f is not a function. (In 'x.f()', 'x.f' is undefined)", "x.f não é uma função: em x.f(), o valor é undefined"),
        ("Unexpected token ';'. const declared variable 'a' must have an initializer.", "a constante \"a\" precisa de um valor na declaração"),
        ("Cannot declare a let variable twice: 'a'.", "\"a\" já foi declarado neste mesmo bloco"),
        ("Unexpected identifier 'x'. import call expects one or two arguments.", "o arquivo não aceita import: ele roda sozinho, com as peças do curso já à mão"),
        ("Unexpected identifier 'f'", "\"f\" não pode vir aqui"),
        ("Invalid character '\\u201c'", "há uma aspa curva no código: use \" ou '"),
        ("Range consisting of offset and length are out of bounds", "o trecho não cabe no destino: a posição mais o tamanho passam do fim"),
        ("Out of bounds access", "a posição fica fora dos bytes"),
        ("Length out of range of buffer", "o trecho pedido passa do fim dos bytes"),
        ("length larger than (2 ** 53) - 1", "o tamanho passa de 2^53 - 1"),
        ("toFixed() argument must be between 0 and 100", "toFixed() só aceita de 0 a 100"),
        ("Spread syntax requires ...iterable not be null or undefined", "os três pontos (...) receberam null ou undefined, e não uma lista"),
        ("página fora do intervalo", "página fora do intervalo"),
    ])
    func engineMessages(message: String, words: String) {
        #expect(JavaScriptErrors.engine(message, language: .pt) == words)
        #expect(JavaScriptErrors.engine(message, language: .en) == message)
    }
}
