import Foundation
import Testing
import CodeCore
import LearnCore

/// The two languages of each course have the same shape: same chapters, exercises, tests, options,
/// answers and data. Only the text changes, and with it the sample data.
@Suite struct Parity {
    @Test(arguments: CodeCourse.all)
    func sameChaptersAndExercises(_ course: CodeCourse) {
        let (pt, en) = (course.pt, course.en)
        #expect(pt.chapters.map(\.id) == en.chapters.map(\.id))
        #expect(pt.chapters.map(\.part) == en.chapters.map(\.part))
        #expect(pt.exercises.map(\.id) == en.exercises.map(\.id))
        for (a, b) in zip(pt.chapters, en.chapters) {
            #expect(a.exercises.map(\.id) == b.exercises.map(\.id), "\(a.id)")
        }
        #expect(pt.data.count == en.data.count, "arquivos de dados")
    }

    /// The code blocks are the same, in the same order and with the same marks, and pipelines have
    /// the same number of stages. Where the expected error is a code, the whole fence line is the
    /// same; where it's a snippet of the message, it may change, because it cites translated names.
    @Test(arguments: CodeCourse.all)
    func chaptersHaveTheSameShape(_ course: CodeCourse) {
        func shape(_ text: String) -> [String] {
            course.engine.examples(in: text).map {
                "\($0.language) \($0.mode) \($0.panics) \($0.warns) \($0.fails) \($0.expectedError != nil) \($0.pipeline?.stages.count ?? 0)"
            }
        }
        for (a, b) in zip(course.pt.chapters, course.en.chapters) {
            #expect(shape(a.text) == shape(b.text), "\(a.id): blocos de código")
            if course.errorCode != nil {
                #expect(course.engine.examples(in: a.text).map(\.info) == course.engine.examples(in: b.text).map(\.info),
                        "\(a.id): aberturas dos blocos")
            }
            #expect(headings(a.text).count == headings(b.text).count, "\(a.id): títulos")
            #expect((a.sample == nil) == (b.sample == nil), "\(a.id): exemplo no Rascunho")
        }
    }

    @Test(arguments: CodeCourse.all)
    func exercisesHaveTheSameShape(_ course: CodeCourse) {
        for (a, b) in zip(course.pt.exercises, course.en.exercises) {
            #expect(a.kind == b.kind, "\(a.id): tipo")
            #expect(a.options == b.options, "\(a.id): opções do exercício (o detector de corridas do Go)")
            #expect(a.tests.count == b.tests.count, "\(a.id): testes")
            #expect(a.tests.map(\.program?.status) == b.tests.map(\.program?.status), "\(a.id): códigos de saída")
            #expect(a.tests.map { $0.program?.args.count } == b.tests.map { $0.program?.args.count }, "\(a.id): argumentos")
            #expect(a.hints.count == b.hints.count, "\(a.id): dicas")
            #expect(a.data.count == b.data.count, "\(a.id): arquivos de dados")
            #expect(a.forbidden.map(\.word) == b.forbidden.map(\.word), "\(a.id): palavras proibidas")
            // With `pattern`, the word is just the name shown, and it may be that of a function or
            // constant in that language.
            func words(_ exercise: Exercise) -> [String?] { exercise.required.map { $0.pattern == nil ? $0.word : nil } }
            #expect(words(a) == words(b), "\(a.id): palavras obrigatórias")
            #expect(a.prediction?.options.map(\.id) == b.prediction?.options.map(\.id), "\(a.id): opções")
            #expect(a.prediction?.answer == b.prediction?.answer, "\(a.id): resposta")
            if let errorCode = course.errorCode {
                #expect(errorCode(a.concept) == errorCode(b.concept), "\(a.id): erro citado no conceito")
                #expect(a.prediction?.expect.error == b.prediction?.expect.error, "\(a.id): erro esperado")
            } else {
                #expect((a.prediction?.expect.error == nil) == (b.prediction?.expect.error == nil), "\(a.id): erro esperado")
            }
            #expect(a.prediction?.expect.panics == b.prediction?.expect.panics, "\(a.id): pânico esperado")
            #expect((a.prediction?.expect.output == nil) == (b.prediction?.expect.output == nil), "\(a.id): saída esperada")
            #expect(a.prediction?.expect.status == b.prediction?.expect.status, "\(a.id): código esperado")
            // English tests have their own title, not the one derived from the function name.
            if let untitled = course.untitled {
                func titled(_ exercise: Exercise) -> Bool {
                    exercise.tests.allSatisfy { $0.title != untitled($0.function ?? "") }
                }
                #expect(titled(a) == titled(b), "\(a.id): títulos dos testes")
            }
        }
    }

    /// The learner sees the file name in compiler and bash messages: it's code, in English in both
    /// languages, declared in `exercise.json`.
    @Test(arguments: CodeCourse.all)
    func filesHaveTheSameEnglishName(_ course: CodeCourse) throws {
        let stem = try Regex(course.englishStem)
        let fileExtension = "." + course.engine.format.fileExtension
        for (a, b) in zip(course.pt.exercises, course.en.exercises) {
            let meta = course.engine.format.resources.appendingPathComponent("en/exercises/\(b.id)/exercise.json")
            let declared = (try? JSONDecoder().decode([String: JSONValue].self, from: Data(contentsOf: meta)))?["file"]
            #expect(declared != nil, "\(b.id): sem nome de arquivo em inglês")
            #expect(b.fileName.hasSuffix(fileExtension), "\(b.id): \(b.fileName)")
            let name = b.fileName.dropLast(fileExtension.count)
            #expect(name.wholeMatch(of: stem) != nil, "\(b.id): \(b.fileName)")
            #expect(!course.forbiddenStemSuffixes.contains { name.hasSuffix("_" + $0) }, "\(b.id): \(b.fileName)")
            #expect(a.fileName == b.fileName, "\(b.id): \(a.fileName) e \(b.fileName)")
        }
    }

    /// Every glossary explanation has both versions.
    @Test(arguments: CodeCourse.all)
    func glossaryHasBothLanguages(_ course: CodeCourse) {
        #expect(!course.glossary(.pt).isEmpty)
        #expect(course.glossary(.pt) == course.glossary(.en))
    }

    @Test(arguments: CodeCourse.all)
    func kindLabels(_ course: CodeCourse) {
        #expect(course.engine.kindLabel(.fix, in: .en) == course.fixLabel.en)
        #expect(course.engine.kindLabel(.fix, in: .pt) == course.fixLabel.pt)
    }
}
