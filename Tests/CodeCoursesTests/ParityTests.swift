import Foundation
import Testing
import CodeCore
import LearnCore

/// Os dois idiomas de cada curso têm a mesma forma: mesmos capítulos, exercícios, testes,
/// opções, respostas e dados. Só o texto muda, e com ele os nomes do código e os dados de exemplo.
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

    /// Os blocos de código são os mesmos, na mesma ordem e com as mesmas marcas, e os pipelines
    /// têm o mesmo número de etapas. Onde o erro esperado é um código, a abertura inteira é a
    /// mesma; onde é um trecho da mensagem, ele pode mudar, porque cita nomes traduzidos.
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
            // Com `pattern`, a palavra é só o nome mostrado, e pode ser o de uma função ou constante
            // daquele idioma.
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
            // Os testes ingleses têm título próprio, não o que sai do nome da função.
            if let untitled = course.untitled {
                func titled(_ exercise: Exercise) -> Bool {
                    exercise.tests.allSatisfy { $0.title != untitled($0.function ?? "") }
                }
                #expect(titled(a) == titled(b), "\(a.id): títulos dos testes")
            }
        }
    }

    /// O aluno vê o nome do arquivo nas mensagens do compilador e do bash: no curso em inglês, ele
    /// é inglês, declarado no `exercise.json`, e diferente do português a não ser quando a palavra
    /// é a mesma.
    @Test(arguments: CodeCourse.all)
    func englishFilesHaveEnglishNames(_ course: CodeCourse) throws {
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
            #expect((a.fileName == b.fileName) == course.sameFileName.contains(b.id), "\(b.id): \(a.fileName) e \(b.fileName)")
        }
    }

    /// Toda explicação do glossário tem as duas versões.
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
