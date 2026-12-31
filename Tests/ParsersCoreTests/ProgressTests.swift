import Foundation
import LearnCore
@testable import ParsersCore
import Testing

private func launch(test: String?) -> LaunchOptions {
    var options = LaunchOptions(defaults: UserDefaults(suiteName: NSTemporaryDirectory() + "parsers-progress-\(UUID().uuidString)")!)
    options.test = test
    return options
}

private func fileName(_ language: AppLanguage) -> String {
    ProgressFile<SavedState>.url(for: .parsers, language: language).lastPathComponent
}

/// `-test` runs against a temporary progress folder: whatever the run writes, in either language,
/// the learner's files are never read and stay byte for byte as they were.
@MainActor
@Test func testLaunchLeavesSavedProgressByteIdentical() throws {
    let home = FileManager.default.temporaryDirectory.appendingPathComponent("parsers-home-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: home) }

    var originals: [AppLanguage: Data] = [:]
    for language in AppLanguage.allCases {
        let data = Data("""
        {"lastRoute":"exercise:hora", "exercises":{"hora":{"code":"// \(language.rawValue)","solved":true,"passed":4,"total":4,"hintsShown":1,"sawSolution":false}}}

        """.utf8)
        try data.write(to: home.appendingPathComponent(fileName(language)))
        originals[language] = data
    }

    let learner = ProgressStore(language: .pt, launch: launch(test: nil), directory: home)
    #expect(learner.state.lastRoute == "exercise:hora", "without -test the store reads the learner's file")

    let store = ProgressStore(language: .pt, launch: launch(test: "solution"), directory: home)
    defer { try? FileManager.default.removeItem(at: store.fileURL.deletingLastPathComponent()) }
    #expect(store.state.lastRoute == nil)
    #expect(store.fileURL.deletingLastPathComponent().standardizedFileURL != home.standardizedFileURL)

    store.visit("exercise:json", recent: true)
    store.update("json") { $0.code = "function parse() {}"; $0.solved = true }
    store.grammar = "a = \"x\" ;"
    store.setRead("introducao", true)
    store.autoRun = false
    store.switchLanguage(to: .en)
    store.update("hora") { $0.hintsShown = 2 }
    store.visit("grammar", recent: true)
    store.resetAll()
    store.update("binario") { $0.tryInput = "101" }
    store.flush()

    #expect(FileManager.default.fileExists(atPath: store.fileURL.path), "the run wrote its own file")
    for language in AppLanguage.allCases {
        let now = try Data(contentsOf: home.appendingPathComponent(fileName(language)))
        #expect(now == originals[language], "\(language.rawValue) progress changed under -test")
    }
    let files = try FileManager.default.contentsOfDirectory(atPath: home.path).sorted()
    #expect(files == AppLanguage.allCases.map(fileName).sorted())
}

/// Without `-test`, the store keeps writing where it always did.
@MainActor
@Test func normalLaunchWritesToTheLearnersFile() throws {
    let home = FileManager.default.temporaryDirectory.appendingPathComponent("parsers-home-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: home) }

    let store = ProgressStore(language: .en, launch: launch(test: nil), directory: home)
    #expect(store.fileURL == home.appendingPathComponent(fileName(.en)))
    store.visit("exercise:json", recent: true)
    store.flush()

    let saved = try JSONDecoder().decode(SavedState.self, from: Data(contentsOf: home.appendingPathComponent(fileName(.en))))
    #expect(saved.lastRoute == "exercise:json")
    #expect(saved.recent.map(\.route) == ["exercise:json"])
}

/// Unmarking applies to both languages and still applies when the app reopens.
@MainActor
@Test func aChapterCanBeMarkedAsUnread() throws {
    let home = FileManager.default.temporaryDirectory.appendingPathComponent("parsers-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: home) }
    let store = ProgressStore(language: .pt, launch: LaunchOptions(defaults: UserDefaults()), directory: home)
    store.setRead("pratt", true)
    store.setRead("lexico", true)
    store.switchLanguage(to: .en)
    #expect(store.state.visitedChapters == ["pratt", "lexico"])
    store.setRead("pratt", false)
    store.flush()
    for language in AppLanguage.allCases {
        let reopened = ProgressStore(language: language, launch: LaunchOptions(defaults: UserDefaults()), directory: home)
        #expect(reopened.state.visitedChapters == ["lexico"], "\(language.rawValue)")
    }
}
