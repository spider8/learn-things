import CryptoKit
import Foundation
import Testing
@testable import SQLCore
import LearnCore

/// The English is built by `tools/sql/i18n.mjs` from the structure of the Portuguese: same
/// chapters, sections, blocks, ids and SQL. These tests check the result the app loads; validating
/// the translations (stale text, leftover Portuguese, tags) is `node tools/sql/i18n.mjs check`.
@Suite struct LanguageTests {
    /// Regenerating the Portuguese without redoing the English turns this test red, instead of
    /// letting the English describe a text that has changed.
    @Test func englishWasBuiltFromThisPortuguese() throws {
        let pt = try Data(contentsOf: ResourceLocator.content(.pt).appendingPathComponent("guide.json"))
        let en = try Data(contentsOf: ResourceLocator.content(.en).appendingPathComponent("guide.json"))
        struct Stamp: Decodable { let source: String }
        let digest = Insecure.SHA1.hash(data: pt).map { String(format: "%02x", $0) }.joined().prefix(12)
        #expect(try JSONDecoder().decode(Stamp.self, from: en).source == String(digest),
                "Resources/sql/en/guide.json é de outra versão do português: rode node tools/sql/i18n.mjs build")
    }

    /// In the source guide the right answer was B in 81 of the 142 questions. The extractor spreads
    /// its position; the `key`, which progress stores, is still the original letter.
    @Test(arguments: AppLanguage.allCases) func quizAnswersAreSpreadAcrossPositions(_ lang: AppLanguage) throws {
        let quizzes = try Guide.load(from: ResourceLocator.content(lang)).chapters.flatMap(\.quizzes)
        var positions = [0, 0, 0, 0]
        for quiz in quizzes {
            #expect(quiz.options.map(\.key).sorted() == ["A", "B", "C", "D"], "\(quiz.id)")
            let correct = quiz.options.indices.filter { quiz.options[$0].correct }
            #expect(correct.count == 1, "\(quiz.id)")
            #expect(quiz.options.filter { quiz.isRight($0.key) }.map(\.key) == correct.map { quiz.options[$0].key }, "\(quiz.id)")
            if let i = correct.first { positions[i] += 1 }
        }
        #expect(positions.allSatisfy { (0.2...0.3).contains(Double($0) / Double(quizzes.count)) }, "\(positions)")
        let moved = quizzes.first { $0.id == "c18-q4" }
        #expect(moved?.options.firstIndex { $0.correct } == 2)
        #expect(moved?.options.first { $0.correct }?.key == "D")
    }

    @Test func guidesHaveTheSameShape() throws {
        let pt = try Guide.load(from: ResourceLocator.content(.pt))
        let en = try Guide.load(from: ResourceLocator.content(.en))
        #expect(pt.parts.map(\.chapters) == en.parts.map(\.chapters))
        #expect(pt.chapters.map(\.id) == en.chapters.map(\.id))
        var differences: [String] = []
        for (a, b) in zip(pt.chapters, en.chapters) {
            if a.num != b.num || a.part != b.part { differences.append("\(a.id): número ou parte") }
            if a.sections.map(\.id) != b.sections.map(\.id) { differences.append("\(a.id): seções"); continue }
            for (s, t) in zip(a.sections, b.sections) {
                differences += Self.compare(s.blocks, t.blocks, at: s.id)
            }
        }
        #expect(differences.isEmpty, "\(differences.count) diferenças:\n\(differences.prefix(40).joined(separator: "\n"))")
    }

    @Test func exercisesAndLabsHaveTheSameShape() throws {
        let pt = try ExerciseBook.load(from: ResourceLocator.content(.pt))
        let en = try ExerciseBook.load(from: ResourceLocator.content(.en))
        #expect(pt.modules.count == en.modules.count)
        #expect(pt.exercises.map(\.id) == en.exercises.map(\.id))
        var differences: [String] = []
        for (a, b) in zip(pt.exercises, en.exercises) {
            if a.module != b.module || a.cols != b.cols || a.manual != b.manual || a.searchPath != b.searchPath
                || a.prep != b.prep || a.needs != b.needs || a.limitMs != b.limitMs || a.hints.count != b.hints.count
                || a.forbid.map(\.pattern) != b.forbid.map(\.pattern) || a.traps.map(\.pattern) != b.traps.map(\.pattern) {
                differences.append("\(a.id): campos")
            }
            if !Self.sameSQL(a.solution, b.solution) || !Self.sameSQL(a.starter, b.starter) { differences.append("\(a.id): SQL") }
            let testsA = a.tests.map { [$0.check.rawValue, $0.setup, $0.verify ?? "", $0.sql ?? "", $0.expect ?? "", $0.target ?? ""] + $0.has + $0.not }
            let testsB = b.tests.map { [$0.check.rawValue, $0.setup, $0.verify ?? "", $0.sql ?? "", $0.expect ?? "", $0.target ?? ""] + $0.has + $0.not }
            if testsA != testsB { differences.append("\(a.id): testes") }
        }
        let labsPT = try LabRecording.loadAll(from: ResourceLocator.content(.pt))
        let labsEN = try LabRecording.loadAll(from: ResourceLocator.content(.en))
        #expect(Set(labsPT.keys) == Set(labsEN.keys))
        for (id, lab) in labsPT where lab.steps.map(\.sql) != labsEN[id]?.steps.map(\.sql) {
            differences.append("\(id): passos")
        }
        #expect(differences.isEmpty, "\(differences.joined(separator: "\n"))")
    }

    /// The lab swaps the text of a scenario in progress for the other language's step by step: both
    /// files must have the same scenarios, with the same steps and the same SQL.
    @Test func concurrencyScenariosHaveTheSameShape() throws {
        let pt = try ConcurrencyContent.load(from: ResourceLocator.content(.pt)).scenarios
        let en = try ConcurrencyContent.load(from: ResourceLocator.content(.en)).scenarios
        #expect(pt.map(\.id) == en.map(\.id))
        for (a, b) in zip(pt, en) {
            #expect(a.watch == b.watch, "\(a.id): linha observada")
            #expect(a.chapter == b.chapter, "\(a.id): capítulo")
            #expect(a.steps.map(\.side) == b.steps.map(\.side), "\(a.id): sessões")
            #expect(a.steps.map(\.sql) == b.steps.map(\.sql), "\(a.id): SQL")
            #expect(a.steps.map { $0.note == nil } == b.steps.map { $0.note == nil }, "\(a.id): notas")
        }
        for lang in AppLanguage.allCases {
            let dir = ResourceLocator.content(lang)
            let guide = try Guide.load(from: dir)
            for s in try ConcurrencyContent.load(from: dir).scenarios {
                #expect(Set(s.outcomes.keys) == Set(IsolationLevel.allCases), "\(lang) \(s.id): um desfecho por nível")
                #expect(guide.chapter(id: s.chapter) != nil, "\(lang) \(s.id): capítulo \(s.chapter) não existe")
                #expect(s.watch.start?.count == s.watch.ids.count, "\(lang) \(s.id): um valor de partida por linha")
            }
        }
    }

    /// The free mode panel shows one outcome per level and the help, in the guide's HTML, in both languages.
    @Test func concurrencyFreeModeHasTheSameShape() throws {
        let pt = try ConcurrencyContent.load(from: ResourceLocator.content(.pt)).free
        let en = try ConcurrencyContent.load(from: ResourceLocator.content(.en)).free
        for (lang, free) in [(AppLanguage.pt, pt), (.en, en)] {
            #expect(!free.title.isEmpty && !free.summary.isEmpty, "\(lang): título e resumo")
            #expect(Set(free.outcomes.keys) == Set(IsolationLevel.allCases), "\(lang): um desfecho por nível")
            #expect(free.help.hasPrefix("<p>") && free.help.hasSuffix("</p>"), "\(lang): ajuda em parágrafos")
        }
        for tag in ["<p>", "<b>", "<code>"] {
            #expect(pt.help.components(separatedBy: tag).count == en.help.components(separatedBy: tag).count, "ajuda: \(tag)")
        }
    }

    /// Without scenarios or without free mode, the course opens the damaged content screen
    /// (CourseResourceError), rather than crashing on a `scenarios[0]` or showing an empty panel.
    @Test func missingOrEmptyConcurrencyContentThrows() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("concurrency.json")
        #expect(throws: (any Error).self) { try ConcurrencyContent.load(from: dir) }

        let real = try JSONSerialization.jsonObject(
            with: Data(contentsOf: ResourceLocator.content(.pt).appendingPathComponent("concurrency.json"))
        ) as! [String: Any]
        func write(_ object: [String: Any]) throws {
            try JSONSerialization.data(withJSONObject: object).write(to: file)
        }
        try write(real)
        #expect(throws: Never.self) { try ConcurrencyContent.load(from: dir) }
        try write(real.merging(["scenarios": []]) { $1 })
        #expect(throws: (any Error).self) { try ConcurrencyContent.load(from: dir) }
        try write(real.filter { $0.key != "free" })
        #expect(throws: (any Error).self) { try ConcurrencyContent.load(from: dir) }
        try write(real.filter { $0.key != "scenarios" })
        #expect(throws: (any Error).self) { try ConcurrencyContent.load(from: dir) }
    }

    // MARK: -

    /// Same code apart from comments and literals that are text shown to the learner. A solution
    /// may be in Go, with `//` comments.
    static func sameSQL(_ a: String, _ b: String) -> Bool {
        let slashes = #"(?m)(^|\s)// .*$"#
        let ca = SQLText.code(a.replacingOccurrences(of: slashes, with: "", options: .regularExpression))
        let cb = SQLText.code(b.replacingOccurrences(of: slashes, with: "", options: .regularExpression))
        if ca == cb { return true }
        let literal = #"'(?:[^']|'')*'"#
        return ca.replacingOccurrences(of: literal, with: "''", options: .regularExpression)
            == cb.replacingOccurrences(of: literal, with: "''", options: .regularExpression)
    }

    static func compare(_ a: [GuideBlock], _ b: [GuideBlock], at path: String) -> [String] {
        guard a.count == b.count else { return ["\(path): \(a.count) blocos em português, \(b.count) em inglês"] }
        var out: [String] = []
        for (i, (x, y)) in zip(a, b).enumerated() {
            let here = "\(path)/\(i)"
            switch (x, y) {
            case (.prose, .prose), (.quote, .quote), (.definitions, .definitions), (.table, .table), (.figure, .figure), (.lab, .lab):
                break
            case let (.drawing(id1, _, _), .drawing(id2, _, _)):
                if id1 != id2 { out.append("\(here): desenho") }
            case let (.heading(l1, _, anchor1), .heading(l2, _, anchor2)):
                if l1 != l2 || anchor1 != anchor2 { out.append("\(here): título") }
            case let (.code(_, _, t1), .code(_, _, t2)):
                if t1.isEmpty != t2.isEmpty { out.append("\(here): código") }
            case let (.callout(k1, _, _, b1), .callout(k2, _, _, b2)):
                if k1 != k2 { out.append("\(here): tipo de caixa") }
                out += compare(b1, b2, at: here)
            case let (.example(e1), .example(e2)):
                if e1.id != e2.id || e1.mode != e2.mode || e1.expectError != e2.expectError || e1.autorun != e2.autorun
                    || e1.continueOnError != e2.continueOnError || !sameSQL(e1.sql, e2.sql) {
                    out.append("\(here): exemplo \(e1.id)")
                }
            case let (.exercise(e1), .exercise(e2)):
                if e1.id != e2.id || e1.check != e2.check || e1.expect != e2.expect || e1.forbid != e2.forbid
                    || e1.expectError != e2.expectError || e1.verify != e2.verify || e1.target != e2.target
                    || e1.ordered != e2.ordered || e1.names != e2.names || e1.hints.count != e2.hints.count
                    || !sameSQL(e1.solution, e2.solution) || !sameSQL(e1.starter, e2.starter) {
                    out.append("\(here): exercício \(e1.id)")
                }
                out += compare(e1.explain, e2.explain, at: "\(here)/explain")
            case let (.quiz(q1), .quiz(q2)):
                if q1.id != q2.id || q1.options.map(\.key) != q2.options.map(\.key) || q1.options.map(\.correct) != q2.options.map(\.correct) {
                    out.append("\(here): pergunta \(q1.id)")
                }
            default:
                out.append("\(here): tipos diferentes")
            }
        }
        return out
    }
}
