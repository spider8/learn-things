import Foundation
import LearnCore

/// Um capítulo: texto para ler, com exemplos que rodam, e os exercícios que praticam o que ele
/// ensina.
public struct Chapter: Identifiable, Hashable, Sendable {
    public let id: String
    public let number: Int
    public let title: String
    /// A abertura, em itálico abaixo do título.
    public let summary: String
    /// Markdown: `##`, listas com `- `, `> ` para notas e blocos de código.
    public let text: String
    public let exercises: [Exercise]
}

/// Um exercício: um arquivo Go para o aluno completar até os testes passarem, ou, nos de
/// previsão, um programa pronto sobre o qual ele aposta antes de compilar.
public struct Exercise: Identifiable, Hashable, Sendable {
    /// O nome da pasta, que também nomeia o arquivo do aluno: `dobro` → `dobro.go`.
    public let id: String
    public let chapter: String
    /// O nome do arquivo do aluno sem `.go`, quando não é o `id`: no inglês, `divide` para
    /// `dividir`. É o nome que o compilador mostra em cada erro.
    public let file: String?
    /// O idioma do curso de onde o exercício veio: escolhe a função de comparação dos testes.
    public let language: AppLanguage
    public let title: String
    public let concept: String
    public let kind: Kind
    /// O enunciado em Markdown.
    public let summary: String
    public let hints: [String]
    public let starter: String
    public let solution: String
    /// O arquivo de testes, `package main` com um `func TestX(t *testing.T)` por caso. Vazio
    /// nos de previsão.
    public let tests: String
    public let testCases: [TestCase]
    /// Palavras que o código do aluno não pode usar, como `for` num exercício de refatorar.
    public let forbidden: [Forbidden]
    /// Os testes rodam com o detector de corridas (`-race`), que precisa de cgo.
    public let race: Bool
    /// Só nos de previsão.
    public let prediction: Prediction?

    public enum Kind: String, Sendable, Decodable {
        /// O código não compila; o aluno conserta.
        case fix
        /// O aluno escreve o corpo das funções.
        case write
        /// O aluno lê um programa e diz o que o compilador vai fazer com ele.
        case predict
        /// O código funciona de um jeito que o exercício proíbe (um laço, por exemplo); o aluno
        /// reescreve sem ele, e os testes continuam passando.
        case refactor

        public func label(_ language: AppLanguage) -> String {
            switch self {
            case .fix: language.t("Make it compile", "Faça compilar")
            case .write: language.t("Implement", "Implemente")
            case .predict: language.t("Predict", "Preveja")
            case .refactor: language.t("Refactor", "Refatore")
            }
        }
    }

    /// Uma palavra proibida no código do aluno. Comentários e textos entre aspas não contam.
    public struct Forbidden: Hashable, Sendable, Decodable {
        /// Um identificador inteiro: `append` pega `append(s, x)`, mas não `appendar`.
        public let word: String
        /// Por que não pode, numa frase.
        public let reason: String
    }

    /// Onde o código do aluno usou uma palavra proibida.
    public struct Violation: Hashable, Sendable {
        public let word: String
        public let reason: String
        public let line: Int
    }

    /// Um programa, as respostas possíveis e o que o Go faz com ele de verdade.
    public struct Prediction: Hashable, Sendable, Decodable {
        public let options: [Option]
        /// O `id` da opção certa.
        public let answer: String
        /// Conferido nos testes do pacote contra o Go, para a resposta nunca mentir.
        public let expect: Expectation
        /// Markdown, mostrado depois da resposta.
        public let explanation: String

        public struct Option: Hashable, Sendable, Decodable, Identifiable {
            public let id: String
            public let label: String
        }

        /// Um dos três: não compila com uma mensagem que contém `error`, compila e imprime
        /// `output`, ou compila e entra em pânico (com uma mensagem que contém `panic`, se dada).
        public struct Expectation: Hashable, Sendable, Decodable {
            public let error: String?
            public let output: String?
            public let panics: Bool?
            /// Um trecho da mensagem do pânico.
            public let panic: String?
        }

        public var correctOption: Option? { options.first { $0.id == answer } }
    }

    /// As palavras proibidas que aparecem no código, fora de comentários e textos.
    public func violations(in code: String) -> [Violation] {
        guard !forbidden.isEmpty else { return [] }
        // Comentários e strings viram espaços, mantendo as quebras de linha no lugar.
        var units = Array(code.utf16)
        for span in Highlighter.go(code) where span.kind == .comment || span.kind == .string {
            for i in span.range.location..<min(units.count, span.range.location + span.range.length) where units[i] != 0x0A {
                units[i] = 0x20
            }
        }
        let cleaned = String(decoding: units, as: UTF16.self)
        var out: [Violation] = []
        for (n, line) in cleaned.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            for rule in forbidden where Self.containsWord(rule.word, in: line) {
                out.append(Violation(word: rule.word, reason: rule.reason, line: n + 1))
            }
        }
        return out
    }

    static func containsWord(_ word: String, in line: Substring) -> Bool {
        var rest = line[...]
        while let r = rest.range(of: word) {
            let before = r.lowerBound == line.startIndex ? nil : line[line.index(before: r.lowerBound)]
            let after = r.upperBound == line.endIndex ? nil : line[r.upperBound]
            func isIdent(_ c: Character?) -> Bool { c.map { $0.isLetter || $0.isNumber || $0 == "_" } ?? false }
            if !isIdent(before), !isIdent(after) { return true }
            rest = line[r.upperBound...]
        }
        return false
    }

    public var fileName: String { (file ?? id) + ".go" }
    public var testFileName: String { (file ?? id) + "_test.go" }
}

/// Um `func TestX(t *testing.T)` do arquivo de testes, com o nome legível tirado do comentário
/// logo acima dele.
public struct TestCase: Hashable, Sendable {
    /// O nome da função: `TestDobraPositivo`.
    public let function: String
    /// "Dobra um número positivo"; sem comentário, o nome da função sem o `Test`.
    public let title: String

    /// Os testes do arquivo, na ordem em que aparecem.
    public static func parse(_ tests: String) -> [TestCase] {
        var out: [TestCase] = []
        var doc: [String] = []
        for raw in tests.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("//") {
                doc.append(line.dropFirst(2).trimmingCharacters(in: .whitespaces))
            } else if let match = line.firstMatch(of: /^func\s+(Test[A-Za-z0-9_]*)\s*\(\s*\w+\s+\*testing\.T\s*\)/) {
                let name = String(match.output.1)
                let title = doc.isEmpty ? String(name.dropFirst(4)) : doc.joined(separator: " ")
                out.append(TestCase(function: name, title: title))
                doc = []
            } else {
                doc = []
            }
        }
        return out
    }
}

public struct Course: Sendable {
    public let language: AppLanguage
    public let chapters: [Chapter]

    public var exercises: [Exercise] { chapters.flatMap(\.exercises) }

    public func chapter(id: String) -> Chapter? { chapters.first { $0.id == id } }
    public func exercise(id: String) -> Exercise? { exercises.first { $0.id == id } }

    public func next(after exercise: Exercise) -> Exercise? {
        let all = exercises
        guard let i = all.firstIndex(of: exercise), i + 1 < all.count else { return nil }
        return all[i + 1]
    }

    public func previous(before exercise: Exercise) -> Exercise? {
        let all = exercises
        guard let i = all.firstIndex(of: exercise), i > 0 else { return nil }
        return all[i - 1]
    }

    /// Lê `<idioma>/chapters/index.json`, um `<id>.md` por capítulo, e a pasta
    /// `<idioma>/exercises/<id>` de cada exercício que o índice cita. Os ids são os mesmos nos
    /// dois idiomas: o progresso e as rotas usam eles.
    public static func load(from resources: URL, language: AppLanguage) throws -> Course {
        let base = resources.appendingPathComponent(language.rawValue)
        let chapters = base.appendingPathComponent("chapters")
        let index = try JSONDecoder().decode([ChapterEntry].self, from: Data(contentsOf: chapters.appendingPathComponent("index.json")))
        let exercises = base.appendingPathComponent("exercises")
        return Course(language: language, chapters: try index.enumerated().map { i, entry in
            Chapter(
                id: entry.id,
                number: i + 1,
                title: entry.title,
                summary: entry.summary,
                text: try String(contentsOf: chapters.appendingPathComponent(entry.id + ".md"), encoding: .utf8),
                exercises: try entry.exercises.map { try loadExercise($0, chapter: entry.id, language: language, from: exercises) }
            )
        })
    }

    static func loadExercise(_ id: String, chapter: String, language: AppLanguage, from folder: URL) throws -> Exercise {
        let dir = folder.appendingPathComponent(id)
        func read(_ name: String) throws -> String {
            try String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8)
        }
        let meta = try JSONDecoder().decode(ExerciseMeta.self, from: Data(contentsOf: dir.appendingPathComponent("exercise.json")))
        // Um exercício de previsão é só o programa: sem testes nem solução.
        let predicts = meta.kind == .predict
        if predicts {
            guard let prediction = meta.prediction, prediction.correctOption != nil else { throw LoadError.badPrediction(id) }
        }
        let tests = predicts ? "" : try read("main_test.go")
        let cases = TestCase.parse(tests)
        guard predicts || !cases.isEmpty else { throw LoadError.noTests(id) }
        return Exercise(
            id: id,
            chapter: chapter,
            file: meta.file,
            language: language,
            title: meta.title,
            concept: meta.concept,
            kind: meta.kind,
            summary: meta.summary,
            hints: meta.hints,
            starter: try read("starter.go"),
            solution: predicts ? "" : try read("solution.go"),
            tests: tests,
            testCases: cases,
            forbidden: meta.forbidden ?? [],
            race: meta.race ?? false,
            prediction: predicts ? meta.prediction : nil
        )
    }

    public enum LoadError: Error {
        case noTests(String)
        /// Previsão sem opções, ou com a resposta fora delas.
        case badPrediction(String)
    }

    private struct ChapterEntry: Decodable {
        let id: String
        let title: String
        let summary: String
        let exercises: [String]
    }

    private struct ExerciseMeta: Decodable {
        let title: String
        let file: String?
        let concept: String
        let kind: Exercise.Kind
        let summary: String
        let hints: [String]
        let forbidden: [Exercise.Forbidden]?
        let race: Bool?
        let prediction: Exercise.Prediction?
    }

    /// `Resources/go`: dentro dela, uma pasta por idioma.
    public static var resourceDirectory: URL { LearnResources.directory(for: .go) }
}
