import Foundation
import Testing
import CodeCore
import GoCore
import LearnCore
import ShellCore

/// The Go and Shell Playground samples, in `Resources/<curso>/<idioma>/playground`.
@Suite struct PlaygroundSampleFiles {
    struct Playground: Sendable, CustomTestStringConvertible {
        let engine: any CodeLanguage
        var course: CourseID { engine.course }

        var testDescription: String { course.title(.en) }

        func folder(_ language: AppLanguage) -> URL {
            LearnResources.content(course, language).appendingPathComponent("playground")
        }

        func load(_ language: AppLanguage, _ content: URL?) -> [PlaygroundSample] {
            PlaygroundSamples.load(course, language, from: content)
        }

        func starter(_ language: AppLanguage) -> String { PlaygroundSamples(course).starter(language) }

        /// The files `index.json` lists, in order.
        func files(_ language: AppLanguage) throws -> [String] {
            let data = try Data(contentsOf: folder(language).appendingPathComponent("index.json"))
            let entries = try #require(JSONSerialization.jsonObject(with: data) as? [[String: String]])
            return entries.compactMap { $0["file"] }
        }
    }

    static let all = [Playground(engine: GoLanguage()), Playground(engine: ShellLanguage())]

    /// Every file in the index exists and loads; titles don't repeat, because the panel uses them
    /// as each row's identity. The first sample is the code the Playground opens with.
    @Test(arguments: all)
    func everyListedFileLoads(_ playground: Playground) throws {
        for language in AppLanguage.allCases {
            let samples = playground.load(language, nil)
            #expect(!samples.isEmpty, "\(language)")
            #expect(samples.count == (try playground.files(language)).count, "\(language): arquivo do índice que não carrega")
            #expect(Set(samples.map(\.title)).count == samples.count, "\(language): títulos repetidos")
            #expect(playground.starter(language) == samples.first?.code, "\(language): código inicial")
            for sample in samples {
                #expect(!sample.title.isEmpty && !sample.code.isEmpty, "\(language): \(sample.title)")
            }
        }
    }

    /// The same files in both languages, in the same order, with input and arguments on the same ones.
    @Test(arguments: all)
    func bothLanguagesHaveTheSameSamples(_ playground: Playground) throws {
        #expect(try playground.files(.pt) == playground.files(.en))
        let (pt, en) = (playground.load(.pt, nil), playground.load(.en, nil))
        #expect(pt.map(\.input.isEmpty) == en.map(\.input.isEmpty), "entrada")
        #expect(pt.map(\.arguments.isEmpty) == en.map(\.arguments.isEmpty), "argumentos")
    }

    @Test(arguments: all)
    func englishHasNoPortuguese(_ playground: Playground) {
        let found = prose(playground, .en).flatMap { Leftovers.words($0).filter(Leftovers.portuguese.contains) }
        #expect(found.isEmpty, "\(found)")
    }

    @Test(arguments: all)
    func portugueseHasNoEnglish(_ playground: Playground) {
        let found = prose(playground, .pt).flatMap { Leftovers.words(Leftovers.withoutQuotes($0)).filter(Leftovers.english.contains) }
        #expect(found.isEmpty, "\(found)")
    }

    /// Without the folder, or with a file missing, the Playground still opens.
    @Test(arguments: all)
    func missingFilesLeaveSamplesOut(_ playground: Playground) throws {
        let content = FileManager.default.temporaryDirectory.appendingPathComponent("playground-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: content) }
        #expect(playground.load(.en, content).isEmpty)

        let folder = content.appendingPathComponent("playground")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: playground.folder(.en).appendingPathComponent("index.json"),
                                         to: folder.appendingPathComponent("index.json"))
        let first = try #require(try playground.files(.en).first)
        try FileManager.default.copyItem(at: playground.folder(.en).appendingPathComponent(first),
                                         to: folder.appendingPathComponent(first))
        #expect(playground.load(.en, content).map(\.code) == [playground.load(.en, nil)[0].code])
    }

    /// Titles, comments and strings in the code, input and arguments.
    func prose(_ playground: Playground, _ language: AppLanguage) -> [String] {
        playground.load(language, nil).map {
            [$0.title, codeProse($0.code, in: playground.engine), $0.input, $0.arguments].joined(separator: "\n")
        }
    }
}
