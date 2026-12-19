import Foundation
import LearnCore

/// Um checkpoint: uma peça para o aluno escrever, com enunciado, código inicial e testes.
/// Cada um mora numa pasta própria dentro da pasta `checkpoints` de uma parte do curso.
public struct Checkpoint: Identifiable, Hashable, Sendable {
    /// O nome da pasta, que também nomeia o arquivo do aluno: `reassembler` → `reassembler.ts`.
    /// Único entre as partes do curso.
    public let id: String
    /// A parte do curso a que o checkpoint pertence, como o curso a chama ("tcp", "http").
    public let part: String
    /// A ordem do checkpoint na parte, que é também o número do marcador no arquivo de referência.
    public let number: Int
    /// "Checkpoint 3", "HTTP 3": o número com o nome que a parte dá às peças.
    public let badge: String
    public let title: String
    public let concept: String
    /// O papel da peça em poucas palavras, no mapa da Visão geral.
    public let role: String?
    /// A leitura que explica a peça.
    public let chapter: String?
    /// Os nomes que o arquivo do aluno define e que trocam a referência.
    public let pieces: [String]
    /// O enunciado em Markdown: parágrafos separados por linha em branco, só código e negrito.
    public let summary: String
    public let hints: [String]
    /// A leitura do painel: o porquê da peça, antes do contrato.
    public let reading: Reading?
    /// O desenho próprio do curso acima dos passos de um teste (a fita do Reassembler é `"tape"`);
    /// sem ele, só os passos.
    public let view: String?
    public let starter: String
    /// Os testes em TypeScript, no formato do harness.
    public let tests: String
    /// A peça de referência: o trecho do checkpoint no arquivo de referência da parte.
    public let solution: String

    public struct Reading: Hashable, Sendable, Decodable {
        public let title: String
        /// Markdown, como o enunciado.
        public let text: String
        /// As regras de ouro da peça, uma frase cada.
        public let rules: [String]
    }

    public var fileName: String { id + ".ts" }

    /// A rota da tela do checkpoint, a mesma da busca, dos marcadores e do `-route`.
    public static func route(_ id: String) -> String { "checkpoint:" + id }
}

/// Os checkpoints de uma parte, em ordem.
public struct CheckpointBook: Sendable {
    public let checkpoints: [Checkpoint]

    public init(checkpoints: [Checkpoint]) {
        self.checkpoints = checkpoints
    }

    public func checkpoint(id: String) -> Checkpoint? { checkpoints.first { $0.id == id } }

    public func next(after id: String) -> Checkpoint? {
        guard let i = checkpoints.firstIndex(where: { $0.id == id }), i + 1 < checkpoints.count else { return nil }
        return checkpoints[i + 1]
    }

    public func previous(before id: String) -> Checkpoint? {
        guard let i = checkpoints.firstIndex(where: { $0.id == id }), i > 0 else { return nil }
        return checkpoints[i - 1]
    }

    /// Lê os checkpoints de `folder`, uma pasta por checkpoint com `checkpoint.json`, `starter.ts`
    /// e `tests.ts`. A solução de cada um é o trecho dele em `reference`, cortado pelos marcadores
    /// `Checkpoint N`; `badge` é o nome que a parte dá às peças ("Checkpoint", "HTTP").
    public static func load(folder: URL, part: String, badge: String, reference: String, language: AppLanguage) throws -> CheckpointBook {
        let checkpoints = try ids(in: folder).map { id in
            let dir = folder.appendingPathComponent(id)
            let meta = try JSONDecoder().decode(Meta.self, from: Data(contentsOf: dir.appendingPathComponent("checkpoint.json")))
            return Checkpoint(
                id: id,
                part: part,
                number: meta.number,
                badge: badge + " " + String(meta.number),
                title: meta.title,
                concept: meta.concept,
                role: meta.role,
                chapter: meta.chapter,
                pieces: meta.pieces,
                summary: meta.summary,
                hints: meta.hints,
                reading: meta.reading,
                view: meta.view,
                starter: try String(contentsOf: dir.appendingPathComponent("starter.ts"), encoding: .utf8),
                tests: try String(contentsOf: dir.appendingPathComponent("tests.ts"), encoding: .utf8),
                solution: try section(of: reference, checkpoint: meta.number, language: language)
            )
        }
        return CheckpointBook(checkpoints: checkpoints.sorted { $0.number < $1.number })
    }

    /// Os checkpoints de uma pasta na ordem, só com o id e o título: lê o `checkpoint.json` de
    /// cada um e nada mais, sem o arquivo de referência nem o sucrase.
    public static func items(in folder: URL) throws -> [CourseItem] {
        let headings = try ids(in: folder).map { id in
            let heading = try JSONDecoder().decode(Heading.self, from: Data(contentsOf: folder.appendingPathComponent(id).appendingPathComponent("checkpoint.json")))
            return (number: heading.number, item: CourseItem(id: id, title: heading.title))
        }
        return headings.sorted { $0.number < $1.number }.map(\.item)
    }

    /// O que a busca global procura num checkpoint: o título, o conceito, o enunciado e a leitura
    /// do painel. As dicas, os testes e a peça de referência ficam fora.
    public static func searchDocuments(in folder: URL) throws -> [SearchDocument] {
        let briefs = try ids(in: folder).map { id in
            (id, try JSONDecoder().decode(Brief.self, from: Data(contentsOf: folder.appendingPathComponent(id).appendingPathComponent("checkpoint.json"))))
        }
        return briefs.sorted { $0.1.number < $1.1.number }.map { id, brief in
            let text = [brief.concept, brief.summary, brief.reading?.title, brief.reading?.text].compactMap { $0 }.joined(separator: "\n\n")
            return SearchDocument(kind: .checkpoint, title: brief.title, place: nil, text: SearchText.plain(text),
                                  target: SearchTarget(route: Checkpoint.route(id)))
        }
    }

    private struct Brief: Decodable {
        struct Reading: Decodable {
            let title: String
            let text: String
        }

        let number: Int
        let title: String
        let concept: String
        let summary: String
        let reading: Reading?
    }

    /// As pastas com um `checkpoint.json`; o nome da pasta é o id.
    private static func ids(in folder: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .filter { FileManager.default.fileExists(atPath: folder.appendingPathComponent($0).appendingPathComponent("checkpoint.json").path) }
    }

    /// O trecho entre `/* ---------- Checkpoint N ---------- */` e o próximo marcador, com os
    /// comentários no idioma pedido: fica a linha `// en:` ou `// pt:`, sem a etiqueta.
    static func section(of reference: String, checkpoint number: Int, language: AppLanguage) throws -> String {
        let marker = /\/\* -+ Checkpoint (\d+) -+ \*\/\n/
        let marks = reference.matches(of: marker)
        guard let i = marks.firstIndex(where: { Int($0.output.1) == number }) else {
            throw LoadError.missingSection(number)
        }
        let end = i + 1 < marks.count ? marks[i + 1].range.lowerBound : reference.endIndex
        let tagged = /^(\s*)\/\/ (en|pt): (.*)$/
        let lines = reference[marks[i].range.upperBound..<end].split(separator: "\n", omittingEmptySubsequences: false).compactMap { line -> String? in
            guard let match = line.wholeMatch(of: tagged) else { return String(line) }
            return match.output.2 == language.rawValue ? "\(match.output.1)// \(match.output.3)" : nil
        }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines) + "\n"
    }

    public enum LoadError: Error {
        case missingSection(Int)
    }

    private struct Heading: Decodable {
        let number: Int
        let title: String
    }

    private struct Meta: Decodable {
        let number: Int
        let title: String
        let concept: String
        let role: String?
        let chapter: String?
        let pieces: [String]
        let summary: String
        let hints: [String]
        let reading: Checkpoint.Reading?
        let view: String?
    }
}
