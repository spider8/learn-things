import Foundation
import Testing
import CodeCore
import LearnCore

/// A programming course in both languages, and what is specific to it in the content tests. Each
/// parity, leftover and content check exists once in this target and runs for Rust, Go and Shell;
/// what differs between courses is data, declared in `Rust.swift`, `Go.swift` and `Shell.swift`.
struct CodeCourse: Sendable, CustomTestStringConvertible {
    let engine: any CodeLanguage
    let pt: Course
    let en: Course

    /// The short title of `.fix`, in English and Portuguese.
    let fixLabel: (en: String, pt: String)
    /// The ids of the glossary explanations, in order.
    let glossary: @Sendable (AppLanguage) -> [String]
    /// The error code a text cites (`E0382`), when the course cites errors by code. A code is the
    /// same in both languages; a cited message (`erro:declared and not used: x`) names types and
    /// values from the example, which change with the language.
    let errorCode: (@Sendable (String) -> String?)?
    /// The title a test gets when it has none of its own, derived from the function name. Nil when
    /// a chosen title may be equal to it: in Go, `// Numbers` over `TestNumbers`.
    let untitled: (@Sendable (String) -> String)?
    /// The English name of the learner's file, without the extension, as a `Regex` pattern.
    let englishStem: String
    /// Suffixes the file name can't have (in Go, the platform ones).
    let forbiddenStemSuffixes: [String]
    /// How the starter code of every exercise begins; empty when it doesn't matter.
    let starterPrefixes: [String]
    /// The chapters have memory diagrams.
    let hasMemoryDiagrams: Bool
    /// Proper names that contain leftover words (`Command Line Tools`), removed from the text
    /// before the search.
    let properNames: [String]
    /// Text the learner reads outside the chapters and exercises (the experiments in the Rust Playground).
    let extraProse: @Sendable (AppLanguage) -> [(String, String)]

    init(_ engine: some CodeLanguage, fixLabel: (en: String, pt: String), glossary: @escaping @Sendable (AppLanguage) -> [String],
         errorCode: (@Sendable (String) -> String?)? = nil, untitled: (@Sendable (String) -> String)? = nil,
         englishStem: String, forbiddenStemSuffixes: [String] = [],
         starterPrefixes: [String] = [], hasMemoryDiagrams: Bool = false, properNames: [String] = [],
         extraProse: @escaping @Sendable (AppLanguage) -> [(String, String)] = { _ in [] }) {
        self.engine = engine
        pt = try! engine.loadCourse(.pt)
        en = try! engine.loadCourse(.en)
        self.fixLabel = fixLabel
        self.glossary = glossary
        self.errorCode = errorCode
        self.untitled = untitled
        self.englishStem = englishStem
        self.forbiddenStemSuffixes = forbiddenStemSuffixes
        self.starterPrefixes = starterPrefixes
        self.hasMemoryDiagrams = hasMemoryDiagrams
        self.properNames = properNames
        self.extraProse = extraProse
    }

    static let all: [CodeCourse] = [.rust, .go, .shell]

    var testDescription: String { engine.course.title(.en) }

    subscript(language: AppLanguage) -> Course { language == .pt ? pt : en }

    var exercises: [Exercise] { pt.exercises + en.exercises }
    /// Exercises with a file to write and tests to pass; prediction ones are left out.
    var graded: [Exercise] { exercises.filter { $0.kind != .predict } }
    var predictions: [Exercise] { exercises.filter { $0.kind == .predict } }
}

extension Exercise {
    /// `en/forno`: the same id exists in both languages.
    var tag: String { language.rawValue + "/" + id }
}

/// A chapter's `## ` headings, outside code blocks.
func headings(_ text: String) -> [Substring] {
    var inCode = false
    return text.split(separator: "\n").filter { line in
        if line.hasPrefix("```") { inCode.toggle() }
        return !inCode && line.hasPrefix("## ")
    }
}

/// Comments and quoted strings in a piece of code.
func codeProse(_ code: String, in engine: any CodeLanguage) -> String {
    let ns = code as NSString
    return engine.highlight(code).filter { $0.kind == .comment || $0.kind == .string }
        .map { ns.substring(with: $0.range) }.joined(separator: "\n")
}
