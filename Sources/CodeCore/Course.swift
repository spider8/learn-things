import Foundation
import LearnCore

/// Um capítulo: texto para ler, com exemplos que rodam, e os exercícios que praticam o que ele
/// ensina. Num curso com guias (o de shell), os do curso vêm primeiro e os guias a fundo depois.
public struct Chapter: Identifiable, Hashable, Sendable {
    public enum Part: String, Sendable, Hashable, Decodable {
        /// O curso, para ler em ordem.
        case course
        /// Um guia a fundo de uma ferramenta, para consultar.
        case guide
    }

    public let id: String
    public let part: Part
    /// A posição dentro da parte: capítulo 3 do curso, guia 2.
    public let number: Int
    public let title: String
    /// A abertura, em itálico abaixo do título.
    public let summary: String
    /// Markdown: `##`, listas com `- `, `> ` para notas e blocos de código.
    public let text: String
    /// Exemplo do capítulo disponível também na lista do Rascunho.
    public let sample: String?
    public let exercises: [Exercise]

    /// Como as listas chamam um capítulo: "3. Structs", e um guia "Guia 2 · Goroutines".
    public static func listName(_ part: Part, number: Int, title: String, language: AppLanguage) -> String {
        switch part {
        case .course: "\(number). \(title)"
        case .guide: language.t("Guide \(number) · ", "Guia \(number) · ") + title
        }
    }
}

/// Um exercício: um arquivo para o aluno completar ou consertar até os testes passarem, ou, nos
/// de previsão, um programa pronto sobre o qual ele aposta antes de rodar.
public struct Exercise: Identifiable, Hashable, Sendable {
    /// O nome da pasta; o mesmo nos dois idiomas, porque o progresso e as rotas usam ele.
    public let id: String
    public let chapter: String
    /// O idioma do curso de onde o exercício veio: escolhe nomes e mensagens dos testes.
    public let language: AppLanguage
    /// O nome do arquivo do aluno, que aparece em cada erro: `oven_time.rs`, `dobro.go`, `conta.sh`.
    public let fileName: String
    public let title: String
    public let concept: String
    public let kind: Kind
    /// O enunciado em Markdown.
    public let summary: String
    public let hints: [String]
    public let starter: String
    public let solution: String
    /// O arquivo de testes como o autor escreveu (o módulo do Rust, o `_test.go` do Go). Vazio
    /// quando os testes são dados (os de script) e nos de previsão.
    public let testSource: String
    public let tests: [TestCase]
    /// Palavras que o código do aluno não pode usar, como `clone` num exercício de refatorar.
    public let forbidden: [WordRule]
    /// O que o código do aluno precisa ter, quando os testes não percebem a falta: o
    /// `set -euo pipefail` que o enunciado manda manter.
    public let required: [WordRule]
    /// Só nos de previsão.
    public let prediction: Prediction?
    /// Os arquivos de exemplo do curso que vão para a pasta de cada teste.
    public let data: [String]
    /// O que o `exercise.json` traz além do comum, para o motor da linguagem: `race` no Go,
    /// `builtinsOnly` no shell.
    public let options: [String: JSONValue]

    public init(id: String, chapter: String, language: AppLanguage, fileName: String, title: String, concept: String,
                kind: Kind, summary: String, hints: [String], starter: String, solution: String, testSource: String,
                tests: [TestCase], forbidden: [WordRule] = [], required: [WordRule] = [], prediction: Prediction? = nil,
                data: [String] = [], options: [String: JSONValue] = [:]) {
        self.id = id
        self.chapter = chapter
        self.language = language
        self.fileName = fileName
        self.title = title
        self.concept = concept
        self.kind = kind
        self.summary = summary
        self.hints = hints
        self.starter = starter
        self.solution = solution
        self.testSource = testSource
        self.tests = tests
        self.forbidden = forbidden
        self.required = required
        self.prediction = prediction
        self.data = data
        self.options = options
    }

    public enum Kind: String, Sendable, Decodable {
        /// O código não compila, ou tem um defeito; o aluno conserta.
        case fix
        /// O aluno escreve o corpo das funções, ou o script.
        case write
        /// O aluno lê um programa e diz o que acontece quando ele roda.
        case predict
        /// O código funciona de um jeito que o exercício proíbe (uma cópia, um laço); o aluno
        /// reescreve sem isso, e os testes continuam passando.
        case refactor
    }

    /// Uma palavra que o código do aluno não pode ter, ou que precisa ter. Comentários e textos entre
    /// aspas não contam.
    public struct WordRule: Hashable, Sendable, Decodable {
        /// Uma palavra inteira: `clone` pega `.clone()`, mas não `clonar`.
        public let word: String
        /// Por que não pode, ou por que precisa, numa frase.
        public let reason: String
        /// Uma expressão regular procurada no lugar de `word`, que passa a ser só o nome mostrado ao
        /// aluno: "um laço, qualquer um", "a constante usada, e não só declarada". Uma palavra
        /// obrigatória a procura no código inteiro; uma proibida, em cada linha.
        public let pattern: String?

        public init(word: String, reason: String, pattern: String? = nil) {
            self.word = word
            self.reason = reason
            self.pattern = pattern
        }

        func appears(in text: Substring) -> Bool {
            guard let pattern else { return Exercise.containsWord(word, in: text) }
            return text.range(of: pattern, options: .regularExpression) != nil
        }
    }

    /// Uma palavra proibida que o código do aluno usa, ou uma obrigatória que ele não tem.
    public struct Violation: Hashable, Sendable {
        public let word: String
        public let reason: String
        /// Onde está a palavra proibida; `nil` quando a violação é a falta de uma obrigatória.
        public let line: Int?
    }

    /// Um programa, as respostas possíveis e o que ele faz de verdade.
    public struct Prediction: Hashable, Sendable, Decodable {
        public let options: [Option]
        /// O `id` da opção certa.
        public let answer: String
        /// Conferido nos testes do pacote contra a ferramenta de verdade, para a resposta nunca mentir.
        public let expect: Expectation
        /// Markdown, mostrado depois da resposta.
        public let explanation: String

        public struct Option: Hashable, Sendable, Decodable, Identifiable {
            public let id: String
            public let label: String
        }

        /// O que o programa faz: não compila com um erro que contém `error`, ou roda e imprime
        /// `output` (com o código `status`, e `stderr` na saída de erro), ou entra em pânico (com
        /// uma mensagem que contém `panic`, se dada).
        public struct Expectation: Hashable, Sendable, Decodable {
            public let error: String?
            public let output: String?
            public let panics: Bool?
            public let panic: String?
            public let status: Int32?
            public let stderr: String?

            enum CodingKeys: String, CodingKey { case error, output, stdout, panics, panic, status, stderr }

            public init(from decoder: any Decoder) throws {
                let c = try decoder.container(keyedBy: CodingKeys.self)
                error = try c.decodeIfPresent(String.self, forKey: .error)
                // O curso de shell chama a saída de `stdout`.
                output = try c.decodeIfPresent(String.self, forKey: .output) ?? c.decodeIfPresent(String.self, forKey: .stdout)
                panics = try c.decodeIfPresent(Bool.self, forKey: .panics)
                panic = try c.decodeIfPresent(String.self, forKey: .panic)
                status = try c.decodeIfPresent(Int32.self, forKey: .status)
                stderr = try c.decodeIfPresent(String.self, forKey: .stderr)
            }
        }

        public var correctOption: Option? { options.first { $0.id == answer } }
    }

    /// O código da função de um teste, para a tela mostrar o que ele chama.
    public func testCode(of test: TestCase) -> TestCode? {
        guard let function = test.function else { return nil }
        let lines = testSource.components(separatedBy: "\n")
        let opening = try! Regex("^\\s*(?:fn|func)\\s+\(NSRegularExpression.escapedPattern(for: function))\\s*\\(")
        guard var first = lines.firstIndex(where: { $0.firstMatch(of: opening) != nil }) else { return nil }
        // Os testes são formatados: a chave que fecha a função fica no recuo dela.
        let closing = lines[first].prefix(while: \.isWhitespace) + "}"
        guard let last = lines[first...].firstIndex(where: { $0 == closing }) else { return nil }
        // Um `#[should_panic]` muda o que o teste espera.
        while first > 0, lines[first - 1].contains("#[should_panic") { first -= 1 }
        return TestCode(firstLine: first + 1, lines: Array(lines[first...last]))
    }

    /// As palavras proibidas que aparecem no código. `clean` é o código com comentários e
    /// textos trocados por espaços, como o realce da linguagem os vê.
    public func violations(inCleaned clean: String) -> [Violation] {
        guard !forbidden.isEmpty else { return [] }
        var out: [Violation] = []
        for (n, line) in clean.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            for rule in forbidden where rule.appears(in: line) {
                out.append(Violation(word: rule.word, reason: rule.reason, line: n + 1))
            }
        }
        return out
    }

    /// As palavras obrigatórias que não aparecem no código.
    public func missing(inCleaned clean: String) -> [Violation] {
        required
            .filter { !$0.appears(in: clean[...]) }
            .map { Violation(word: $0.word, reason: $0.reason, line: nil) }
    }

    static func containsWord(_ word: String, in line: Substring) -> Bool {
        var rest = line[...]
        while let r = rest.range(of: word) {
            let before = r.lowerBound == line.startIndex ? nil : line[line.index(before: r.lowerBound)]
            let after = r.upperBound == line.endIndex ? nil : line[r.upperBound]
            func isWord(_ c: Character?) -> Bool { c.map { $0.isLetter || $0.isNumber || $0 == "_" } ?? false }
            if !isWord(before), !isWord(after) { return true }
            rest = line[r.upperBound...]
        }
        return false
    }
}

/// Um teste do exercício. Os de Rust e Go chamam uma função do arquivo de testes; os de shell
/// rodam o script inteiro com argumentos, entrada e arquivos, e comparam o que sai.
public struct TestCase: Hashable, Sendable {
    /// "Dobra um número positivo".
    public let title: String
    /// A função de teste: `dobra_positivo`, `TestDobro`.
    public let function: String?
    /// Como rodar o programa inteiro e o que esperar dele.
    public let program: ProgramTest?

    public init(title: String, function: String? = nil, program: ProgramTest? = nil) {
        self.title = title
        self.function = function
        self.program = program
    }
}

/// Uma função do arquivo de testes, com o número da linha em que ela começa lá.
public struct TestCode: Hashable, Sendable {
    public let firstLine: Int
    public let lines: [String]

    /// As linhas numeradas como as dos erros, com uma marca na que falhou.
    public func numbered(marking failed: Int?) -> String {
        let width = String(firstLine + lines.count - 1).count
        return lines.enumerated().map { i, text in
            let number = String(firstLine + i)
            return (firstLine + i == failed ? "▸ " : "  ") + String(repeating: " ", count: width - number.count)
                + "\(number) │ " + text.replacingOccurrences(of: "\t", with: "    ")
        }.joined(separator: "\n")
    }
}

/// O código de saída que um teste aceita. No `tests.json`: um número, `"nonzero"` ou `"any"`.
/// O número só entra quando o enunciado o diz.
public enum ExitRule: Hashable, Sendable, Decodable, ExpressibleByIntegerLiteral {
    case code(Int32)
    /// Qualquer um, menos o 0: o enunciado só pede que o programa avise a falha.
    case nonzero
    /// O enunciado não fala do código: não achar nada é 0 no `awk` e 1 no `grep`.
    case any

    public init(integerLiteral value: Int32) { self = .code(value) }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let code = try? c.decode(Int32.self) { self = .code(code); return }
        switch try c.decode(String.self) {
        case "nonzero": self = .nonzero
        case "any": self = .any
        case let other: throw DecodingError.dataCorruptedError(in: c, debugDescription: "status: \(other)")
        }
    }

    public func accepts(_ status: Int32) -> Bool {
        switch self {
        case .code(let code): status == code
        case .nonzero: status != 0
        case .any: true
        }
    }

    /// Como a tela o escreve depois de "esperado".
    public func text(in lang: AppLanguage) -> String {
        switch self {
        case .code(let code): String(code)
        case .nonzero: lang.t("anything but 0", "qualquer um diferente de 0")
        case .any: lang.t("any", "qualquer um")
        }
    }
}

/// Uma execução do programa do aluno, com argumentos, entrada e arquivos, e o que ela precisa
/// produzir.
public struct ProgramTest: Hashable, Sendable, Decodable {
    public let args: [String]
    /// O que chega pela entrada padrão; sem ela, a entrada é `/dev/null`.
    public let stdin: String?
    /// Arquivos criados na pasta do teste antes de rodar: nome → conteúdo. No shell, um nome que
    /// termina em `/` é uma pasta vazia, aqui e no `filesAfter`.
    public let files: [String: String]
    /// A saída exata. Uma quebra de linha a mais ou a menos no fim não conta.
    public let stdout: String?
    /// O código de saída esperado; sem ele, 0.
    public let status: ExitRule
    /// Um trecho que precisa aparecer na saída de erro.
    public let stderr: String?
    /// Arquivos que precisam existir depois, com este conteúdo exato.
    public let filesAfter: [String: String]
    /// Arquivos que não podem existir depois (um temporário que o script devia apagar).
    public let absent: [String]

    public init(args: [String] = [], stdin: String? = nil, files: [String: String] = [:], stdout: String? = nil,
                status: ExitRule = 0, stderr: String? = nil, filesAfter: [String: String] = [:], absent: [String] = []) {
        self.args = args
        self.stdin = stdin
        self.files = files
        self.stdout = stdout
        self.status = status
        self.stderr = stderr
        self.filesAfter = filesAfter
        self.absent = absent
    }

    enum CodingKeys: String, CodingKey { case args, stdin, files, stdout, status, stderr, filesAfter, absent }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        args = try c.decodeIfPresent([String].self, forKey: .args) ?? []
        stdin = try c.decodeIfPresent(String.self, forKey: .stdin)
        files = try c.decodeIfPresent([String: String].self, forKey: .files) ?? [:]
        stdout = try c.decodeIfPresent(String.self, forKey: .stdout)
        status = try c.decodeIfPresent(ExitRule.self, forKey: .status) ?? 0
        stderr = try c.decodeIfPresent(String.self, forKey: .stderr)
        filesAfter = try c.decodeIfPresent([String: String].self, forKey: .filesAfter) ?? [:]
        absent = try c.decodeIfPresent([String].self, forKey: .absent) ?? []
    }

    /// A linha de comando do teste como se digitaria no terminal: `bash conta.sh "a b" < entrada`.
    public func commandLine(runner: String, file: String) -> String {
        var parts = [runner, file] + args.map(Self.quoted)
        if stdin != nil { parts.append("< stdin") }
        return parts.joined(separator: " ")
    }

    static func quoted(_ arg: String) -> String {
        if !arg.isEmpty, arg.allSatisfy({ $0.isLetter || $0.isNumber || "-_./=:,+%@".contains($0) }) { return arg }
        return "'" + arg.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

/// Um arquivo de exemplo do curso: está na pasta de todo exemplo e do Rascunho.
public struct DataFile: Hashable, Sendable, Identifiable {
    public let name: String
    public let content: String
    public var id: String { name }

    public var lineCount: Int { content.reduce(0) { $1 == "\n" ? $0 + 1 : $0 } }
}

public struct Course: Sendable {
    public let id: CourseID
    public let language: AppLanguage
    public let chapters: [Chapter]
    public let data: [DataFile]

    public var exercises: [Exercise] { chapters.flatMap(\.exercises) }
    public var lessons: [Chapter] { chapters.filter { $0.part == .course } }
    public var guides: [Chapter] { chapters.filter { $0.part == .guide } }

    public func chapter(id: String) -> Chapter? { chapters.first { $0.id == id } }
    public func exercise(id: String) -> Exercise? { exercises.first { $0.id == id } }

    /// Os arquivos de exemplo pelo nome, para a pasta de uma rodada.
    public var dataFiles: [String: String] {
        Dictionary(uniqueKeysWithValues: data.map { ($0.name, $0.content) })
    }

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

    /// O aluno pode resolver os exercícios em qualquer ordem.
    public func successMessage(after exercise: Exercise, solvedCount: Int) -> String {
        let remaining = exercises.count - solvedCount
        if remaining == 0 {
            return language.t("You have finished every exercise.", "Você terminou todos os exercícios.")
        }
        if let next = next(after: exercise) {
            // Um título que já termina em pontuação ("Quem sobrou?") não ganha outro ponto.
            let title = next.title.last.map { ".?!".contains($0) } == true ? next.title : next.title + "."
            return language.t("Next: ", "Próximo: ") + title
        }
        return remaining == 1
            ? language.t("1 exercise left.", "Falta 1 exercício.")
            : language.t("\(remaining) exercises left.", "Faltam \(remaining) exercícios.")
    }

    /// Lê `<idioma>/chapters/index.json`, um `<id>.md` por capítulo, a pasta
    /// `<idioma>/exercises/<id>` de cada exercício que o índice cita e os arquivos de
    /// `<idioma>/data`, se houver. Os ids são os mesmos nos dois idiomas: o progresso e as rotas
    /// usam eles.
    public static func load(_ format: CourseFormat, from resources: URL, language: AppLanguage) throws -> Course {
        let base = resources.appendingPathComponent(language.rawValue)
        let chapters = base.appendingPathComponent("chapters")
        let index = try chapterIndex(in: base)
        let exercises = base.appendingPathComponent("exercises")
        var counters: [Chapter.Part: Int] = [:]
        let loaded = try index.map { entry in
            let part = entry.part ?? .course
            counters[part, default: 0] += 1
            let text = try String(contentsOf: chapters.appendingPathComponent(entry.id + ".md"), encoding: .utf8)
            return Chapter(
                id: entry.id,
                part: part,
                number: counters[part]!,
                title: entry.title,
                summary: entry.summary,
                text: text,
                sample: format.sample(text),
                exercises: try entry.exercises.map { try loadExercise($0, chapter: entry.id, language: language, format: format, from: exercises) }
            )
        }
        let dataDir = base.appendingPathComponent("data")
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: dataDir.path)) ?? [])
            .filter { !$0.hasPrefix(".") }.sorted()
        let data = try names.map { DataFile(name: $0, content: try String(contentsOf: dataDir.appendingPathComponent($0), encoding: .utf8)) }
        return Course(id: format.course, language: language, chapters: loaded, data: data)
    }

    /// Os ids dos exercícios na ordem do curso, lidos só do índice dos capítulos: as Boas-vindas
    /// contam o progresso com eles sem carregar o curso.
    public static func exerciseIDs(from resources: URL, language: AppLanguage) throws -> [String] {
        try chapterIndex(in: resources.appendingPathComponent(language.rawValue)).flatMap(\.exercises)
    }

    /// O título de um exercício, lido só do `exercise.json` dele.
    public static func exerciseTitle(_ id: String, from resources: URL, language: AppLanguage) throws -> String {
        let meta = resources.appendingPathComponent(language.rawValue).appendingPathComponent("exercises")
            .appendingPathComponent(id).appendingPathComponent("exercise.json")
        return try JSONDecoder().decode(Title.self, from: Data(contentsOf: meta)).title
    }

    /// Os exercícios na ordem do curso, com o título, o capítulo e como voltam na revisão (uma
    /// previsão se responde na tela de revisão; o resto se refaz). Lê o índice e o
    /// `exercise.json` de cada um, sem os testes nem os arquivos.
    public static func studyItems(from resources: URL, language: AppLanguage) throws -> [StudyItem] {
        let base = resources.appendingPathComponent(language.rawValue)
        let folder = base.appendingPathComponent("exercises")
        return try numberedChapters(in: base, language: language).flatMap { chapter, name in
            try chapter.exercises.map { id in
                let url = folder.appendingPathComponent(id).appendingPathComponent("exercise.json")
                let meta = try JSONDecoder().decode(Meta.self, from: Data(contentsOf: url))
                return StudyItem(id: id, title: meta.title, place: name, review: meta.kind == .predict ? .inline : .redo)
            }
        }
    }

    /// Os capítulos, com as seções, e os exercícios na ordem do curso, como telas que se abrem por
    /// rota. Lê o índice, o Markdown dos capítulos e o `exercise.json` de cada exercício.
    public static func places(from resources: URL, language: AppLanguage) throws -> [CoursePlace] {
        let base = resources.appendingPathComponent(language.rawValue)
        let folder = base.appendingPathComponent("chapters")
        let chapters = try numberedChapters(in: base, language: language).map { chapter, name in
            let markdown = try String(contentsOf: folder.appendingPathComponent(chapter.id + ".md"), encoding: .utf8)
            return CoursePlace(route: "chapter:" + chapter.id, title: name, sections: CourseSection.markdown(markdown))
        }
        let exercises = try studyItems(from: resources, language: language).map {
            CoursePlace(route: "exercise:" + $0.id, title: $0.title, place: $0.place)
        }
        return chapters + exercises
    }

    /// O que a busca global procura no curso: cada seção `## ` dos capítulos, que abre o
    /// capítulo rolado até ela, e o enunciado de cada exercício. Lê o índice, o Markdown e o
    /// `exercise.json` de cada exercício; soluções, dicas e testes ficam fora.
    public static func searchDocuments(from resources: URL, language: AppLanguage) throws -> [SearchDocument] {
        let base = resources.appendingPathComponent(language.rawValue)
        let chapters = base.appendingPathComponent("chapters")
        let folder = base.appendingPathComponent("exercises")
        return try chapterIndex(in: base).flatMap { chapter in
            let route = "chapter:" + chapter.id
            let markdown = try String(contentsOf: chapters.appendingPathComponent(chapter.id + ".md"), encoding: .utf8)
            let sections = SearchText.sections(markdown).map { heading, text in
                heading.map {
                    SearchDocument(kind: .section, title: SearchText.plain($0), place: chapter.title, text: text,
                                   target: SearchTarget(route: route, anchor: $0))
                } ?? SearchDocument(kind: .section, title: chapter.title, text: [chapter.summary, text].filter { !$0.isEmpty }.joined(separator: "\n\n"),
                                    target: SearchTarget(route: route))
            }
            let exercises = try chapter.exercises.map { id in
                let url = folder.appendingPathComponent(id).appendingPathComponent("exercise.json")
                let meta = try JSONDecoder().decode(Meta.self, from: Data(contentsOf: url))
                return SearchDocument(kind: meta.kind == .predict ? .question : .exercise, title: meta.title, place: chapter.title,
                                      text: SearchText.plain(meta.summary), target: SearchTarget(route: "exercise:" + id))
            }
            return sections + exercises
        }
    }

    private static func chapterIndex(in base: URL) throws -> [ChapterEntry] {
        let url = base.appendingPathComponent("chapters").appendingPathComponent("index.json")
        return try JSONDecoder().decode([ChapterEntry].self, from: Data(contentsOf: url))
    }

    /// Os capítulos com o nome que a barra lateral mostra (`Chapter.listName`).
    private static func numberedChapters(in base: URL, language: AppLanguage) throws -> [(ChapterEntry, String)] {
        var counters: [Chapter.Part: Int] = [:]
        return try chapterIndex(in: base).map { entry in
            let part = entry.part ?? .course
            counters[part, default: 0] += 1
            return (entry, Chapter.listName(part, number: counters[part]!, title: entry.title, language: language))
        }
    }

    static func loadExercise(_ id: String, chapter: String, language: AppLanguage, format: CourseFormat, from folder: URL) throws -> Exercise {
        let dir = folder.appendingPathComponent(id)
        func read(_ name: String) throws -> String {
            try String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8)
        }
        let metaData = try Data(contentsOf: dir.appendingPathComponent("exercise.json"))
        let meta = try JSONDecoder().decode(ExerciseMeta.self, from: metaData)
        let extension_ = "." + format.fileExtension
        // Um exercício de previsão é só o programa: sem testes nem solução.
        let predicts = meta.kind == .predict
        if predicts {
            guard let prediction = meta.prediction, prediction.correctOption != nil else { throw LoadError.badPrediction(id) }
        }
        let testSource = predicts ? "" : try read(format.testsFile)
        let tests = predicts ? [] : try format.parseTests(testSource)
        guard predicts || !tests.isEmpty else { throw LoadError.noTests(id) }
        let base = meta.file ?? id
        var options = (try? JSONDecoder().decode([String: JSONValue].self, from: metaData)) ?? [:]
        for key in ExerciseMeta.CodingKeys.allCases { options.removeValue(forKey: key.rawValue) }
        return Exercise(
            id: id,
            chapter: chapter,
            language: language,
            fileName: base.hasSuffix(extension_) ? base : base + extension_,
            title: meta.title,
            concept: meta.concept,
            kind: meta.kind,
            summary: meta.summary,
            hints: meta.hints,
            starter: try read("starter" + extension_),
            solution: predicts ? "" : try read("solution" + extension_),
            testSource: format.testsAreCode ? testSource : "",
            tests: tests,
            forbidden: meta.forbidden ?? [],
            required: meta.required ?? [],
            prediction: predicts ? meta.prediction : nil,
            data: meta.data ?? [],
            options: options
        )
    }

    public enum LoadError: Error {
        case noTests(String)
        /// Previsão sem opções, ou com a resposta fora delas.
        case badPrediction(String)
    }

    private struct ChapterEntry: Decodable {
        let id: String
        let part: Chapter.Part?
        let title: String
        let summary: String
        let exercises: [String]
    }

    private struct Title: Decodable {
        let title: String
    }

    private struct Meta: Decodable {
        let title: String
        let kind: Exercise.Kind
        let summary: String
    }

    private struct ExerciseMeta: Decodable {
        let title: String
        let file: String?
        let concept: String
        let kind: Exercise.Kind
        let summary: String
        let hints: [String]
        let forbidden: [Exercise.WordRule]?
        let required: [Exercise.WordRule]?
        let prediction: Exercise.Prediction?
        let data: [String]?

        enum CodingKeys: String, CodingKey, CaseIterable {
            case title, file, concept, kind, summary, hints, forbidden, required, prediction, data
        }
    }

    /// Os blocos cercados por crases de um texto em Markdown, na ordem: o que vem depois das
    /// crases e o corpo.
    public static func fencedBlocks(in markdown: String) -> [(info: String, body: String)] {
        var out: [(info: String, body: String)] = []
        var open: (info: String, lines: [String])?
        for line in markdown.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if var block = open {
                if trimmed.hasPrefix("```") {
                    out.append((block.info, block.lines.joined(separator: "\n")))
                    open = nil
                } else {
                    block.lines.append(line)
                    open = block
                }
            } else if trimmed.hasPrefix("```") {
                open = (String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces), [])
            }
        }
        return out
    }
}

/// Como um curso de programação guarda os seus arquivos: a extensão do código, o arquivo de
/// testes de cada exercício e como lê-lo.
public struct CourseFormat: Sendable {
    public let course: CourseID
    /// `rs`, `go`, `sh`: o código inicial é `starter.<ext>`, a solução `solution.<ext>`.
    public let fileExtension: String
    /// `tests.rs`, `main_test.go`, `tests.json`.
    public let testsFile: String
    /// O arquivo de testes é código que o motor compila (e não dados que ele lê).
    public let testsAreCode: Bool
    public let parseTests: @Sendable (String) throws -> [TestCase]
    /// O exemplo de um capítulo que também vai para a lista do Rascunho, já pronto para rodar.
    public let sample: @Sendable (_ chapterText: String) -> String?

    public init(course: CourseID, fileExtension: String, testsFile: String, testsAreCode: Bool,
                parseTests: @escaping @Sendable (String) throws -> [TestCase],
                sample: @escaping @Sendable (String) -> String? = { _ in nil }) {
        self.course = course
        self.fileExtension = fileExtension
        self.testsFile = testsFile
        self.testsAreCode = testsAreCode
        self.parseTests = parseTests
        self.sample = sample
    }

    /// `Resources/<curso>`: dentro dela, uma pasta por idioma.
    public var resources: URL { LearnResources.directory(for: course) }
}
