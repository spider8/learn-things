import Foundation
import Testing
import CodeCore
import GoCore
import LearnCore
import ShellCore

/// Os exemplos do Rascunho do Go e do Shell, em `Resources/<curso>/<idioma>/playground`.
@Suite struct PlaygroundSamples {
    struct Sample {
        let title: String
        let code: String
        var input = ""
        var arguments = ""
    }

    struct Playground: Sendable, CustomTestStringConvertible {
        let engine: any CodeLanguage
        let starter: @Sendable (AppLanguage) -> String
        let load: @Sendable (AppLanguage, URL?) -> [Sample]

        var testDescription: String { engine.course.title(.en) }

        func folder(_ language: AppLanguage) -> URL {
            LearnResources.content(engine.course, language).appendingPathComponent("playground")
        }

        /// Os arquivos que o `index.json` lista, na ordem.
        func files(_ language: AppLanguage) throws -> [String] {
            let data = try Data(contentsOf: folder(language).appendingPathComponent("index.json"))
            let entries = try #require(JSONSerialization.jsonObject(with: data) as? [[String: String]])
            return entries.compactMap { $0["file"] }
        }
    }

    static let all = [
        Playground(engine: GoLanguage(), starter: GoPlayground.starter) { language, content in
            GoPlayground.load(language, from: content).map { Sample(title: $0.title, code: $0.code) }
        },
        Playground(engine: ShellLanguage(), starter: ShellPlayground.starter) { language, content in
            ShellPlayground.load(language, from: content).map {
                Sample(title: $0.title, code: $0.code, input: $0.input, arguments: $0.arguments)
            }
        },
    ]

    /// Todo arquivo do índice existe e carrega; os títulos não se repetem, porque o painel os usa
    /// como identidade de cada linha. O primeiro exemplo é o código com que o Rascunho abre.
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

    /// Os mesmos arquivos nos dois idiomas, na mesma ordem, e entrada e argumentos nos mesmos.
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

    /// Sem a pasta, ou com um arquivo a menos, o Rascunho abre do mesmo jeito.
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

    /// Títulos, comentários e textos do código, entrada e argumentos.
    func prose(_ playground: Playground, _ language: AppLanguage) -> [String] {
        playground.load(language, nil).map {
            [$0.title, codeProse($0.code, in: playground.engine), $0.input, $0.arguments].joined(separator: "\n")
        }
    }
}
