import Foundation
import Testing
import CodeCore
@testable import GoCore
import LearnCore

/// Os dois cursos têm a mesma forma: mesmos capítulos, exercícios, testes, opções e respostas.
/// Só o texto muda, e com ele os nomes do código.
@Suite struct Parity {
    let pt = courses[.pt]!
    let en = courses[.en]!

    @Test func sameChaptersAndExercises() {
        #expect(pt.chapters.map(\.id) == en.chapters.map(\.id))
        #expect(pt.exercises.map(\.id) == en.exercises.map(\.id))
        for (a, b) in zip(pt.chapters, en.chapters) {
            #expect(a.exercises.map(\.id) == b.exercises.map(\.id), "\(a.id)")
        }
    }

    /// Os blocos de código são os mesmos, na mesma ordem e com as mesmas marcas. O trecho do
    /// `erro:` pode mudar, porque cita nomes do código, que são traduzidos.
    @Test func chaptersHaveTheSameShape() {
        for (a, b) in zip(pt.chapters, en.chapters) {
            #expect(shape(a.text) == shape(b.text), "\(a.id): blocos de código")
            #expect(headings(a.text).count == headings(b.text).count, "\(a.id): títulos")
        }
    }

    @Test func exercisesHaveTheSameShape() {
        for (a, b) in zip(pt.exercises, en.exercises) {
            #expect(a.kind == b.kind, "\(a.id): tipo")
            #expect(a.options["race"] == b.options["race"], "\(a.id): detector de corridas")
            #expect(a.tests.count == b.tests.count, "\(a.id): testes")
            #expect(a.hints.count == b.hints.count, "\(a.id): dicas")
            #expect(a.forbidden.map(\.word) == b.forbidden.map(\.word), "\(a.id): palavras proibidas")
            #expect(a.prediction?.options.map(\.id) == b.prediction?.options.map(\.id), "\(a.id): opções")
            #expect(a.prediction?.answer == b.prediction?.answer, "\(a.id): resposta")
            #expect((a.prediction?.expect.error == nil) == (b.prediction?.expect.error == nil), "\(a.id): erro esperado")
            #expect(a.prediction?.expect.panics == b.prediction?.expect.panics, "\(a.id): pânico esperado")
            #expect((a.prediction?.expect.output == nil) == (b.prediction?.expect.output == nil), "\(a.id): saída esperada")
        }
    }

    /// O arquivo do aluno tem nome inglês, e nenhum sufixo que o Go leia como restrição de
    /// plataforma (`_test`, `_linux`, `_arm64`…): um arquivo desses some da compilação.
    @Test func englishFilesHaveGoodNames() {
        let suffixes = ["test", "aix", "android", "darwin", "dragonfly", "freebsd", "illumos", "ios", "js", "linux",
                        "netbsd", "openbsd", "plan9", "solaris", "wasip1", "windows", "unix", "386", "amd64", "arm",
                        "arm64", "loong64", "mips", "mipsle", "mips64", "mips64le", "ppc64", "ppc64le", "riscv64",
                        "s390x", "wasm"]
        for exercise in en.exercises {
            let name = exercise.fileName.dropLast(3)
            let meta = GoLanguage().format.resources.appendingPathComponent("en/exercises/\(exercise.id)/exercise.json")
            let declared = (try? JSONDecoder().decode([String: JSONValue].self, from: Data(contentsOf: meta)))?["file"]
            #expect(declared != nil, "\(exercise.id): sem nome de arquivo em inglês")
            #expect(name.wholeMatch(of: /[a-z][a-z0-9_]*/) != nil, "\(exercise.id): \(exercise.fileName)")
            #expect(!suffixes.contains { name.hasSuffix("_" + $0) }, "\(exercise.id): \(exercise.fileName)")
        }
    }

    func shape(_ text: String) -> [String] {
        GoLanguage().examples(in: text).map { "\($0.language) \($0.mode) \($0.panics) \($0.warns) \($0.expectedError != nil)" }
    }

    func headings(_ text: String) -> [Substring] {
        var inCode = false
        return text.split(separator: "\n").filter { line in
            if line.hasPrefix("```") { inCode.toggle() }
            return !inCode && line.hasPrefix("## ")
        }
    }
}

/// Nada ficou sem tradução. Procura palavras que só existem num dos idiomas no texto que o
/// aluno lê: capítulos fora do código, enunciados, dicas, títulos dos testes, opções,
/// explicações, e comentários e textos dentro do código.
@Suite struct Leftovers {
    /// Palavras portuguesas comuns que não são palavras inglesas ("no", "do" e "a" ficam de fora).
    static let portuguese: Set<String> = [
        "não", "você", "também", "então", "são", "está", "isso", "esse", "essa", "este", "esta", "uma", "para",
        "que", "como", "quando", "porque", "ainda", "cada", "outro", "outra", "seu", "sua", "função", "variável",
        "exemplo", "capítulo", "teste", "testes", "dica", "resposta", "compila", "imprime", "devolve", "mais",
        "pelo", "pela", "depois", "antes", "aqui", "valor", "erro", "dos", "das", "nos", "nas", "ele", "ela",
    ]
    /// Palavras inglesas comuns que não são portuguesas.
    static let english: Set<String> = [
        "the", "and", "with", "which", "you", "your", "this", "that", "what", "when", "only", "into",
        "returns", "value", "each", "every", "should", "because", "there",
    ]

    @Test func englishHasNoPortuguese() {
        var found: [String] = []
        for (place, text) in Self.prose(courses[.en]!) {
            let words = Self.words(text).filter(Self.portuguese.contains)
            if !words.isEmpty { found.append("\(place): \(words.joined(separator: ", "))") }
        }
        #expect(found.isEmpty, "\(found.joined(separator: "\n"))")
    }

    @Test func portugueseHasNoEnglish() {
        var found: [String] = []
        for (place, text) in Self.prose(courses[.pt]!) {
            // As mensagens do Go são citadas em inglês, em itálico ou entre crases.
            let words = Self.words(Self.withoutQuotes(text)).filter(Self.english.contains)
            if !words.isEmpty { found.append("\(place): \(words.joined(separator: ", "))") }
        }
        #expect(found.isEmpty, "\(found.joined(separator: "\n"))")
    }

    static func words(_ text: String) -> [String] {
        text.lowercased().split { !$0.isLetter }.map(String.init)
    }

    /// Tira `código`, *itálico* e o que vem entre aspas.
    static func withoutQuotes(_ text: String) -> String {
        text.replacing(/``[^\n]*?``/, with: " ")
            .replacing(/`[^`\n]*`/, with: " ")
            .replacing(/\*[^*\n]+\*/, with: " ")
            .replacing(/"[^"\n]*"/, with: " ")
    }

    /// Comentários e textos entre aspas de um código Go.
    static func codeProse(_ code: String) -> String {
        let ns = code as NSString
        return Highlighter.go(code).filter { $0.kind == .comment || $0.kind == .string }
            .map { ns.substring(with: $0.range) }.joined(separator: "\n")
    }

    static func prose(_ course: Course) -> [(String, String)] {
        var out: [(String, String)] = []
        for chapter in course.chapters {
            out.append((chapter.id + " (título)", chapter.title + "\n" + chapter.summary))
            var text = "", inCode = false
            for line in chapter.text.split(separator: "\n", omittingEmptySubsequences: false) {
                if line.trimmingCharacters(in: .whitespaces).hasPrefix("```") { inCode.toggle(); continue }
                if !inCode { text += line + "\n" }
            }
            out.append((chapter.id, text))
            for example in GoLanguage().examples(in: chapter.text) where example.language == "go" {
                out.append((chapter.id + " (código)", codeProse(example.display)))
            }
        }
        for exercise in course.exercises {
            var parts = [exercise.title, exercise.concept, exercise.summary] + exercise.hints
            parts += exercise.tests.map(\.title) + exercise.forbidden.map(\.reason)
            if let prediction = exercise.prediction {
                parts += prediction.options.map(\.label) + [prediction.explanation]
            }
            out.append((exercise.id, parts.joined(separator: "\n")))
            out.append((exercise.id + " (código)", [exercise.starter, exercise.solution, exercise.testSource].map(codeProse).joined(separator: "\n")))
        }
        return out
    }
}

    /// Toda explicação do glossário tem as duas versões, e a mensagem do Go escolhe a mesma
    /// entrada nos dois idiomas.
@Suite struct LanguageChoice {
    @Test func glossaryHasBothLanguages() {
        #expect(ErrorGlossary.all(in: .pt).map(\.id) == ErrorGlossary.all(in: .en).map(\.id))
        #expect(Set(ErrorGlossary.english.keys) == Set(ErrorGlossary.all(in: .pt).map(\.id)))
        let message = "declared and not used: x"
        #expect(ErrorGlossary.match(message, in: .en)?.title == "Variable declared and never used")
        #expect(ErrorGlossary.match(message, in: .pt)?.title == "Variável declarada e nunca usada")
    }

    @Test func kindLabels() {
        #expect(GoLanguage().kindLabel(.fix, in: .en) == "Make it compile")
        #expect(GoLanguage().kindLabel(.fix, in: .pt) == "Faça compilar")
    }
}
