import Foundation
import Testing
import CodeCore
@testable import ShellCore
import LearnCore

/// Os dois cursos têm a mesma forma: mesmos capítulos, exercícios, testes, opções e respostas.
/// Só o texto muda, e com ele os dados de exemplo.
@Suite struct Parity {
    let pt = courses[.pt]!
    let en = courses[.en]!

    @Test func sameChaptersAndExercises() {
        #expect(pt.chapters.map(\.id) == en.chapters.map(\.id))
        #expect(pt.chapters.map(\.part) == en.chapters.map(\.part))
        #expect(pt.exercises.map(\.id) == en.exercises.map(\.id))
        for (a, b) in zip(pt.chapters, en.chapters) {
            #expect(a.exercises.map(\.id) == b.exercises.map(\.id), "\(a.id)")
        }
        #expect(pt.data.count == en.data.count, "arquivos de dados")
    }

    /// Os blocos de código são os mesmos, na mesma ordem e com as mesmas marcas, e os
    /// pipelines têm o mesmo número de etapas.
    @Test func chaptersHaveTheSameShape() {
        for (a, b) in zip(pt.chapters, en.chapters) {
            #expect(shape(a.text) == shape(b.text), "\(a.id): blocos de código")
            #expect(headings(a.text).count == headings(b.text).count, "\(a.id): títulos")
        }
    }

    @Test func exercisesHaveTheSameShape() {
        for (a, b) in zip(pt.exercises, en.exercises) {
            #expect(a.kind == b.kind, "\(a.id): tipo")
            #expect(a.tests.count == b.tests.count, "\(a.id): testes")
            #expect(a.tests.map(\.status) == b.tests.map(\.status), "\(a.id): códigos de saída")
            #expect(a.tests.map(\.args.count) == b.tests.map(\.args.count), "\(a.id): argumentos")
            #expect(a.hints.count == b.hints.count, "\(a.id): dicas")
            #expect(a.data.count == b.data.count, "\(a.id): arquivos de dados")
            #expect(a.forbidden.map(\.word) == b.forbidden.map(\.word), "\(a.id): palavras proibidas")
            #expect(a.prediction?.options.map(\.id) == b.prediction?.options.map(\.id), "\(a.id): opções")
            #expect(a.prediction?.answer == b.prediction?.answer, "\(a.id): resposta")
            #expect(a.prediction?.expect.status == b.prediction?.expect.status, "\(a.id): código esperado")
        }
    }

    /// O aluno vê o nome do arquivo nas mensagens do bash: no curso em inglês, ele é inglês.
    @Test func englishFilesHaveEnglishNames() {
        for (a, b) in zip(pt.exercises, en.exercises) {
            #expect(a.fileName != b.fileName, "\(a.id): o arquivo em inglês precisa de \"file\"")
            #expect(b.fileName.wholeMatch(of: /[a-z][a-z0-9-]*\.sh/) != nil, "\(b.id): \(b.fileName)")
        }
    }

    func shape(_ text: String) -> [String] {
        ShellLanguage().examples(in: text).map {
            "\($0.language) \($0.mode) \($0.fails) \($0.expectedError != nil) \($0.pipeline?.stages.count ?? 0)"
        }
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
/// aluno lê: capítulos fora do código, enunciados, dicas, nomes dos testes, opções,
/// explicações, e comentários e textos dentro dos scripts e dos testes.
@Suite struct Leftovers {
    /// Palavras portuguesas comuns que não são palavras inglesas ("no", "do" e "a" ficam de fora).
    static let portuguese: Set<String> = [
        "não", "você", "também", "então", "são", "está", "isso", "esse", "essa", "este", "esta", "uma", "para",
        "que", "como", "quando", "porque", "ainda", "cada", "outro", "outra", "seu", "sua", "função", "variável",
        "exemplo", "capítulo", "teste", "testes", "dica", "resposta", "imprime", "devolve", "mais", "linha",
        "pelo", "pela", "depois", "antes", "aqui", "valor", "erro", "dos", "das", "nos", "nas", "ele", "ela",
        "arquivo", "pasta", "saída", "código",
    ]
    /// Palavras inglesas comuns que não são portuguesas.
    static let english: Set<String> = [
        "the", "and", "with", "which", "you", "your", "this", "that", "what", "when", "only", "into",
        "returns", "value", "each", "every", "should", "because", "there", "line", "file", "folder",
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
            // As mensagens do bash são citadas em inglês, em itálico ou entre crases.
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

    /// Comentários e textos entre aspas de um script.
    static func codeProse(_ code: String) -> String {
        let ns = code as NSString
        return Highlighter.shell(code).filter { $0.kind == .comment || $0.kind == .string }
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
            for example in ShellLanguage().examples(in: chapter.text) where example.language == "bash" {
                out.append((chapter.id + " (código)", codeProse(example.display)))
            }
        }
        for exercise in course.exercises {
            var parts = [exercise.title, exercise.concept, exercise.summary] + exercise.hints
            parts += exercise.tests.map(\.name) + exercise.forbidden.map(\.reason)
            if let prediction = exercise.prediction {
                parts += prediction.options.map(\.label) + [prediction.explanation]
            }
            out.append((exercise.id, parts.joined(separator: "\n")))
            let tests = exercise.tests.flatMap { [$0.stdout, $0.stdin, $0.stderr].compactMap { $0 } + $0.args }
            out.append((exercise.id + " (código)", ([exercise.starter, exercise.solution].map(codeProse) + tests).joined(separator: "\n")))
        }
        return out
    }
}

    /// Toda explicação do glossário tem as duas versões, e a mensagem do bash escolhe a mesma
    /// entrada nos dois idiomas.
@Suite struct LanguageChoice {
    @Test func glossaryHasBothLanguages() {
        #expect(ErrorGlossary.all(in: .pt).map(\.id) == ErrorGlossary.all(in: .en).map(\.id))
        let message = "syntax error near unexpected token `fi'"
        #expect(ErrorGlossary.match(message, in: .en)?.id == ErrorGlossary.match(message, in: .pt)?.id)
        #expect(ErrorGlossary.match(message, in: .en) != nil)
    }

    @Test func kindLabels() {
        #expect(ShellLanguage().kindLabel(.fix, in: .en) == "Fix it")
        #expect(ShellLanguage().kindLabel(.fix, in: .pt) == "Conserte")
    }
}
