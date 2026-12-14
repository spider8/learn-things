import Foundation
import Testing
import LearnCore
@testable import GoCore
@testable import RustCore
@testable import ShellCore

/// O texto dos glossários de erros fica em `Resources/<curso>/<idioma>/glossary.json`. Os trechos
/// que escolhem a explicação de uma mensagem do Go e do bash, e a ordem deles, ficam no Swift; o
/// Rust procura pelo código do erro, que é o id da explicação no arquivo.
@Suite struct GlossaryFiles {
    struct Glossary: Sendable, CustomTestStringConvertible {
        let course: CourseID
        let file: @Sendable (AppLanguage) -> URL
        /// Os ids que o Swift casa, na ordem. Nil no Rust, que não tem lista no Swift.
        let known: [String]?
        let loaded: @Sendable (AppLanguage) -> Int
        let loadedFrom: @Sendable (URL) -> Int

        var testDescription: String { course.title(.en) }
    }

    static let all: [Glossary] = [
        Glossary(course: .rust, file: { RustCore.ErrorGlossary.file($0) }, known: nil,
                 loaded: { RustCore.ErrorGlossary.all(in: $0).count },
                 loadedFrom: { RustCore.ErrorGlossary.load(from: $0).count }),
        Glossary(course: .go, file: { GoCore.ErrorGlossary.file($0) }, known: GoCore.ErrorGlossary.patterns.map(\.key),
                 loaded: { GoCore.ErrorGlossary.all(in: $0).count },
                 loadedFrom: { GoCore.ErrorGlossary.load(from: $0).count }),
        Glossary(course: .shell, file: { ShellCore.ErrorGlossary.file($0) }, known: ShellCore.ErrorGlossary.patterns.map(\.key),
                 loaded: { ShellCore.ErrorGlossary.all(in: $0).count },
                 loadedFrom: { ShellCore.ErrorGlossary.load(from: $0).count }),
    ]

    struct Item: Decodable {
        let id: String
        let title: String
        let text: String
    }

    static func items(_ glossary: Glossary, _ language: AppLanguage) throws -> [Item] {
        try JSONDecoder().decode([Item].self, from: Data(contentsOf: glossary.file(language)))
    }

    @Test(arguments: all)
    func bothLanguagesHaveTheSameIds(_ glossary: Glossary) throws {
        let pt = try Self.items(glossary, .pt).map(\.id)
        #expect(!pt.isEmpty)
        #expect(try Self.items(glossary, .en).map(\.id) == pt)
        #expect(Set(pt).count == pt.count, "id repetido")
        if let known = glossary.known {
            #expect(pt == known)
        } else {
            #expect(pt.allSatisfy { $0.wholeMatch(of: /E\d{4}/) != nil })
        }
    }

    @Test(arguments: all)
    func everyExplanationLoads(_ glossary: Glossary) throws {
        for language in AppLanguage.allCases {
            let items = try Self.items(glossary, language)
            #expect(glossary.loaded(language) == items.count)
            #expect(items.allSatisfy { !$0.title.isEmpty && !$0.text.isEmpty })
        }
    }

    @Test(arguments: all)
    func missingFileLeavesNoExplanation(_ glossary: Glossary) {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("glossary.json")
        #expect(glossary.loadedFrom(missing) == 0)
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
