import Foundation
import LearnCore
import PieceCore
import Testing
@testable import ProjectionCore

/// The course exists in English and Portuguese: both sides have the same pieces, the same tests and
/// the same chapters, and none may be left over in the other's language.

private func chapters(_ language: AppLanguage) throws -> [Reading] {
    try ProjectionPart.allCases.flatMap { try Reading.loadAll(from: resources, part: $0, language: language) }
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
        .replacing(/\*[^*\s][^*]*\*/, with: "")
}

/// Sample text, like `'ação'` in a UTF-8 test, may have accents in either language. Strings are
/// stripped from code; from prose, whatever is in backticks.
private func literalsRemoved(_ line: String, code: Bool) -> String {
    let spans = line.replacing(/`[^`]*`/, with: "")
    guard code else { return spans }
    return spans.replacing(/"[^"]*"/, with: "").replacing(/'[^']*'/, with: "")
}

private func withoutComments(_ code: String) -> String {
    code.replacing(/\/\*[\s\S]*?\*\//, with: "")
        .replacing(/\/\/[^\n]*/, with: "")
        .split(whereSeparator: \.isWhitespace)
        .joined(separator: " ")
}

@Test func checkpointsMatchAcrossLanguages() {
    let en = allCheckpoints(.en), pt = allCheckpoints(.pt)
    #expect(en.map(\.id) == pt.map(\.id))
    for (a, b) in zip(en, pt) {
        #expect(a.number == b.number, "\(a.id)")
        #expect(a.part == b.part, "\(a.id)")
        #expect(a.pieces == b.pieces, "\(a.id)")
        #expect(a.view == b.view, "\(a.id)")
        #expect(a.chapter == b.chapter, "\(a.id)")
        #expect(a.hints.count == b.hints.count, "\(a.id): dicas")
        #expect(a.reading?.rules.count == b.reading?.rules.count, "\(a.id): regras")
        #expect(a.summary.components(separatedBy: "\n\n").count == b.summary.components(separatedBy: "\n\n").count, "\(a.id): paragraphs of the statement")
        #expect(withoutComments(a.starter) == withoutComments(b.starter), "\(a.id): the starting code differs beyond the comments")
        #expect(withoutComments(a.solution) == withoutComments(b.solution), "\(a.id): the solution differs beyond the comments")
    }
}

/// Each checkpoint points to a chapter in its own part, and has a role for the piece map.
@Test func checkpointsPointToChaptersOfTheirPart() throws {
    for language in AppLanguage.allCases {
        for (part, book) in zip(ProjectionPart.allCases, books[language]!) {
            let ids = try Reading.loadAll(from: resources, part: part, language: language).map(\.id)
            for checkpoint in book.checkpoints {
                #expect(checkpoint.part == part.rawValue, "\(checkpoint.id)")
                #expect(checkpoint.role != nil, "\(checkpoint.id) [\(language.rawValue)]: no role")
                #expect(checkpoint.chapter.map(ids.contains) == true, "\(checkpoint.id) [\(language.rawValue)]: chapter \(checkpoint.chapter ?? "none")")
            }
        }
    }
}

@Test(arguments: allIDs)
func everyTestExistsInBothLanguages(id: String) async throws {
    let a = try #require(checkpoint(id, .en)), b = try #require(checkpoint(id, .pt))
    let namesEN = await engine.pieces.testNames(a, language: .en)
    let namesPT = await engine.pieces.testNames(b, language: .pt)
    #expect(!namesEN.isEmpty)
    #expect(namesEN.count == namesPT.count)
    #expect(Set(namesEN).count == namesEN.count, "repeated test names in English")
    #expect(Set(namesPT).count == namesPT.count, "repeated test names in Portuguese")
}

@Test func chaptersMatchAcrossLanguages() throws {
    let a = try chapters(.en), b = try chapters(.pt)
    #expect(a.count == 17)
    #expect(a.map(\.id) == b.map(\.id))
    for (x, y) in zip(a, b) {
        let headings = { (text: String) in text.split(separator: "\n").filter { $0.hasPrefix("## ") }.count }
        let blocks = { (text: String) in text.components(separatedBy: "```").count }
        #expect(headings(x.text) == headings(y.text), "\(x.id): sections")
        #expect(blocks(x.text) == blocks(y.text), "\(x.id): code blocks")
    }
}

@Test func solutionsKeepOnlyTheirLanguageComments() {
    for (a, b) in zip(allCheckpoints(.en), allCheckpoints(.pt)) {
        for code in [a.solution, b.solution] {
            #expect(!code.contains("// en:") && !code.contains("// pt:"), "\(a.id)")
        }
        #expect(a.solution.firstMatch(of: portuguese) == nil, "\(a.id): English solution with Portuguese in it")
    }
}

@Test func englishContentHasNoPortuguese() throws {
    let root = resources.appendingPathComponent("en")
    let files = try #require(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
        .compactMap { $0 as? URL }
        .filter { ["json", "ts", "md"].contains($0.pathExtension) }
    #expect(files.count > 4)
    for url in files {
        let text = try String(contentsOf: url, encoding: .utf8)
        for (n, line) in text.split(separator: "\n").enumerated() {
            if let hit = literalsRemoved(String(line), code: url.pathExtension == "ts").firstMatch(of: portuguese) {
                Issue.record("\(url.path.replacingOccurrences(of: root.path, with: "en")):\(n + 1): \"\(hit.output.0)\" em \(line.prefix(100))")
            }
        }
    }
}

@Test func portugueseProseHasNoEnglish() throws {
    var texts: [(String, String)] = []
    for checkpoint in allCheckpoints(.pt) {
        texts.append((checkpoint.id + " (enunciado)", checkpoint.summary))
        texts += checkpoint.hints.map { (checkpoint.id + " (dica)", $0) }
        if let role = checkpoint.role { texts.append((checkpoint.id + " (papel)", role)) }
        if let reading = checkpoint.reading {
            texts.append((checkpoint.id + " (leitura)", reading.text))
            texts += reading.rules.map { (checkpoint.id + " (regra)", $0) }
        }
    }
    for chapter in try chapters(.pt) {
        texts.append((chapter.id, chapter.title + "\n" + chapter.summary + "\n" + chapter.text))
    }
    for card in try Guide.load(from: resources, language: .pt).cards {
        texts.append((card.id + " (aposta)", ([card.question, card.why, card.name] + card.options + card.tryThis).joined(separator: "\n")))
    }
    for (id, text) in texts {
        for line in prose(text).split(separator: "\n") {
            if let hit = line.firstMatch(of: english) {
                Issue.record("pt \(id): \"\(hit.output.0)\" em \(line.prefix(100))")
            }
        }
    }
}

@Test(arguments: AppLanguage.allCases)
func searchFindsChaptersAndCheckpoints(language: AppLanguage) {
    let documents = ProjectionSearch.documents(from: resources, language: language)
    #expect(documents.filter { $0.kind == .checkpoint }.count == allIDs.count)
    #expect(documents.filter { $0.kind == .reading }.count >= 5)
}

/// The guess cards: one per step, one per globe stage and the one for the way back, with the same
/// shape and the same answer in both languages.
@Test func guideCardsMatchAcrossLanguages() throws {
    let en = try Guide.load(from: resources, language: .en).cards
    let pt = try Guide.load(from: resources, language: .pt).cards
    #expect(en.map(\.id) == allIDs + (1...4).map(Guide.globe(stage:)) + [Guide.back])
    #expect(en.map(\.id) == pt.map(\.id))
    for (a, b) in zip(en, pt) {
        #expect(a.answer == b.answer, "\(a.id)")
        #expect(a.options.count == 3 && b.options.count == 3, "\(a.id)")
        #expect(a.options.indices.contains(a.answer), "\(a.id)")
        #expect(a.order == b.order && a.order.sorted() == Array(a.options.indices), "\(a.id): order of the options")
        #expect(a.tryThis.count == b.tryThis.count && !a.tryThis.isEmpty, "\(a.id)")
        for text in [a.question, a.why, a.name, b.question, b.why, b.name] { #expect(!text.isEmpty, "\(a.id)") }
    }
}

/// With the correct one almost always in the middle, you could win the guess without thinking about it.
@Test func theRightGuessIsNotAlwaysInTheSamePlace() throws {
    let cards = try Guide.load(from: resources, language: .en).cards
    let places = Dictionary(grouping: cards) { $0.order.firstIndex(of: $0.answer) }
    #expect(places.count == 3)
    for (place, same) in places { #expect(same.count * 2 <= cards.count, "\(place ?? -1): \(same.map(\.id))") }
}

/// Guesses saved before `order` existed are indices into `options`: changing that list would change
/// the answer of whoever already guessed.
@Test func aRecordedGuessStillPointsToTheSameOption() throws {
    let recorded = ["plane": "No mesmo lugar do desenho", "line": "50", "motion": "150", "axes": "30°", "iso": "Bem abaixo",
                    "diamond": "Uma gravata", "box": "4", "visibility": "No máximo 3", "light": "Não", "camera": "A cerca de 35,3°",
                    "perspective": "A metade", "clip": "Reaparece", "signal": "No mesmo instante", "globe-1": "Os dois", "globe-2": "cosc",
                    "globe-3": "Sim", "globe-4": "Em t = 0,5", "return": "No sinal"]
    let first = ["iso": 0, "globe-2": 2]
    for card in try Guide.load(from: resources, language: .pt).cards {
        #expect(card.answer == first[card.id] ?? 1, "\(card.id)")
        #expect(card.options[card.answer].hasPrefix(recorded[card.id] ?? "?"), "\(card.id)")
    }
}
