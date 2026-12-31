import Foundation
import JavaScriptCore
import Testing
@testable import TCPCore
import PieceCore
import LearnCore

/// The course exists in English and Portuguese: both sides need the same pieces, the same tests and
/// the same chapters, and none may have leftovers in the other's language.

private let resources = StackSources.resourceDirectory
private let sources = try! StackSources.load(from: resources)
private let runner = NetworkRunner(sources: sources)
private let en = try! CheckpointBook.load(from: resources, sources: sources, language: .en)
private let pt = try! CheckpointBook.load(from: resources, sources: sources, language: .pt)
private func pieces(_ part: Part, _ language: AppLanguage) -> [Checkpoint] {
    try! CheckpointBook.load(from: resources, sources: sources, part: part, language: language).checkpoints
}
/// The parts together, in the same order in both languages.
private let allEN = Part.allCases.flatMap { pieces($0, .en) }
private let allPT = Part.allCases.flatMap { pieces($0, .pt) }

/// The screen texts that are neither checkpoint nor chapter.
private let screenFiles = ["challenges.json", "scenarios.json", "screens.json"]

private func chapters(_ language: AppLanguage) throws -> [Reading] {
    try Part.allCases.flatMap { try Reading.loadAll(from: resources, part: $0, language: language) }
}

/// Portuguese accents and words that don't show up in technical English.
private var portuguese: Regex<(Substring, Substring?)> { /[ãõçáéíóúâêôàÃÕÇÁÉÍÓÚÂÊÔ]|\b(não|uma|que|para|dos|das|você|está|são|mas|pelo|pela|quando|então|ainda|depois|antes|isso|esta|este)\b/
    .ignoresCase() }
/// English function words, which don't show up in Portuguese prose.
private var english: Regex<(Substring, Substring)> { /\b(the|and|with|which|when|is|are|of|this|that|you|your)\b/ }

private func prose(_ markdown: String) -> String {
    markdown
        .replacing(/```[\s\S]*?```/, with: "")
        .replacing(/`[^`]*`/, with: "")
        .replacing(/\*[^*\s][^*]*\*/, with: "") // terms in italics, such as *additive increase*
}

private func withoutComments(_ code: String) -> String {
    code.replacing(/\/\*[\s\S]*?\*\//, with: "")
        .replacing(/\/\/[^\n]*/, with: "")
        .split(whereSeparator: \.isWhitespace)
        .joined(separator: " ")
}

private func file(_ language: AppLanguage, _ path: String) throws -> String {
    try String(contentsOf: resources.appendingPathComponent(language.rawValue).appendingPathComponent(path), encoding: .utf8)
}

@Test func detectorsCatchTheOtherLanguage() {
    #expect("mas o ack chega depois".firstMatch(of: portuguese) != nil)
    #expect("the ack arrives later".firstMatch(of: portuguese) == nil)
    #expect("o ack is late".firstMatch(of: english) != nil)
    #expect("o ack chega atrasado".firstMatch(of: english) == nil)
}

@Test func checkpointsMatchAcrossLanguages() throws {
    #expect(allEN.map(\.id) == allPT.map(\.id))
    for (a, b) in zip(allEN, allPT) {
        #expect(a.number == b.number, "\(a.id)")
        #expect(a.pieces == b.pieces, "\(a.id)")
        #expect(a.view == b.view, "\(a.id)")
        #expect(a.hints.count == b.hints.count, "\(a.id): dicas")
        #expect(a.reading?.rules.count == b.reading?.rules.count, "\(a.id): regras")
        #expect(a.summary.components(separatedBy: "\n\n").count == b.summary.components(separatedBy: "\n\n").count, "\(a.id): paragraphs of the statement")
        #expect(withoutComments(a.starter) == withoutComments(b.starter), "\(a.id): the starting code differs beyond the comments")
        #expect(withoutComments(a.solution) == withoutComments(b.solution), "\(a.id): the solution differs beyond the comments")
    }
}

@Test(arguments: allEN.map(\.id))
func everyTestExistsInBothLanguages(id: String) async throws {
    let a = try #require(allEN.first { $0.id == id }), b = try #require(allPT.first { $0.id == id })
    let namesEN = await runner.pieces.testNames(a, language: .en)
    let namesPT = await runner.pieces.testNames(b, language: .pt)
    #expect(!namesEN.isEmpty)
    #expect(namesEN.count == namesPT.count)
    #expect(Set(namesEN).count == namesEN.count, "repeated test names in English")
}

@Test func screenTextsMatchAcrossLanguages() throws {
    let challengesEN = try Challenge.loadAll(from: resources, language: .en)
    let challengesPT = try Challenge.loadAll(from: resources, language: .pt)
    #expect(challengesEN.map(\.id) == challengesPT.map(\.id))
    #expect(challengesEN.map(\.deadline) == challengesPT.map(\.deadline), "the deadline belongs to the engine, not to the language")
    #expect(try Set(ScenarioText.loadAll(from: resources, language: .en).keys) == Set(ScenarioText.loadAll(from: resources, language: .pt).keys))
    for language in AppLanguage.allCases {
        let texts = try ScreenTexts.load(from: resources, language: language)
        #expect(texts.challenges.guide.components(separatedBy: "\n\n").count == 3, "\(language.rawValue): paragraphs of the challenges guide")
    }
    let chapterIDs = try Reading.loadAll(from: resources, language: .en).map(\.id)
    for (a, b) in zip(en.checkpoints, pt.checkpoints) {
        #expect(a.role != nil && b.role != nil, "\(a.id): role in the stack map")
        #expect(a.chapter == b.chapter, "\(a.id): chapter")
        #expect(a.chapter.map(chapterIDs.contains) == true, "\(a.id): chapter \(a.chapter ?? "none")")
    }
    for part in [Part.bits, .driver, .wire, .beyond] {
        let known = part == .beyond ? chapterIDs : try chapters(.en).map(\.id)
        for (a, b) in zip(pieces(part, .en), pieces(part, .pt)) {
            #expect(a.chapter == b.chapter && a.chapter.map(known.contains) == true, "\(a.id): chapter")
        }
    }
}

/// Every engine scenario has a name and a summary, as a scenario or as a challenge, and no text is left over.
@Test func everyEngineScenarioHasItsText() async throws {
    let engine = await runner.pieces.perform {
        try? [("stack", sources.stack), ("http", sources.http), ("net", sources.net)].map { try runner.pieces.compiled(PieceScript(name: $0, source: $1)) }
    }
    let context = try #require(JSContext())
    for js in try #require(engine) { context.evaluateScript(js) }
    let listed = try #require(context.evaluateScript("JSON.stringify(__net.scenarios().map(s => s.id))")?.toString())
    let engineIDs = try Set(JSONDecoder().decode([String].self, from: Data(listed.utf8)))
    #expect(engineIDs.count > 10)
    for language in AppLanguage.allCases {
        let scenarios = Set(try ScenarioText.loadAll(from: resources, language: language).keys)
        let challenges = Set(try Challenge.loadAll(from: resources, language: language).map(\.id))
        #expect(scenarios.isDisjoint(with: challenges), "\(language.rawValue)")
        #expect(scenarios.union(challenges) == engineIDs, "\(language.rawValue)")
    }
}

/// Without the files, loading throws an error, which the course shows as missing content.
@Test func missingScreenTextsThrow() throws {
    let empty = FileManager.default.temporaryDirectory.appendingPathComponent("tcp-no-content-\(UUID().uuidString)")
    #expect(throws: (any Error).self) { try Challenge.loadAll(from: empty, language: .en) }
    #expect(throws: (any Error).self) { try ScenarioText.loadAll(from: empty, language: .en) }
    #expect(throws: (any Error).self) { try ScreenTexts.load(from: empty, language: .pt) }
}

@Test func chaptersMatchAcrossLanguages() throws {
    let a = try chapters(.en)
    let b = try chapters(.pt)
    #expect(a.map(\.id) == b.map(\.id))
    for (x, y) in zip(a, b) {
        let headings = { (text: String) in text.split(separator: "\n").filter { $0.hasPrefix("## ") }.count }
        let blocks = { (text: String) in text.components(separatedBy: "```").count }
        #expect(headings(x.text) == headings(y.text), "\(x.id): sections")
        #expect(blocks(x.text) == blocks(y.text), "\(x.id): code blocks")
    }
}

@Test func solutionsKeepOnlyTheirLanguageComments() {
    for (a, b) in zip(allEN, allPT) {
        for code in [a.solution, b.solution] {
            #expect(!code.contains("// en:") && !code.contains("// pt:"), "\(a.id)")
        }
        #expect(a.solution.firstMatch(of: portuguese) == nil, "\(a.id): English solution with Portuguese in it")
    }
    #expect(pt.checkpoint(id: "sender")!.solution.contains("// Janela zero vale 1"))
    #expect(en.checkpoint(id: "sender")!.solution.contains("// Zero window counts as 1"))
}

@Test func englishContentHasNoPortuguese() throws {
    var texts: [(String, String)] = []
    for kind in Part.allCases {
        let part = kind == .tcp ? "" : kind.rawValue + "/"
        for checkpoint in pieces(kind, .en) {
            let dir = part + "checkpoints/\(checkpoint.id)/"
            for name in ["checkpoint.json", "starter.ts", "tests.ts"] {
                texts.append((dir + name, try file(.en, dir + name)))
            }
        }
        // The optional pieces belong to the TCP chapters: the part has no readings.
        guard kind != .beyond else { continue }
        let readings = resources.appendingPathComponent(AppLanguage.en.rawValue).appendingPathComponent(part + "readings").path
        for name in try FileManager.default.contentsOfDirectory(atPath: readings) {
            texts.append((part + "readings/" + name, try file(.en, part + "readings/" + name)))
        }
    }
    for name in screenFiles {
        texts.append((name, try file(.en, name)))
    }
    for (path, text) in texts {
        for (n, line) in text.split(separator: "\n").enumerated() {
            if let hit = line.firstMatch(of: portuguese) {
                Issue.record("en/\(path):\(n + 1): \"\(hit.output.0)\" em \(line.prefix(100))")
            }
        }
    }
}

@Test func portugueseProseHasNoEnglish() throws {
    var texts: [(String, String)] = []
    for checkpoint in allPT {
        texts.append((checkpoint.id + " (enunciado)", checkpoint.summary))
        texts += checkpoint.hints.map { (checkpoint.id + " (dica)", $0) }
        if let reading = checkpoint.reading {
            texts.append((checkpoint.id + " (leitura)", reading.text))
            texts += reading.rules.map { (checkpoint.id + " (regra)", $0) }
        }
    }
    for chapter in try chapters(.pt) {
        texts.append((chapter.id, chapter.title + "\n" + chapter.summary + "\n" + chapter.text))
    }
    texts += pt.checkpoints.compactMap { checkpoint in checkpoint.role.map { (checkpoint.id + " (papel)", $0) } }
    for challenge in try Challenge.loadAll(from: resources, language: .pt) {
        texts.append((challenge.id, [challenge.title, challenge.summary, challenge.stresses].joined(separator: "\n")))
    }
    texts += PathScenario.allCases.map { ($0.rawValue, $0.title(.pt) + "\n" + $0.summary(.pt)) }
    texts += PathFault.allCases.map { ($0.rawValue, $0.title(.pt) + "\n" + $0.summary(.pt)) }
    for (id, scenario) in try ScenarioText.loadAll(from: resources, language: .pt) {
        texts.append((id, scenario.title + "\n" + scenario.summary))
    }
    let screens = try ScreenTexts.load(from: resources, language: .pt)
    let overview = screens.overview, shortcuts = overview.shortcuts
    texts.append(("screens.json", [
        overview.noCheckpoint4, overview.application,
        shortcuts.path, shortcuts.bits, shortcuts.driver, shortcuts.wire, shortcuts.fundamentals, shortcuts.network, shortcuts.sender, shortcuts.challenges, shortcuts.http, shortcuts.httpClient, shortcuts.beyond,
        screens.challenges.guide, screens.challenges.tip, screens.httpClient.guide, screens.httpClient.requestHint,
    ].joined(separator: "\n")))
    for (place, text) in texts {
        for line in prose(text).split(separator: "\n") {
            if let hit = line.firstMatch(of: english) {
                Issue.record("pt/\(place): \"\(hit.output.0)\" em \(line.prefix(100))")
            }
        }
    }
}

/// Each `t("english", "português")` in the code: the English without Portuguese, the Portuguese
/// without English.
@Test func interfaceStringsAreInTheirLanguage() throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let pair = /[.\s(]t\(\s*"((?:[^"\\]|\\.)*)"\s*,\s*"((?:[^"\\]|\\.)*)"\s*\)/
    var count = 0
    for folder in ["Sources/PieceCore", "Sources/PieceUI", "Sources/TCPCore", "Sources/TCPUI"] {
        let dir = root.appendingPathComponent(folder)
        for name in try FileManager.default.contentsOfDirectory(atPath: dir.path) where name.hasSuffix(".swift") {
            let code = try String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8)
            for match in code.matches(of: pair) {
                count += 1
                let (a, b) = (String(match.output.1), String(match.output.2))
                let codeless = { (s: String) in s.replacing(/\\\([^)]*\)/, with: "").replacing(/`[^`]*`/, with: "") }
                if let hit = codeless(a).firstMatch(of: portuguese) {
                    Issue.record("\(name): \"\(hit.output.0)\" in the English of \"\(a)\"")
                }
                if let hit = codeless(b).firstMatch(of: english) {
                    Issue.record("\(name): \"\(hit.output.0)\" in the Portuguese of \"\(b)\"")
                }
            }
        }
    }
    #expect(count > 200)
}
