import Foundation
import Testing
@testable import ParsersCore
import LearnCore

// Os dois idiomas têm o mesmo curso: mesmos capítulos, blocos, exercícios e testes, e nenhum
// trecho de um idioma esquecido no outro.

private func json(_ language: AppLanguage, _ file: String) throws -> [String: Any] {
    let data = try Data(contentsOf: ResourceLocator.directory(for: language).appendingPathComponent(file))
    return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

/// O esqueleto de um capítulo: tipo e identificadores de cada bloco, na ordem.
private func skeleton(_ chapter: [String: Any]) -> [String] {
    let blocks = chapter["blocks"] as? [[String: Any]] ?? []
    return blocks.map { block in
        let keys = ["type", "id", "anchor", "level"].compactMap { key in block[key].map { "\(key)=\($0)" } }
        let counts = block.compactMap { key, value in (value as? [Any]).map { "\(key)#\($0.count)" } }.sorted()
        return (keys + counts).joined(separator: " ")
    }
}

@Test func guideHasTheSameShapeInBothLanguages() throws {
    let en = try #require(try json(.en, "guide.json")["chapters"] as? [[String: Any]])
    let pt = try #require(try json(.pt, "guide.json")["chapters"] as? [[String: Any]])
    #expect(en.map { $0["id"] as? String } == pt.map { $0["id"] as? String })
    for (a, b) in zip(en, pt) {
        #expect(skeleton(a) == skeleton(b), "\(a["id"] ?? "?")")
    }
    let enCode = try #require(try json(.en, "guide.json")["rdCode"] as? [String: Any])
    let ptCode = try #require(try json(.pt, "guide.json")["rdCode"] as? [String: Any])
    #expect(Set(enCode.keys) == Set(ptCode.keys))
}

@Test func exercisesHaveTheSameShapeInBothLanguages() throws {
    let en = try ExerciseBook.load(from: ResourceLocator.directory(for: .en))
    let pt = try ExerciseBook.load(from: ResourceLocator.directory(for: .pt))
    #expect(en.modules.count == pt.modules.count)
    #expect(en.exercises.map(\.id) == pt.exercises.map(\.id))
    for (a, b) in zip(en.exercises, pt.exercises) {
        #expect(a.module == b.module, "\(a.id)")
        #expect(a.level == b.level, "\(a.id)")
        #expect(a.hints.count == b.hints.count, "\(a.id)")
        #expect(a.links.map(\.url) == b.links.map(\.url), "\(a.id)")
        #expect(a.examples.map(\.input) == b.examples.map(\.input), "\(a.id)")
        #expect(a.examples.map { $0.note == nil } == b.examples.map { $0.note == nil }, "\(a.id)")
        // As entradas podem ter textos traduzidos (print "médio" e print "medium"); o resto é igual.
        #expect(a.tests.count == b.tests.count, "\(a.id)")
        #expect(a.tests.map(\.reject) == b.tests.map(\.reject), "\(a.id)")
        #expect(a.tests.map(\.pos) == b.tests.map(\.pos), "\(a.id)")
    }
}

@Test func libraryHasTheSameShapeInBothLanguages() throws {
    let en = try ScannerLibrary.load(from: ResourceLocator.directory(for: .en))
    let pt = try ScannerLibrary.load(from: ResourceLocator.directory(for: .pt))
    #expect(en.methods.map(\.key) == pt.methods.map(\.key))
    #expect(en.mistakes.count == pt.mistakes.count)
    #expect(en.pick.count == pt.pick.count)
    #expect(en.tokenStream.count == pt.tokenStream.count)
    // A Biblioteca aponta linhas do scanner.ts: os dois arquivos precisam ter as mesmas linhas.
    for file in ["scanner.ts", "scanner.d.ts"] {
        let lines = try AppLanguage.allCases.map { language in
            try String(contentsOf: ResourceLocator.directory(for: language).appendingPathComponent(file), encoding: .utf8)
                .components(separatedBy: "\n").count
        }
        #expect(lines[0] == lines[1], "\(file)")
    }
}

@Test func libraryPageHasTheSameShapeInBothLanguages() throws {
    let en = try ScannerLibrary.load(from: ResourceLocator.directory(for: .en)).page
    let pt = try ScannerLibrary.load(from: ResourceLocator.directory(for: .pt)).page
    #expect(en.summaryTable.head.count == pt.summaryTable.head.count)
    #expect(en.summaryTable.rows.map(\.count) == pt.summaryTable.rows.map(\.count))
    #expect(en.summaryTable.rows.allSatisfy { $0.count == en.summaryTable.head.count })
    // A primeira coluna é o nome dos métodos, igual nos dois idiomas.
    #expect(en.summaryTable.rows.map(\.first) == pt.summaryTable.rows.map(\.first))
    #expect(en.tokenStreamHead.count == 3 && pt.tokenStreamHead.count == 3)
    #expect(en.tokenStreamHead.prefix(2) == pt.tokenStreamHead.prefix(2))
    #expect(en.editorNotes.count == pt.editorNotes.count)
}

private func shape(_ t: GuideTree?) -> [String] {
    guard let t else { return [] }
    return ["\(t.id) \(t.kind) \(t.cls ?? "-")"] + t.children.flatMap(shape)
}

@Test func demosHaveTheSameShapeInBothLanguages() throws {
    let en = try DemoContent.load(from: ResourceLocator.directory(for: .en))
    let pt = try DemoContent.load(from: ResourceLocator.directory(for: .pt))
    // Os ids são os das regiões do mapa em GrammarClassesDemo, da de fora para a de dentro.
    let classIDs = ["cfg", "unamb", "lr1", "lalr", "slr", "lr0", "ll1"]
    #expect(en.grammarClasses.classes.map(\.id) == classIDs)
    #expect(pt.grammarClasses.classes.map(\.id) == classIDs)
    #expect(en.grammarClasses.classes.map(\.grammar) == pt.grammarClasses.classes.map(\.grammar))

    #expect(en.techniquePicks.picks.mapValues(\.rows) == pt.techniquePicks.picks.mapValues(\.rows))

    #expect(en.errorRecovery.map(\.id) == pt.errorRecovery.map(\.id))
    for (a, b) in zip(en.errorRecovery, pt.errorRecovery) {
        #expect(a.source == b.source, "\(a.id)")
        #expect(a.diagnostics.count == b.diagnostics.count, "\(a.id)")
        #expect(shape(a.tree) == shape(b.tree), "\(a.id)")
    }
}

// MARK: Texto esquecido no outro idioma

/// Tudo o que o curso lê de `Resources/parsers/<idioma>/` em JSON.
private let contentFiles = ["guide.json", "exercises.json", "library.json", "library-page.json", "demos.json"]

/// Palavras que só existem em português (ou acentos que o inglês não usa).
private let portuguese = try! NSRegularExpression(
    pattern: #"[ãõçâêôÃÕÇÂÊÔ]|\b(não|é|são|está|então|também|você|uma|para|com|sem|quando|cada|regra|entrada|saída|árvore|esperava|encontrou|depois|isso|essa|esse|aqui|ainda|já|só|pelo|pela|número|função|laço|exercício|capítulo|dica)\b"#,
    options: [.caseInsensitive]
)
/// Palavras comuns que não existem em português.
private let english = try! NSRegularExpression(pattern: #"\b(the|which|you|your|when|with|returns|should|would|there|their)\b"#)

/// Texto corrido de um valor JSON: sem SVG, sem marcação e sem código, que tem nomes próprios.
private func prose(_ value: Any, path: String = "", into out: inout [(String, String)]) {
    switch value {
    case let dict as [String: Any]:
        for (key, v) in dict where !["svg", "url", "anchor", "in", "out", "outShort", "outPretty", "starter",
                                     "solution", "sample", "grammar", "returns", "code", "example", "signature",
                                     "prelude", "factoryPrelude", "declarations", "rdCode", "segments", "spans"].contains(key) {
            prose(v, path: path + "/" + key, into: &out)
        }
    case let list as [Any]:
        for (i, v) in list.enumerated() { prose(v, path: "\(path)[\(i)]", into: &out) }
    case let text as String:
        let plain = text
            .replacingOccurrences(of: #"<svg[\s\S]*?</svg>"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"<(code|pre|kbd)>[\s\S]*?</\1>"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"<[^>]+>"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"https?://\S+"#, with: " ", options: .regularExpression)
        out.append((path, plain))
    default:
        break
    }
}

private func leftovers(_ language: AppLanguage, matching pattern: NSRegularExpression, allowed: Set<String> = []) throws -> [String] {
    var found: [String] = []
    for file in contentFiles {
        var texts: [(String, String)] = []
        prose(try json(language, file), into: &texts)
        // Títulos das fontes citadas ficam no idioma original.
        for (path, text) in texts where !(path.contains("/items[") && path.hasSuffix("/title")) {
            for match in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                let word = String(text[Range(match.range, in: text)!])
                if allowed.contains(word) { continue }
                let around = text.index(text.startIndex, offsetBy: max(0, match.range.location - 30), limitedBy: text.endIndex) ?? text.startIndex
                found.append("\(file)\(path): …\(text[around...].prefix(70))")
            }
        }
    }
    return found
}

@Test func englishContentHasNoPortugueseLeft() throws {
    // "façade" é a palavra inglesa (as árvores red-green do Roslyn); "é" aparece como o
    // caractere que um escape é produz no exercício de JSON.
    let found = try leftovers(.en, matching: portuguese, allowed: ["ç", "é"])
    #expect(found.isEmpty, "\(found.prefix(10).joined(separator: "\n"))")
}

@Test func portugueseContentHasNoEnglishLeft() throws {
    let found = try leftovers(.pt, matching: english)
    #expect(found.isEmpty, "\(found.prefix(10).joined(separator: "\n"))")
}

/// Todo texto de um valor JSON, código e dados de teste incluídos. Ids e âncoras ficam
/// de fora: são os mesmos nos dois idiomas, porque as rotas e o progresso usam eles.
private func allStrings(_ value: Any, path: String = "", into out: inout [(String, String)]) {
    switch value {
    case let dict as [String: Any]:
        for (key, v) in dict where !["svg", "id", "anchor", "chapter", "link", "href"].contains(key) { allStrings(v, path: path + "/" + key, into: &out) }
    case let list as [Any]:
        for (i, v) in list.enumerated() { allStrings(v, path: "\(path)[\(i)]", into: &out) }
    case let text as String:
        out.append((path, text))
    default:
        break
    }
}

@Test func englishCodeAndTestDataHaveNoPortuguese() throws {
    // O teste acima pula código e entradas de teste; aqui entram eles, contra os nomes
    // em português que os exemplos costumavam usar.
    let names = try NSRegularExpression(
        pattern: #"\b(não|esperava|nome|idade|soma|valor|pessoas|apelido|cidade|ola|olá|mundo|fim|linha|coluna|resultado|exemplo|comentário)\b"#,
        options: [.caseInsensitive]
    )
    var found: [String] = []
    for file in contentFiles {
        var texts: [(String, String)] = []
        allStrings(try json(.en, file), into: &texts)
        for (path, whole) in texts {
            // O id de um capítulo é o mesmo nos dois idiomas, e um deles é "mundo-real".
            let text = whole.replacing(/parsers:\/\/chapter\/[a-z0-9-]+/, with: "")
            guard names.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil else { continue }
            found.append("\(file)\(path): \(text.prefix(80))")
        }
    }
    #expect(found.isEmpty, "\(found.prefix(10).joined(separator: "\n"))")
}

@Test func englishLibrarySourceHasNoPortugueseComments() throws {
    for file in ["scanner.ts", "scanner.d.ts"] {
        let text = try String(contentsOf: ResourceLocator.directory(for: .en).appendingPathComponent(file), encoding: .utf8)
        let hits = portuguese.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
            String(text[Range(match.range, in: text)!])
        }
        #expect(hits.isEmpty, "\(file): \(hits.prefix(5))")
    }
}

// MARK: Mensagens do runtime

private func firstOutcome(_ code: String, exercise id: String, test: Int = 0, language: AppLanguage) async throws -> TestOutcome {
    let book = try ExerciseBook.load(from: ResourceLocator.directory(for: language))
    let exercise = try #require(book.exercise(id: id))
    let runner = ExerciseRunner(sources: try RuntimeSources.load(for: language), language: language)
    for await event in runner.suite(code: code, exercise: exercise, tests: [exercise.tests[test]]) {
        if case .test(let outcome) = event { return outcome }
    }
    Issue.record("no outcome")
    throw CancellationError()
}

@Test(arguments: AppLanguage.allCases)
func scannerErrorsSpeakTheSelectedLanguage(_ language: AppLanguage) async throws {
    // "12:30" com um parser que exige "-" no lugar de ":".
    let code = "function parse(src: string) { const s = new Scanner(src); s.expect(/[0-9]+/); s.expect('-'); }"
    let outcome = try await firstOutcome(code, exercise: "hora", language: language)
    let message = try #require(outcome.error?.message)
    #expect(message.contains(language.t("expected \"-\", got \":\"", "esperava \"-\", encontrou \":\"")), "\(message)")
}

@Test(arguments: AppLanguage.allCases)
func runtimeFailuresSpeakTheSelectedLanguage(_ language: AppLanguage) async throws {
    let noParse = try await firstOutcome("const x = 1;", exercise: "hora", language: language)
    #expect(noParse.error?.message == language.t(
        "Define a parse(src) function at the top level.",
        "Defina uma função parse(src) no topo do código."
    ))
    let leftRecursive = """
    let s: Scanner;
    function parse(src: string) { s = new Scanner(src); return expr(); }
    function expr(): number { const l = expr(); s.expect('-'); return l; }
    """
    let loop = try await firstOutcome(leftRecursive, exercise: "subtracao", language: language)
    #expect(loop.error?.message.hasPrefix(language.t("Left recursion: ", "Recursão à esquerda: ")) == true, "\(loop.error?.message ?? "")")
}

@MainActor
@Test(arguments: AppLanguage.allCases)
func diagramStepsSpeakTheSelectedLanguage(_ language: AppLanguage) throws {
    let engine = try GuideEngine(language: language)
    let accepted = try engine.lrTrace("1 + 2")
    #expect(accepted.ok)
    #expect(accepted.steps.last?.msg.contains(language.t("The stack holds the complete tree", "A pilha guarda a árvore completa")) == true)
    let rejected = try engine.recursiveDescent("1 + * 2")
    #expect(!rejected.ok)
    #expect(rejected.steps.last?.msg.hasPrefix(language.t("Syntax error: ", "Erro de sintaxe: ")) == true)
    let english = try engine.recursiveDescent("(1 + 2) * 3").steps.map(\.msg).joined(separator: " ")
    if language == .en {
        #expect(portuguese.firstMatch(in: english, range: NSRange(english.startIndex..., in: english)) == nil, "\(english.prefix(200))")
    }
}
