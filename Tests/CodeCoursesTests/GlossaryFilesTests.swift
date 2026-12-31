import Foundation
import Testing
import CodeCore
import LearnCore
@testable import GoCore
@testable import RustCore
@testable import ShellCore

/// The text of the error glossaries lives in `Resources/<curso>/<idioma>/glossary.json`. The
/// snippets that pick the explanation for a Go or bash message, and their order, stay in Swift;
/// Rust looks up the error code first, which is the explanation's id in the file.
@Suite struct GlossaryFiles {
    struct Glossary: Sendable, CustomTestStringConvertible {
        let course: CourseID
        /// The ids Swift matches, in order. In the Rust file they come after the error codes.
        let known: [String]
        let loaded: @Sendable (AppLanguage) -> Int

        var testDescription: String { course.title(.en) }
        func file(_ language: AppLanguage) -> URL { GlossaryEntry.file(course, language) }
    }

    static let all: [Glossary] = [
        Glossary(course: .rust, known: RustCore.ErrorGlossary.patterns.map(\.key), loaded: { RustCore.ErrorGlossary.all(in: $0).count }),
        Glossary(course: .go, known: GoCore.ErrorGlossary.patterns.map(\.key), loaded: { GoCore.ErrorGlossary.all(in: $0).count }),
        Glossary(course: .shell, known: ShellCore.ErrorGlossary.patterns.map(\.key), loaded: { ShellCore.ErrorGlossary.all(in: $0).count }),
    ]

    /// Read again here, so the test fails loudly where the app would just leave the error unexplained.
    static func items(_ glossary: Glossary, _ language: AppLanguage) throws -> [GlossaryEntry] {
        try JSONDecoder().decode([GlossaryEntry].self, from: Data(contentsOf: glossary.file(language)))
    }

    @Test(arguments: all)
    func bothLanguagesHaveTheSameIds(_ glossary: Glossary) throws {
        let pt = try Self.items(glossary, .pt).map(\.id)
        #expect(!pt.isEmpty)
        #expect(try Self.items(glossary, .en).map(\.id) == pt)
        #expect(Set(pt).count == pt.count, "id repetido")
        let codes = glossary.course == .rust ? pt.prefix { $0.wholeMatch(of: /E\d{4}/) != nil } : []
        #expect(Array(pt.dropFirst(codes.count)) == glossary.known)
    }

    @Test(arguments: all)
    func everyExplanationLoads(_ glossary: Glossary) throws {
        for language in AppLanguage.allCases {
            let items = try Self.items(glossary, language)
            #expect(glossary.loaded(language) == items.count)
            #expect(items.allSatisfy { !$0.title.isEmpty && !$0.text.isEmpty })
        }
    }

    @Test func missingFileLeavesNoExplanation() {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("glossary.json")
        #expect(GlossaryEntry.load(from: missing).isEmpty)
        #expect(MessageGlossary(file: missing, patterns: GoCore.ErrorGlossary.patterns).all.isEmpty)
    }

    /// The order of the snippets matters: the first explanation that matches wins, and one error
    /// output gives each explanation only once.
    @Test func messageGlossaryMatchesInOrder() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("glossary-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        try Data(#"[{"id":"geral","title":"G","text":"g"},{"id":"especifica","title":"E","text":"e"},{"id":"sobra","title":"S","text":"s"}]"#.utf8).write(to: file)
        let glossary = MessageGlossary(file: file, patterns: ["especifica": ["cannot use x"], "geral": ["cannot use"], "sem-texto": ["nada"]])
        #expect(glossary.all.map(\.id) == ["especifica", "geral"])
        #expect(glossary.match("error: cannot use x here")?.id == "especifica")
        #expect(glossary.match("error: cannot use y")?.id == "geral")
        #expect(glossary.match("nada") == nil)
        #expect(glossary.matches(inOutput: "cannot use y\ncannot use x\ncannot use z").map(\.id) == ["geral", "especifica"])
    }

    @Test(arguments: all)
    func noLeftoversOfTheOtherLanguage(_ glossary: Glossary) throws {
        var found: [String] = []
        for item in try Self.items(glossary, .en) {
            let words = Leftovers.words(item.title + "\n" + item.text).filter(Leftovers.portuguese.contains)
            if !words.isEmpty { found.append("en/\(item.id): \(words.joined(separator: ", "))") }
        }
        for item in try Self.items(glossary, .pt) {
            let words = Leftovers.words(Leftovers.withoutQuotes(item.title + "\n" + item.text)).filter(Leftovers.english.contains)
            if !words.isEmpty { found.append("pt/\(item.id): \(words.joined(separator: ", "))") }
        }
        #expect(found.isEmpty, "\(found.joined(separator: "\n"))")
    }
}
