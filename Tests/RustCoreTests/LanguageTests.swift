import Foundation
import Testing
import CodeCore
@testable import RustCore
import LearnCore

/// Os dois cursos têm a mesma forma: mesmos capítulos, exercícios, testes, opções e erros. Só
/// o texto muda.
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

    @Test func chaptersHaveTheSameShape() {
        for (a, b) in zip(pt.chapters, en.chapters) {
            #expect(RustLanguage().examples(in: a.text).map(\.info) == RustLanguage().examples(in: b.text).map(\.info), "\(a.id): blocos de código")
            #expect(headings(a.text).count == headings(b.text).count, "\(a.id): títulos")
            #expect((a.sample == nil) == (b.sample == nil), "\(a.id): exemplo no Rascunho")
        }
    }

    @Test func exercisesHaveTheSameShape() {
        for (a, b) in zip(pt.exercises, en.exercises) {
            #expect(a.kind == b.kind, "\(a.id): tipo")
            #expect(a.tests.count == b.tests.count, "\(a.id): testes")
            #expect(a.hints.count == b.hints.count, "\(a.id): dicas")
            #expect(a.forbidden.map(\.word) == b.forbidden.map(\.word), "\(a.id): palavras proibidas")
            #expect(errorCode(in: a.concept) == errorCode(in: b.concept), "\(a.id): erro citado no conceito")
            #expect(a.prediction?.options.map(\.id) == b.prediction?.options.map(\.id), "\(a.id): opções")
            #expect(a.prediction?.answer == b.prediction?.answer, "\(a.id): resposta")
            #expect(a.prediction?.expect.error == b.prediction?.expect.error, "\(a.id): erro esperado")
            #expect(a.prediction?.expect.panics == b.prediction?.expect.panics, "\(a.id): pânico esperado")
            #expect((a.prediction?.expect.output == nil) == (b.prediction?.expect.output == nil), "\(a.id): saída esperada")
            // Os testes ingleses têm título próprio, não o nome da função com espaços.
            #expect(b.tests.allSatisfy { $0.title != ($0.function ?? "").replacingOccurrences(of: "_", with: " ") } ==
                    a.tests.allSatisfy { $0.title != ($0.function ?? "").replacingOccurrences(of: "_", with: " ") }, "\(a.id): títulos dos testes")
        }
    }

    @Test func englishFilesHaveEnglishNames() {
        for exercise in en.exercises {
            #expect(exercise.fileName.wholeMatch(of: /[a-z][a-z0-9_]*\.rs/) != nil, "\(exercise.id): \(exercise.fileName)")
        }
    }

    @Test func playgroundExperimentsHaveParity() {
        let ptExp = PlaygroundExperiment.library(.pt)
        let enExp = PlaygroundExperiment.library(.en)
        #expect(ptExp.map(\.id) == enExp.map(\.id))
        #expect(ptExp.map(\.category) == enExp.map(\.category))
        #expect(ptExp.map(\.expectPanic) == enExp.map(\.expectPanic))
        for (a, b) in zip(ptExp, enExp) {
            #expect(a.workspace.engine == b.workspace.engine, "\(a.id): engine")
            #expect(a.workspace.profile == b.workspace.profile, "\(a.id): profile")
            #expect(a.workspace.files.count == b.workspace.files.count, "\(a.id): files")
            #expect(a.workspace.stdin.isEmpty == b.workspace.stdin.isEmpty, "\(a.id): stdin")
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
    /// Palavras inglesas comuns que não são portuguesas ("from" fica de fora: é o nome da trait `From`).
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
            // As mensagens do rustc são citadas em inglês, em itálico ou entre crases.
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

    /// Comentários e textos entre aspas de um código Rust.
    static func codeProse(_ code: String) -> String {
        let ns = code as NSString
        return Highlighter.rust(code).filter { $0.kind == .comment || $0.kind == .string }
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
            for example in RustLanguage().examples(in: chapter.text) where example.language == "rust" {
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
        for exp in PlaygroundExperiment.library(course.language) {
            out.append(("playground/\(exp.id)", exp.title + "\n" + exp.summary))
            let codeText = exp.workspace.files.filter { $0.name.hasSuffix(".rs") }.map { codeProse($0.content) }.joined(separator: "\n")
            out.append(("playground/\(exp.id) (código)", codeText))
        }
        return out
    }
}

@Suite struct LanguageChoice {
    @Test func glossaryHasBothLanguages() {
        let pt = ErrorGlossary.all(in: .pt).map(\.code), en = ErrorGlossary.all(in: .en).map(\.code)
        #expect(pt == en)
        #expect(ErrorGlossary.entry("E0382", in: .en)?.title == "Use after move")
        #expect(ErrorGlossary.entry("E0382", in: .pt)?.title == "Uso depois de mover")
    }

    @Test func kindLabels() {
        #expect(RustLanguage().kindLabel(.fix, in: .en) == "Make it compile")
        #expect(RustLanguage().kindLabel(.fix, in: .pt) == "Faça compilar")
    }
}
