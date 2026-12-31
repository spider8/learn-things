import Foundation
import Testing
import CodeCore
import LearnCore

/// Nothing is left untranslated. Looks for words that exist in only one of the languages in the
/// text the learner reads: chapters outside code, statements, hints, test titles, options,
/// explanations, comments and strings inside code and tests, and the experiments in the Rust
/// Playground.
@Suite struct Leftovers {
    /// Common Portuguese words that aren't English words ("no", "do" and "a" are left out).
    static let portuguese: Set<String> = [
        "não", "você", "também", "então", "são", "está", "isso", "esse", "essa", "este", "esta", "uma", "para",
        "que", "como", "quando", "porque", "ainda", "cada", "outro", "outra", "seu", "sua", "função", "variável",
        "exemplo", "capítulo", "teste", "testes", "dica", "resposta", "compila", "imprime", "devolve", "mais",
        "pelo", "pela", "depois", "antes", "aqui", "valor", "erro", "dos", "das", "nos", "nas", "ele", "ela",
        "linha", "arquivo", "pasta", "saída", "código",
    ]
    /// Common English words that aren't Portuguese ("from" is left out: it's the name of the `From`
    /// trait; so are "line", "file" and "folder": they're names in the code in both languages).
    static let english: Set<String> = [
        "the", "and", "with", "which", "you", "your", "this", "that", "what", "when", "only", "into",
        "returns", "value", "each", "every", "should", "because", "there",
    ]

    @Test(arguments: CodeCourse.all)
    func englishHasNoPortuguese(_ course: CodeCourse) {
        var found: [String] = []
        for (place, text) in Self.prose(course, .en) {
            let words = Self.words(text).filter(Self.portuguese.contains)
            if !words.isEmpty { found.append("\(place): \(words.joined(separator: ", "))") }
        }
        #expect(found.isEmpty, "\(found.joined(separator: "\n"))")
    }

    @Test(arguments: CodeCourse.all)
    func portugueseHasNoEnglish(_ course: CodeCourse) {
        var found: [String] = []
        for (place, text) in Self.prose(course, .pt) {
            // Messages from rustc, Go and bash are quoted in English, in italics or backticks.
            let words = Self.words(Self.withoutQuotes(text)).filter(Self.english.contains)
            if !words.isEmpty { found.append("\(place): \(words.joined(separator: ", "))") }
        }
        #expect(found.isEmpty, "\(found.joined(separator: "\n"))")
    }

    static func words(_ text: String) -> [String] {
        text.lowercased().split { !$0.isLetter }.map(String.init)
    }

    /// Removes blocks, `código`, *italics*, anything in quotes and names from the code, which are
    /// in English in both languages: `$file`, `folder/a.txt`, `c.Value()` and the name that opens a
    /// Go comment.
    static func withoutQuotes(_ text: String) -> String {
        text.replacing(/```[\s\S]*?```/, with: " ")
            .replacing(/\/\/ [A-Z]\w*/, with: " ")
            .replacing(/[\w.\/{}\-]*[$.\/>_\-][\w.\/{}\-]+/, with: " ")
            .replacing(/\b\w+\(/, with: " ")
            .replacing(/``[^\n]*?``/, with: " ")
            .replacing(/`[^`\n]*`/, with: " ")
            .replacing(/\*[^*\n]+\*/, with: " ")
            .replacing(/"[^"\n]*"/, with: " ")
    }

    /// The text the learner reads in one language, with where it came from.
    static func prose(_ course: CodeCourse, _ language: AppLanguage) -> [(String, String)] {
        let engine = course.engine
        var out: [(String, String)] = []
        for chapter in course[language].chapters {
            out.append((chapter.id + " (título)", chapter.title + "\n" + chapter.summary))
            var text = "", inCode = false
            for line in chapter.text.split(separator: "\n", omittingEmptySubsequences: false) {
                if line.trimmingCharacters(in: .whitespaces).hasPrefix("```") { inCode.toggle(); continue }
                if !inCode { text += line + "\n" }
            }
            out.append((chapter.id, text))
            for example in engine.examples(in: chapter.text) where engine.codeTags.contains(example.language) {
                out.append((chapter.id + " (código)", codeProse(example.display, in: engine)))
            }
        }
        for exercise in course[language].exercises {
            var parts = [exercise.title, exercise.concept, exercise.summary] + exercise.hints
            parts += exercise.tests.map(\.title) + exercise.forbidden.map(\.reason) + exercise.required.map(\.reason)
            if let prediction = exercise.prediction {
                parts += prediction.options.map(\.label) + [prediction.explanation]
            }
            out.append((exercise.id, parts.joined(separator: "\n")))
            // Shell tests are programs: arguments, input and expected outputs.
            let programs = exercise.tests.compactMap(\.program).flatMap { [$0.stdout, $0.stdin, $0.stderr].compactMap { $0 } + $0.args }
            let code = [exercise.starter, exercise.solution, exercise.testSource].map { codeProse($0, in: engine) } + programs
            out.append((exercise.id + " (código)", code.joined(separator: "\n")))
        }
        return (out + course.extraProse(language)).map { place, text in
            (place, course.properNames.reduce(text) { $0.replacingOccurrences(of: $1, with: " ") })
        }
    }
}
