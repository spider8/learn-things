import Foundation
import LearnCore

/// O guia do curso, já dividido em blocos por tools/sql/extract.mjs.
public struct Guide: Decodable, Sendable {
    public struct Part: Decodable, Sendable, Hashable {
        public let roman: String
        public let title: String
        public let chapters: [String]
    }

    public let parts: [Part]
    public let chapters: [Chapter]

    public static func load(from directory: URL) throws -> Guide {
        try JSONDecoder().decode(Guide.self, from: Data(contentsOf: directory.appendingPathComponent("guide.json")))
    }

    /// Os ids dos exercícios dos capítulos, na ordem de `chapters`, sem decodificar o texto do
    /// guia: as Boas-vindas contam o progresso do guia sem abrir o curso.
    public static func exerciseIDs(from directory: URL) throws -> [String] {
        try JSONDecoder().decode(Outline.self, from: Data(contentsOf: directory.appendingPathComponent("guide.json")))
            .chapters.flatMap { $0.sections.flatMap { $0.blocks.flatMap(\.exerciseIDs) } }
    }

    private struct Outline: Decodable {
        struct Chapter: Decodable { let sections: [Section] }
        struct Section: Decodable { let blocks: [Block] }
        /// Só o que leva a um exercício: o tipo, o id e os blocos de dentro de um destaque.
        struct Block: Decodable {
            let type: String
            let id: String?
            let blocks: [Block]?

            var exerciseIDs: [String] {
                switch type {
                case "exercise": id.map { [$0] } ?? []
                case "callout": blocks?.flatMap(\.exerciseIDs) ?? []
                default: []
                }
            }
        }

        let chapters: [Chapter]
    }

    public func chapter(id: String) -> Chapter? { chapters.first { $0.id == id } }

    public func chapters(inPart index: Int) -> [Chapter] {
        parts[index].chapters.compactMap(chapter(id:))
    }

    /// Ordem de leitura (a das partes).
    public var ordered: [Chapter] { parts.indices.flatMap(chapters(inPart:)) }

    public func section(id: String) -> (chapter: Chapter, section: Section)? {
        let chapterID = String(id.prefix { $0 != "-" })
        guard let ch = chapter(id: chapterID), let s = ch.sections.first(where: { $0.id == id }) else { return nil }
        return (ch, s)
    }
}

public struct Chapter: Decodable, Sendable, Identifiable, Hashable {
    public let id: String
    public let num: Int
    public let title: String
    public let lede: String
    public let part: Int
    public let sections: [Section]

    public var exercises: [GuideExercise] { sections.flatMap { $0.blocks.allExercises } }
    public var quizzes: [GuideQuiz] { sections.flatMap { $0.blocks.allQuizzes } }
    public var exampleCount: Int { sections.reduce(0) { $0 + $1.blocks.filter { if case .example = $0 { true } else { false } }.count } }
}

public struct Section: Decodable, Sendable, Identifiable, Hashable {
    public let id: String
    public let title: String
    public let blocks: [GuideBlock]
}

public struct GuideExample: Decodable, Sendable, Hashable, Identifiable {
    public let id: String
    public let title: String
    public let sql: String
    public let mode: RunMode
    public let autorun: Bool
    public let expectError: String?
    public let continueOnError: Bool

    /// Um exemplo que nasceu desfeito ao final continua assim depois de editado: um COMMIT digitado
    /// nele não grava. O que já vem com BEGIN e COMMIT controla a própria transação.
    public var alwaysUndo: Bool { mode == .rollback && !SQLText.runsAsWritten(SQLText.split(sql)) }
}

/// Um exercício do guia. `forbid` são os nós que o plano não pode ter ou, no result, o que o SQL da
/// resposta não pode usar. `check` diz como corrigir: result (compara com a solução), script
/// (estado depois de `verify`), plan (nós do EXPLAIN de `target`), error (SQLSTATE esperado) ou
/// none (aberto, sem correção). `expectOn` é uma expressão regular que a mensagem ou o detalhe do
/// erro esperado precisa conter: o SQLSTATE sozinho não diz qual tabela ou constraint reclamou.
/// `expectIn` são expressões que o comando que falhou precisa conter, em qualquer caixa: um INSERT e
/// um UPDATE dão a mesma mensagem.
public struct GuideExercise: Decodable, Sendable, Hashable, Identifiable {
    public enum Check: String, Decodable, Sendable { case result, script, plan, error, none }

    /// Outro cenário em que a resposta também tem de bater com a solução: os dados da loja não
    /// exercitam toda regra do enunciado. `verify` troca o do exercício (o `target`, no plan).
    public struct Case: Decodable, Sendable, Hashable {
        public let title: String
        public let setup: String
        public let verify: String?
        public let says: [Refusal]

        /// Muitos casos só apagam índices, voltam parâmetros ou contam comandos com um trigger, e aí as linhas são
        /// as da loja. O corpo de uma função que o caso cria não conta: ele não roda no preparo.
        var changesRows: Bool {
            SQLText.split(setup).contains { statement in
                let first = SQLText.leadingWords(statement.text, count: 1)
                return ["INSERT", "UPDATE", "DELETE", "TRUNCATE", "MERGE", "COPY"].contains(first) || ["DO", "WITH"].contains(first)
                    && statement.text.range(of: #"\b(INSERT INTO|UPDATE \w|DELETE FROM|TRUNCATE|MERGE INTO)"#, options: [.regularExpression, .caseInsensitive]) != nil
            }
        }
    }

    /// O que dizer quando o caso recusa a resposta, no lugar da comparação das linhas: a tabela de um
    /// caso que mede a resposta tem colunas que o aluno nunca viu. `column` é a coluna do `verify` que
    /// diferiu (nil vale para qualquer diferença), e `{column_name}` no texto vira o valor dela.
    public struct Refusal: Decodable, Sendable, Hashable {
        public let column: String?
        public let text: String
    }

    public let id: String
    public let num: String
    public let title: String
    public let level: Int
    public let check: Check
    public let ordered: Bool
    public let names: Bool
    public let expect: [String]
    public let forbid: [String]
    public let expectError: String?
    public let expectOn: String?
    public let expectIn: [String]
    public let alsoResult: Bool
    public let cases: [Case]
    public let task: String
    public let starter: String
    public let hints: [String]
    public let solution: String
    public let verify: String
    public let target: String
    public let explain: [GuideBlock]

    /// O experimento depende de o COMMIT acontecer (medir o WAL, por exemplo): o script roda como veio.
    public var controlsTransaction: Bool {
        check == .none && SQLText.split(solution).contains { SQLText.isTxControl($0.text) }
    }
}

public struct GuideQuiz: Decodable, Sendable, Hashable, Identifiable {
    public struct Option: Decodable, Sendable, Hashable {
        /// A letra da alternativa no guia de origem, que é o que o progresso guarda. O extrator
        /// muda a ordem das alternativas, então a letra mostrada sai da posição (`letter(at:)`).
        public let key: String
        public let html: String
        public let correct: Bool
    }

    public let id: String
    public let label: String
    public let question: String
    public let options: [Option]
    public let why: String

    /// Se a alternativa de chave `key` é a certa.
    public func isRight(_ key: String) -> Bool {
        options.contains { $0.key == key && $0.correct }
    }

    public static func letter(at index: Int) -> String {
        String(UnicodeScalar(UInt8(ascii: "A") + UInt8(index)))
    }
}

public struct GuideTable: Decodable, Sendable, Hashable {
    public let head: [String]
    public let rows: [[String]]
}

public struct GuideDefinition: Decodable, Sendable, Hashable {
    public let term: String
    public let html: String
}

public indirect enum GuideBlock: Decodable, Sendable, Hashable {
    case prose(String)
    case heading(level: Int, text: String, anchor: String)
    case quote(String)
    case definitions([GuideDefinition])
    case code(lang: String, caption: String?, text: String)
    case table(GuideTable)
    case figure(svg: String, label: String?, caption: String?)
    /// Uma figura que o app desenha; o `id` é o de um caso de `SQLFigures`, no SQLUI.
    case drawing(id: String, title: String, caption: String)
    case callout(kind: String, label: String, title: String, blocks: [GuideBlock])
    case example(GuideExample)
    case exercise(GuideExercise)
    case quiz(GuideQuiz)
    case lab(id: String, title: String)

    private enum Key: String, CodingKey {
        case type, html, level, text, anchor, items, lang, caption, svg, label, kind, title, blocks, id
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        let single = try decoder.singleValueContainer()
        switch try c.decode(String.self, forKey: .type) {
        case "prose": self = .prose(try c.decode(String.self, forKey: .html))
        case "heading":
            self = .heading(level: try c.decode(Int.self, forKey: .level), text: try c.decode(String.self, forKey: .text),
                            anchor: try c.decode(String.self, forKey: .anchor))
        case "quote": self = .quote(try c.decode(String.self, forKey: .html))
        case "definitions": self = .definitions(try c.decode([GuideDefinition].self, forKey: .items))
        case "code":
            self = .code(lang: try c.decode(String.self, forKey: .lang), caption: try c.decodeIfPresent(String.self, forKey: .caption),
                         text: try c.decode(String.self, forKey: .text))
        case "table": self = .table(try single.decode(GuideTable.self))
        case "figure":
            self = .figure(svg: try c.decode(String.self, forKey: .svg), label: try c.decodeIfPresent(String.self, forKey: .label),
                           caption: try c.decodeIfPresent(String.self, forKey: .caption))
        case "drawing":
            self = .drawing(id: try c.decode(String.self, forKey: .id), title: try c.decode(String.self, forKey: .title),
                            caption: try c.decode(String.self, forKey: .caption))
        case "callout":
            self = .callout(kind: try c.decode(String.self, forKey: .kind), label: try c.decode(String.self, forKey: .label),
                            title: try c.decode(String.self, forKey: .title), blocks: try c.decode([GuideBlock].self, forKey: .blocks))
        case "example": self = .example(try single.decode(GuideExample.self))
        case "exercise": self = .exercise(try single.decode(GuideExercise.self))
        case "quiz": self = .quiz(try single.decode(GuideQuiz.self))
        case "lab": self = .lab(id: try c.decode(String.self, forKey: .id), title: try c.decode(String.self, forKey: .title))
        case let other:
            throw DecodingError.dataCorruptedError(forKey: .type, in: c, debugDescription: "unknown block: \(other)")
        }
    }
}

extension [GuideBlock] {
    var allExercises: [GuideExercise] {
        flatMap { b -> [GuideExercise] in
            switch b {
            case .exercise(let e): [e]
            case .callout(_, _, _, let inner): inner.allExercises
            default: []
            }
        }
    }

    var allQuizzes: [GuideQuiz] {
        flatMap { b -> [GuideQuiz] in
            switch b {
            case .quiz(let q): [q]
            case .callout(_, _, _, let inner): inner.allQuizzes
            default: []
            }
        }
    }
}
