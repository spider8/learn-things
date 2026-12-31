import Foundation
import LearnCore

/// The guide to the playground's library (Scanner, TokenStream, ParseError). The tables come from
/// library.json, extracted by tools/parsers/extract-playground.mjs; the page text around them, from
/// library-page.json, maintained by hand in both languages.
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
        /// "Scanner.check", the same key as the source code index.
        public let key: String
        public let signature: String
        /// peeks, consumes, consumes if matched, consumes or throws, throws, creates.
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

/// The text of the Library page: section titles, paragraphs, the summary table and the notes about
/// the editor. All in short HTML, like the rest of the guide.
public struct LibraryPage: Decodable, Sendable {
    /// The sections in page order; the raw value is the anchor for `-anchor` and for the index.
    public enum Section: String, CaseIterable, Identifiable, Sendable, Decodable, CodingKeyRepresentable {
        case ebnf, summary, pick, lab, mistakes, scanner, tokenStream, editor
        public var id: String { rawValue }
    }

    public struct Table: Decodable, Sendable {
        public let head: [String]
        public let rows: [[String]]
    }

    /// One title per section; a missing one is a read error, not a section without a title.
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

/// Index of scanner.ts: each class, method, type and helper function with the lines it occupies,
/// documentation comment included. It is what the "view code" button shows.
public struct LibrarySource: Sendable {
    public struct Item: Sendable, Identifiable {
        public let key: String
        public let label: String
        public let group: String
        /// Lines, counted from 1, from the comment to the closing brace.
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

    /// A key's snippet, or nil if it doesn't exist in the file.
    public func excerpt(_ key: String) -> String? {
        guard let item = item(key) else { return nil }
        let lines = text.components(separatedBy: "\n")
        return lines[(item.lines.lowerBound - 1)..<min(item.lines.upperBound, lines.count)].joined(separator: "\n")
    }
}

/// The cursor lab: applies the Scanner methods to a text and records what each one returns and
/// whether the cursor moved. Same logic as the original playground's lab.
public struct CursorLab: Sendable {
    public enum Operation: String, CaseIterable, Sendable {
        case peek, check, match, expect, next, skipWs, expectEnd

        public var needsPattern: Bool { [.check, .match, .expect].contains(self) }
    }

    public enum Highlight: Sendable, Equatable { case look, eat }

    /// An error the Scanner would throw. The lab stores the error, not the sentence: the log
    /// follows the app's language, even what was written before a switch.
    public enum Failure: Error, Equatable {
        case invalidPattern
        case unexpectedEnd
        /// `expect` without a match; an empty `found` is the end of input.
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
        /// The returned value, written as in JavaScript (`"-"`, `null`), or the error; nil for a
        /// method that returns nothing.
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
    /// Range in characters that the last check/match/expect matched.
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

    /// A literal text or a /RegExp/flags, as the lab's Pattern field accepts.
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

        /// What matches starting exactly at `pos`, like a sticky RegExp (y flag).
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
