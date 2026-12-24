import Foundation
import LearnCore

/// O guia da biblioteca do playground (Scanner, TokenStream, ParseError). As tabelas vêm de
/// library.json, extraído por tools/parsers/extract-playground.mjs; o texto da página em volta
/// delas, de library-page.json, mantido à mão nos dois idiomas.
public struct ScannerLibrary: Sendable {
    public struct Pick: Decodable, Sendable {
        public let grammar: String
        public let situation: String
        public let code: String
    }

    public struct Mistake: Decodable, Sendable {
        public let title: String
        public let code: String
        public let why: String
        public let fix: String
    }

    public struct Method: Decodable, Sendable {
        /// "Scanner.check", a mesma chave do índice do código-fonte.
        public let key: String
        public let signature: String
        /// olha, consome, consome se casar, consome ou lança, lança, cria.
        public let kind: String
        public let what: String
        public let returns: String
        public let use: String
        public let example: String
        public let care: String
    }

    public struct Counterpart: Decodable, Sendable {
        public let scanner: String
        public let scannerReturns: String
        public let tokenStream: String
        public let difference: String
    }

    private struct Tables: Decodable {
        let pick: [Pick]
        let mistakes: [Mistake]
        let methods: [Method]
        let tokenStream: [Counterpart]
    }

    public let pick: [Pick]
    public let mistakes: [Mistake]
    public let methods: [Method]
    public let tokenStream: [Counterpart]
    public let page: LibraryPage

    public static func load(from resources: URL) throws -> ScannerLibrary {
        let decoder = JSONDecoder()
        let tables = try decoder.decode(Tables.self, from: Data(contentsOf: resources.appendingPathComponent("library.json")))
        let page = try decoder.decode(LibraryPage.self, from: Data(contentsOf: resources.appendingPathComponent("library-page.json")))
        return ScannerLibrary(pick: tables.pick, mistakes: tables.mistakes, methods: tables.methods, tokenStream: tables.tokenStream, page: page)
    }
}

/// O texto da página da Biblioteca: títulos das seções, parágrafos, a tabela de resumo e as
/// notas sobre o editor. Tudo em HTML curto, como o resto do guia.
public struct LibraryPage: Decodable, Sendable {
    /// As seções na ordem da página; o valor bruto é a âncora de `-anchor` e do índice.
    public enum Section: String, CaseIterable, Identifiable, Sendable, Decodable, CodingKeyRepresentable {
        case ebnf, summary, pick, lab, mistakes, scanner, tokenStream, editor
        public var id: String { rawValue }
    }

    public struct Table: Decodable, Sendable {
        public let head: [String]
        public let rows: [[String]]
    }

    /// Um título por seção; faltar um é erro de leitura, e não uma seção sem título.
    public struct Titles: Decodable, Sendable {
        private let byID: [Section: String]

        public init(from decoder: Decoder) throws {
            byID = try decoder.singleValueContainer().decode([Section: String].self)
            if let missing = Section.allCases.first(where: { byID[$0] == nil }) {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "no title for section \(missing.rawValue)"))
            }
        }

        public subscript(section: Section) -> String { byID[section] ?? section.rawValue }
    }

    public struct Note: Decodable, Sendable {
        public let title: String
        public let text: String
    }

    public let intro: String
    public let titles: Titles
    public let ebnf: String
    public let ebnfNote: String
    public let summary: String
    public let summaryTable: Table
    public let pick: String
    public let lab: String
    public let tokenStream: String
    public let tokenStreamHead: [String]
    public let tokenStreamExample: String
    public let parseError: String
    public let editorNotes: [Note]
}

/// Índice do scanner.ts: cada classe, método, tipo e função auxiliar com as linhas que ocupa,
/// comentário de documentação incluído. É o que o botão "ver código" mostra.
public struct LibrarySource: Sendable {
    public struct Item: Sendable, Identifiable {
        public let key: String
        public let label: String
        public let group: String
        /// Linhas, contadas de 1, do comentário até a chave que fecha.
        public let lines: ClosedRange<Int>
        public let isHeader: Bool
        public var id: String { key }
    }

    public let text: String
    public let items: [Item]

    public init(text: String, language: AppLanguage) {
        self.text = text
        let typesGroup = language.t("Types", "Tipos")
        let helpersGroup = language.t("Helpers", "Auxiliares")
        let lines = text.components(separatedBy: "\n")
        func docStart(_ k: Int) -> Int {
            var j = k - 1
            while j >= 0, lines[j].range(of: #"^\s*(/\*\*|\*)"#, options: .regularExpression) != nil { j -= 1 }
            return j + 2
        }
        func blockEnd(_ k: Int, indent: String) -> Int {
            (k..<lines.count).first { lines[$0] == indent + "}" }.map { $0 + 1 } ?? k + 1
        }
        func name(_ line: String, _ pattern: String) -> String? {
            guard let r = line.range(of: pattern, options: .regularExpression) else { return nil }
            return String(line[r].split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "#" || $0 == "_") }).last ?? "")
        }

        var items: [Item] = []
        var owner: String?
        for (k, line) in lines.enumerated() {
            if let cls = name(line, #"^class\s+\w+"#) {
                owner = cls
                items.append(Item(key: cls, label: cls, group: cls, lines: docStart(k)...blockEnd(k, indent: ""), isHeader: true))
            } else if let type = name(line, #"^interface\s+\w+"#) {
                owner = nil
                items.append(Item(key: type, label: type, group: typesGroup, lines: docStart(k)...blockEnd(k, indent: ""), isHeader: false))
            } else if let type = name(line, #"^type\s+\w+"#) {
                owner = nil
                items.append(Item(key: type, label: type, group: typesGroup, lines: docStart(k)...(k + 1), isHeader: false))
            } else if let fn = name(line, #"^function\s+\w+"#) {
                owner = nil
                items.append(Item(key: fn, label: fn + "()", group: helpersGroup, lines: docStart(k)...blockEnd(k, indent: ""), isHeader: false))
            } else if let cls = owner, let method = name(line, #"^ {2}#?\w+(?=\()"#), !method.hasPrefix("__") {
                let label = method == "constructor" ? method : method + "()"
                items.append(Item(key: cls + "." + method, label: label, group: cls, lines: docStart(k)...blockEnd(k, indent: "  "), isHeader: false))
            } else if line.hasPrefix("}") {
                owner = nil
            }
        }
        self.items = items
    }

    public func item(_ key: String) -> Item? { items.first { $0.key == key } }

    /// O trecho de uma chave, ou nil se ela não existe no arquivo.
    public func excerpt(_ key: String) -> String? {
        guard let item = item(key) else { return nil }
        let lines = text.components(separatedBy: "\n")
        return lines[(item.lines.lowerBound - 1)..<min(item.lines.upperBound, lines.count)].joined(separator: "\n")
    }
}

/// O laboratório do cursor: aplica os métodos do Scanner num texto e registra o que cada um
/// devolve e se o cursor andou. Mesma lógica do laboratório do playground original.
public struct CursorLab: Sendable {
    public enum Operation: String, CaseIterable, Sendable {
        case peek, check, match, expect, next, skipWs, expectEnd

        public var needsPattern: Bool { [.check, .match, .expect].contains(self) }
    }

    public enum Highlight: Sendable, Equatable { case look, eat }

    /// Um erro que o Scanner lançaria. O laboratório guarda o erro e não a frase: o registro
    /// segue o idioma do app, mesmo o que foi escrito antes de uma troca.
    public enum Failure: Error, Equatable {
        case invalidPattern
        case unexpectedEnd
        /// `expect` sem casar; `found` vazio é o fim da entrada.
        case expected(String, found: String, at: Int)
        case expectedEnd(found: String, at: Int)

        public func message(_ language: AppLanguage) -> String {
            func describe(_ c: String) -> String { c.isEmpty ? language.t("end of input", "fim da entrada") : CursorLab.quoted(c) }
            return switch self {
            case .invalidPattern:
                language.t("invalid pattern", "padrão inválido")
            case .unexpectedEnd:
                language.t("ParseError: unexpected end of input", "ParseError: fim inesperado da entrada")
            case .expected(let pattern, let found, let pos):
                language.t(
                    "ParseError at position \(pos): expected \(pattern), got \(describe(found))",
                    "ParseError na posição \(pos): esperava \(pattern), encontrou \(describe(found))"
                )
            case .expectedEnd(let found, let pos):
                language.t(
                    "ParseError at position \(pos): expected end of input, got \(describe(found))",
                    "ParseError na posição \(pos): esperava fim da entrada, encontrou \(describe(found))"
                )
            }
        }
    }

    public struct Entry: Sendable, Equatable, Identifiable {
        public let id: Int
        public let call: String
        /// O valor devolvido, escrito como no JavaScript (`"-"`, `null`), ou o erro; nil no método
        /// que não devolve nada.
        let outcome: Result<String?, Failure>
        public let from: Int
        public let to: Int

        public var isError: Bool {
            if case .failure = outcome { true } else { false }
        }

        public func result(_ language: AppLanguage) -> String {
            switch outcome {
            case .success(let value): value ?? language.t("nothing", "nada")
            case .failure(let failure): failure.message(language)
            }
        }
    }

    public var source: String { didSet { reset() } }
    public private(set) var pos = 0
    /// Faixa em caracteres que o último check/match/expect casou.
    public private(set) var highlight: (range: Range<Int>, kind: Highlight)?
    public private(set) var log: [Entry] = []
    private var nextID = 0

    public init(source: String = "-42, x") {
        self.source = source
    }

    public mutating func reset() {
        pos = 0
        highlight = nil
        log = []
    }

    public mutating func run(_ op: Operation, pattern text: String) {
        let chars = Array(source)
        let before = pos
        let pattern = Pattern(text)
        if op.needsPattern, pattern == nil || text.isEmpty {
            record("s.\(op.rawValue)(…)", .failure(.invalidPattern), from: before)
            return
        }
        let call = "s.\(op.rawValue)(\(op.needsPattern ? pattern!.display : ""))"
        let current = pos < chars.count ? String(chars[pos]) : ""
        var outcome = Result<String?, Failure>.success(nil)
        var mark: (Range<Int>, Highlight)?

        switch op {
        case .peek:
            outcome = .success(Self.quoted(current))
        case .next:
            if pos >= chars.count {
                outcome = .failure(.unexpectedEnd)
            } else {
                outcome = .success(Self.quoted(current))
                pos += 1
            }
        case .check, .match, .expect:
            let found = pattern!.match(in: chars, at: pos)
            if let found {
                outcome = .success(Self.quoted(found))
                let range = pos..<(pos + found.count)
                if op == .check {
                    if !found.isEmpty { mark = (range, .look) }
                } else {
                    mark = (range, .eat)
                    pos += found.count
                }
            } else if op == .expect {
                outcome = .failure(.expected(pattern!.display, found: current, at: pos))
            } else {
                outcome = .success("null")
            }
        case .skipWs:
            while pos < chars.count, " \t\n\r".contains(chars[pos]) { pos += 1 }
        case .expectEnd:
            if pos < chars.count {
                outcome = .failure(.expectedEnd(found: current, at: pos))
            }
        }
        if case .failure = outcome {
            highlight = nil
        } else {
            highlight = mark.map { (range: $0.0, kind: $0.1) }
        }
        record(call, outcome, from: before)
    }

    private mutating func record(_ call: String, _ outcome: Result<String?, Failure>, from: Int) {
        log.insert(Entry(id: nextID, call: call, outcome: outcome, from: from, to: pos), at: 0)
        nextID += 1
        if log.count > 8 { log.removeLast(log.count - 8) }
    }

    static func quoted(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    /// Um texto literal ou um /RegExp/flags, como o campo Padrão do laboratório aceita.
    struct Pattern {
        let literal: String?
        let regex: NSRegularExpression?
        let display: String

        init?(_ text: String) {
            if let m = text.wholeMatch(of: /\/(.+)\/([a-z]*)/) {
                var options: NSRegularExpression.Options = []
                if m.2.contains("i") { options.insert(.caseInsensitive) }
                if m.2.contains("s") { options.insert(.dotMatchesLineSeparators) }
                if m.2.contains("m") { options.insert(.anchorsMatchLines) }
                guard let re = try? NSRegularExpression(pattern: String(m.1), options: options) else { return nil }
                literal = nil
                regex = re
                display = text
            } else {
                literal = text
                regex = nil
                display = "\"" + text + "\""
            }
        }

        /// O que casa começando exatamente em `pos`, como uma RegExp grudenta (flag y).
        func match(in chars: [Character], at pos: Int) -> String? {
            let rest = String(chars[min(pos, chars.count)...])
            if let literal {
                return !literal.isEmpty && rest.hasPrefix(literal) ? literal : nil
            }
            let ns = rest as NSString
            guard let m = regex?.firstMatch(in: rest, options: .anchored, range: NSRange(location: 0, length: ns.length)) else { return nil }
            return ns.substring(with: m.range)
        }
    }
}
