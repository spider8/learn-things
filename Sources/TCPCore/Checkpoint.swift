import Foundation
import LearnCore

/// A parte do curso: a pilha TCP/IP do CS 144, ou o HTTP/1.1 construído em cima dela.
public enum Part: String, Sendable, CaseIterable {
    case tcp, http

    /// Where the part's `checkpoints/` and `readings/` live inside `<lang>/`.
    func directory(in languageDirectory: URL) -> URL {
        self == .tcp ? languageDirectory : languageDirectory.appendingPathComponent("http")
    }

    /// The TypeScript file with the part's reference pieces, split by `Checkpoint N` markers.
    func reference(in sources: StackSources) -> String {
        self == .tcp ? sources.stack : sources.http
    }
}

/// Um checkpoint: uma peça para o aluno escrever, com enunciado, código inicial e testes.
/// Cada um mora numa pasta de `Resources/<lang>/checkpoints` (ou `<lang>/http/checkpoints`).
public struct Checkpoint: Identifiable, Hashable, Sendable {
    /// O nome da pasta, que também nomeia o arquivo do aluno: `reassembler` → `reassembler.ts`.
    /// Único entre as duas partes.
    public let id: String
    public let part: Part
    /// O número do checkpoint no CS 144, ou a ordem dele na parte HTTP.
    public let number: Int
    public let title: String
    public let concept: String
    /// O papel da peça em poucas palavras, no mapa da pilha da Visão geral. Só a parte TCP tem.
    public let role: String?
    /// O capítulo dos Fundamentos que explica a peça.
    public let chapter: String?
    /// Os nomes que o arquivo do aluno define e que trocam a referência.
    public let pieces: [String]
    /// O enunciado em Markdown: parágrafos separados por linha em branco, só código e negrito.
    public let summary: String
    public let hints: [String]
    /// A leitura do painel: o porquê da peça, antes do contrato.
    public let reading: Reading?
    /// A tela de baixo: `.tape` desenha a fita de bytes do Reassembler.
    public let view: DetailView
    public let starter: String
    /// Os testes em TypeScript, no formato do harness.
    public let tests: String
    /// A peça de referência: o trecho do checkpoint em `stack.ts`.
    public let solution: String

    public enum DetailView: String, Sendable, Decodable {
        case steps, tape
    }

    public struct Reading: Hashable, Sendable, Decodable {
        public let title: String
        /// Markdown, como o enunciado.
        public let text: String
        /// As regras de ouro da peça, uma frase cada.
        public let rules: [String]
    }

    public var fileName: String { id + ".ts" }

    /// "Checkpoint 3" in the TCP part, "HTTP 3" in the HTTP part.
    public var badge: String { (part == .tcp ? "Checkpoint " : "HTTP ") + String(number) }
}

public struct CheckpointBook: Sendable {
    public let checkpoints: [Checkpoint]

    public func checkpoint(id: String) -> Checkpoint? { checkpoints.first { $0.id == id } }

    public func next(after id: String) -> Checkpoint? {
        guard let i = checkpoints.firstIndex(where: { $0.id == id }), i + 1 < checkpoints.count else { return nil }
        return checkpoints[i + 1]
    }

    public func previous(before id: String) -> Checkpoint? {
        guard let i = checkpoints.firstIndex(where: { $0.id == id }), i > 0 else { return nil }
        return checkpoints[i - 1]
    }

    public static func load(from resources: URL, sources: StackSources, part: Part = .tcp, language: AppLanguage = .en) throws -> CheckpointBook {
        let folder = checkpointsFolder(in: resources, part: part, language: language)
        let reference = part.reference(in: sources)
        let checkpoints = try ids(in: folder).map { id in
            let dir = folder.appendingPathComponent(id)
            let meta = try JSONDecoder().decode(Meta.self, from: Data(contentsOf: dir.appendingPathComponent("checkpoint.json")))
            return Checkpoint(
                id: id,
                part: part,
                number: meta.number,
                title: meta.title,
                concept: meta.concept,
                role: meta.role,
                chapter: meta.chapter,
                pieces: meta.pieces,
                summary: meta.summary,
                hints: meta.hints,
                reading: meta.reading,
                view: meta.view ?? .steps,
                starter: try String(contentsOf: dir.appendingPathComponent("starter.ts"), encoding: .utf8),
                tests: try String(contentsOf: dir.appendingPathComponent("tests.ts"), encoding: .utf8),
                solution: try section(of: reference, checkpoint: meta.number, language: language)
            )
        }
        return CheckpointBook(checkpoints: checkpoints.sorted { $0.number < $1.number })
    }

    /// Os checkpoints de uma parte na ordem, só com o id e o título: lê o `checkpoint.json` de
    /// cada um e nada mais, sem as fontes da pilha nem o sucrase.
    public static func items(from resources: URL, part: Part = .tcp, language: AppLanguage = .en) throws -> [CourseItem] {
        let folder = checkpointsFolder(in: resources, part: part, language: language)
        let headings = try ids(in: folder).map { id in
            let heading = try JSONDecoder().decode(Heading.self, from: Data(contentsOf: folder.appendingPathComponent(id).appendingPathComponent("checkpoint.json")))
            return (number: heading.number, item: CourseItem(id: id, title: heading.title))
        }
        return headings.sorted { $0.number < $1.number }.map(\.item)
    }

    /// O que a busca global procura num checkpoint: o título, o conceito, o enunciado e a leitura
    /// do painel. As dicas, os testes e a peça de referência ficam fora.
    public static func searchDocuments(from resources: URL, part: Part = .tcp, language: AppLanguage = .en) throws -> [SearchDocument] {
        let folder = checkpointsFolder(in: resources, part: part, language: language)
        let briefs = try ids(in: folder).map { id in
            (id, try JSONDecoder().decode(Brief.self, from: Data(contentsOf: folder.appendingPathComponent(id).appendingPathComponent("checkpoint.json"))))
        }
        return briefs.sorted { $0.1.number < $1.1.number }.map { id, brief in
            let text = [brief.concept, brief.summary, brief.reading?.title, brief.reading?.text].compactMap { $0 }.joined(separator: "\n\n")
            return SearchDocument(kind: .checkpoint, title: brief.title, place: nil, text: SearchText.plain(text),
                                  target: SearchTarget(route: "checkpoint:" + id))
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

    private static func checkpointsFolder(in resources: URL, part: Part, language: AppLanguage) -> URL {
        part.directory(in: resources.appendingPathComponent(language.rawValue)).appendingPathComponent("checkpoints")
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
        let view: Checkpoint.DetailView?
    }
}
