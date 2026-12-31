import Foundation
import LearnCore
import ParsersCore
import PieceCore
import os
import Testing
@testable import BrowserUI
@testable import DatabaseUI
@testable import EditorUI
@testable import ParsersUI
@testable import PieceUI
@testable import ProjectionUI
@testable import TCPUI

/// The material is the solutions themselves: in the courses' solutions, whatever follows each dot
/// has to be in the list the editor would open there. What not even TypeScript would know is left
/// out: an `any`, the free key of a `Record`.
@MainActor
struct CompletionCoverageTests {
    /// A program's dots: where the name starts and what it is.
    private nonisolated static func accesses(_ code: String) -> [(Int, String)] {
        let masked = NSMutableString(string: code)
        for span in TypeScriptHighlighter.highlight(code) where [.string, .comment, .regex, .number].contains(span.kind) {
            masked.replaceCharacters(in: span.range, with: String(repeating: " ", count: span.range.length))
        }
        let regex = try! NSRegularExpression(pattern: #"(?<!\.)\.(#?[A-Za-z_$][\w$]*)"#)
        return regex.matches(in: masked as String, range: NSRange(location: 0, length: masked.length)).map {
            ($0.range(at: 1).location, masked.substring(with: $0.range(at: 1)))
        }
    }

    private static func report(_ course: String, _ programs: [(String, String, TypeScriptCompleter)]) -> Double {
        let tally = OSAllocatedUnfairLock(initialState: (total: 0, missing: [String]()))
        DispatchQueue.concurrentPerform(iterations: programs.count) { i in
            let (id, code, completer) = programs[i]
            for (start, name) in accesses(code) where !name.hasPrefix("__") {
                tally.withLock { $0.total += 1 }
                // The learner just typed the dot: the rest of the name doesn't exist yet.
                let typed = (code as NSString).replacingCharacters(in: NSRange(location: start, length: (name as NSString).length), with: "")
                if completer.complete(typed, at: start, requested: false)?.items.contains(where: { $0.name == name }) == true { continue }
                let line = (code as NSString).substring(with: (code as NSString).lineRange(for: NSRange(location: start, length: 0)))
                tally.withLock { $0.missing.append("\(id): .\(name)   \(line.trimmingCharacters(in: .whitespacesAndNewlines))") }
            }
        }
        let (total, missing) = tally.withLock { $0 }
        let found = total - missing.count
        if let folder = ProcessInfo.processInfo.environment["COMPLETION_REPORT"] {
            try? missing.joined(separator: "\n").write(toFile: folder + "/\(course).txt", atomically: true, encoding: .utf8)
            print("COVERAGE \(course) \(found)/\(total)")
        }
        return total == 0 ? 0 : Double(found) / Double(total)
    }

    private func pieces(_ course: String, _ model: any PieceCourse) -> Double {
        Self.report(course, model.allCheckpoints.map { ($0.id, $0.solution, model.pieces.completer(model.language)) })
    }

    @Test func parsers() throws {
        for language in AppLanguage.allCases {
            let sources = try RuntimeSources.load(for: language)
            let book = try ExerciseBook.load(from: ParsersCore.ResourceLocator.directory(for: language))
            #expect(Self.report("parsers-\(language.rawValue)", book.exercises.map { ($0.id, $0.solution, $0.completer(sources, language: language)) }) > 0.98)
        }
    }

    @Test func tcp() throws {
        let model = try LabPiecesTests.withSolutions { try TCPUI.CourseModel(language: .pt, route: nil, launch: $0, study: .none(.tcp)) }
        #expect(pieces("tcp", model) > 0.98)
    }

    @Test func database() throws {
        let model = try LabPiecesTests.withSolutions { try DatabaseUI.CourseModel(language: .pt, route: nil, launch: $0, study: .none(.database)) }
        #expect(pieces("database", model) > 0.98)
    }

    @Test func editor() throws {
        let model = try LabPiecesTests.withSolutions { try EditorUI.CourseModel(language: .pt, route: nil, launch: $0, study: .none(.editor)) }
        #expect(pieces("editor", model) > 0.98)
    }

    @Test func browser() throws {
        let model = try LabPiecesTests.withSolutions { try BrowserUI.CourseModel(language: .pt, route: nil, launch: $0, study: .none(.browser)) }
        #expect(pieces("browser", model) > 0.98)
    }

    @Test func projection() throws {
        let model = try LabPiecesTests.withSolutions { try ProjectionUI.CourseModel(language: .pt, route: nil, launch: $0, study: .none(.projection)) }
        #expect(pieces("projection", model) > 0.98)
    }
}
