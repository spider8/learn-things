import Foundation

/// Up to version 0.7.0 the courses' code had Portuguese names. What the learner wrote with them
/// (`agrupar`, `pedidos`) would stop passing the tests, which now call `group` and read `orders`:
/// when opening progress from that time, the app renames the names in the saved code, once.
///
/// `Resources/<curso>/renames.json` has, for each exercise, the old name and the new one; in SQL
/// the empty entry applies to any query. A name the learner already uses for something else stays
/// as is, except with `!`, and `nome:` is only an object key. Comments and texts don't change.
public struct CodeRenames: Sendable {
    private let names: [String: [String: String]]
    private let grammar: Grammar

    /// `nil` for a course whose code didn't change.
    public init?(for course: CourseID) {
        guard let grammar = Grammar(course),
              let data = try? Data(contentsOf: LearnResources.directory(for: course).appendingPathComponent("renames.json")),
              let names = try? JSONDecoder().decode([String: [String: String]].self, from: data) else { return nil }
        self.init(names: names, grammar: grammar)
    }

    init(names: [String: [String: String]], grammar: Grammar) {
        (self.names, self.grammar) = (names, grammar)
    }

    /// `item` is the id of the exercise or example; empty for code that belongs to none.
    public func rename(_ code: String, in item: String = "") -> String {
        let all = (names[""] ?? [:]).merging(names[item] ?? [:]) { $1 }
        guard !all.isEmpty else { return code }
        let text = code as NSString
        let tokens = grammar.tokens.matches(in: code, range: NSRange(location: 0, length: text.length))
        let used = Set(tokens.compactMap { $0.range(at: 2).location == NSNotFound ? nil : grammar.key(text.substring(with: $0.range)) })
        let map = all.compactMapValues { new in
            if new.hasPrefix("!") { return String(new.dropFirst()) }
            return used.contains(new) && all[new] == nil ? nil : new
        }

        func word(_ name: String) -> String {
            guard let new = map[grammar.key(name)] else { return name }
            return grammar.ignoresCase && name.count > 1 && name == name.uppercased() ? new.uppercased() : new
        }
        var out = "", end = 0
        for token in tokens {
            out += text.substring(with: NSRange(location: end, length: token.range.location - end))
            end = token.range.upperBound
            let found = text.substring(with: token.range)
            if token.range(at: 2).location != NSNotFound {
                let isKey = end < text.length && text.character(at: end) == 0x3A
                out += isKey ? map[found + ":"] ?? word(found) : word(found)
            } else if token.range(at: 1).location != NSNotFound {
                out += map[found] ?? interpolated(found, word)
            } else {
                out += found
            }
        }
        return out + text.substring(from: end)
    }

    /// Inside a string there is only code in what it interpolates: `{nome}` in Rust, `${nome}` in TypeScript.
    private func interpolated(_ literal: String, _ word: (String) -> String) -> String {
        guard let holes = grammar.holes else { return literal }
        let text = NSMutableString(string: literal)
        for hole in holes.matches(in: literal, range: NSRange(location: 0, length: text.length)).reversed() {
            let inside = text.substring(with: hole.range(at: 1))
            text.replaceCharacters(in: hole.range(at: 1), with: inside.replacing(/[\p{L}_]\w*/) { word(String($0.output)) })
        }
        return text as String
    }

    /// What is a name, string and comment in each language: group 1 is a string, and 2, a name.
    struct Grammar: Sendable {
        let tokens: NSRegularExpression
        var holes: NSRegularExpression?
        var ignoresCase = false

        func key(_ name: String) -> String { ignoresCase ? name.lowercased() : name }

        init?(_ course: CourseID) {
            let name = #"([\p{L}_]\w*)"#, slashes = #"//[^\n]*|/\*[\s\S]*?\*/"#
            func regex(_ pattern: String) -> NSRegularExpression { try! NSRegularExpression(pattern: pattern) }
            switch course {
            case .rust:
                tokens = regex(slashes + ##"|(r#*"[\s\S]*?"#*|b?"(?:\\[\s\S]|[^"\\])*"|'(?:\\.|[^'\\\n])')|"## + name)
                holes = regex(#"(?<!\{)\{([\p{L}_]\w*)"#)
            case .go:
                tokens = regex(slashes + #"|(`[^`]*`|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])+')|"# + name)
            case .parsers:
                tokens = regex(slashes + #"|(`(?:\\[\s\S]|[^`\\])*`|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')|"# + name)
                holes = regex(#"\$\{([^}]*)\}"#)
            case .sql:
                tokens = regex(#"--[^\n]*|/\*[\s\S]*?\*/|('(?:''|[^'])*'|"(?:""|[^"])*")|"# + name)
                ignoresCase = true
            case .shell:
                // A file name is a name, wherever it appears.
                tokens = regex(#"(?<![^\s;])#[^\n]*|(\x00)|([\w.][\w.-]*)"#)
            default:
                return nil
            }
        }
    }
}

/// The progress of a course whose code had Portuguese names.
public protocol RenamableProgress {
    /// `false` in a file from before the rename.
    var hasEnglishNames: Bool { get set }
    /// Passes each saved piece of code, with its item's id, through `rename`.
    mutating func renameCode(_ rename: (_ code: String, _ item: String) -> String)
}
