import Foundation
import Testing
import LearnCore
@testable import TCPCore
import PieceCore

struct SearchTests {
    @Test(arguments: AppLanguage.allCases)
    func documentsCoverReadingsAndCheckpoints(_ language: AppLanguage) throws {
        let resources = StackSources.resourceDirectory
        let documents = TCPSearch.documents(from: resources, language: language)
        let readings = try Part.allCases.flatMap { try Reading.loadAll(from: resources, part: $0, language: language) }
        let checkpoints = try Part.allCases.flatMap { try CheckpointBook.items(from: resources, part: $0, language: language) }

        #expect(Set(documents.filter { $0.kind == .reading }.map(\.target.route)) == Set(readings.map { "reading:" + $0.id }))
        for reading in readings {
            #expect(documents.first { $0.target.route == "reading:" + reading.id }?.title == reading.title)
        }
        #expect(documents.filter { $0.kind == .checkpoint }.map(\.target.route) == checkpoints.map { "checkpoint:" + $0.id })
        #expect(documents.allSatisfy { !$0.title.isEmpty && !$0.text.isEmpty })
        // A section opens scrolled to its title: the anchor is the text of the `##`, as
        // `ReadingView` looks for it. The first one, before any title, and the checkpoints open at
        // the start.
        for reading in readings {
            let own = documents.filter { $0.target.route == "reading:" + reading.id }
            let headings = reading.text.components(separatedBy: "\n").filter { $0.hasPrefix("## ") }
                .map { String($0.dropFirst(3)).trimmingCharacters(in: .whitespaces) }
            #expect(own.first?.target.anchor == nil)
            #expect(own.dropFirst().map(\.target.anchor) == headings, "\(reading.id)")
        }
        #expect(documents.filter { $0.kind == .checkpoint }.allSatisfy { $0.target.anchor == nil })
    }

    @Test(arguments: AppLanguage.allCases)
    func leavesHintsOut(_ language: AppLanguage) throws {
        let resources = StackSources.resourceDirectory
        let texts = TCPSearch.documents(from: resources, language: language).map(\.text).joined(separator: "\n")
        let folders = Part.allCases.map { $0.directory(in: resources.appendingPathComponent(language.rawValue)).appendingPathComponent("checkpoints") }
        for folder in folders {
            for id in try FileManager.default.contentsOfDirectory(atPath: folder.path) where !id.hasPrefix(".") {
                let url = folder.appendingPathComponent(id).appendingPathComponent("checkpoint.json")
                guard let data = try? Data(contentsOf: url),
                      let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
                for hint in (json["hints"] as? [String] ?? []).map(SearchText.plain) where hint.count >= 40 {
                    #expect(!texts.contains(hint), "\(id): \(hint)")
                }
            }
        }
    }
}
