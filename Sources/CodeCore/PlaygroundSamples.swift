import Foundation
import LearnCore
import os

/// A short example to start from, in the panel of the single-file Playground (Go and Shell).
public struct PlaygroundSample: Sendable, Equatable {
    public let title: String
    public let code: String
    /// The input and arguments the example asks for; empty in most.
    public var input = ""
    public var arguments = ""

    public init(title: String, code: String, input: String = "", arguments: String = "") {
        self.title = title
        self.code = code
        self.input = input
        self.arguments = arguments
    }
}

/// A course's Playground examples, in `Resources/<curso>/<idioma>/playground`: one file per example
/// and the `index.json` with the file, the title, and, when the example asks for them, the input
/// and the arguments, in the panel's order. The first one is also the code the Playground opens
/// with. Read once, on creation: the panel asks for the list every time it draws.
public struct PlaygroundSamples: Sendable {
    private let english: [PlaygroundSample]
    private let portuguese: [PlaygroundSample]

    public init(_ course: CourseID) {
        english = Self.load(course, .en)
        portuguese = Self.load(course, .pt)
    }

    public func all(in language: AppLanguage) -> [PlaygroundSample] {
        language == .pt ? portuguese : english
    }

    public func starter(_ language: AppLanguage) -> String {
        all(in: language).first?.code ?? ""
    }

    /// A missing file leaves the example out, and a missing index leaves the list empty: the
    /// Playground opens just the same, only without the example.
    public static func load(_ course: CourseID, _ language: AppLanguage, from content: URL? = nil) -> [PlaygroundSample] {
        let folder = (content ?? LearnResources.content(course, language)).appendingPathComponent("playground")
        let entries: [Entry]
        do {
            entries = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: folder.appendingPathComponent("index.json")))
        } catch {
            playgroundLog.error("\(course.rawValue, privacy: .public) playground index (\(language.rawValue, privacy: .public)): \(error.localizedDescription, privacy: .public)")
            return []
        }
        return entries.compactMap { entry in
            do {
                let code = try String(contentsOf: folder.appendingPathComponent(entry.file), encoding: .utf8)
                return PlaygroundSample(title: entry.title, code: code, input: entry.input ?? "", arguments: entry.arguments ?? "")
            } catch {
                playgroundLog.error("\(course.rawValue, privacy: .public) playground \(entry.file, privacy: .public): \(error.localizedDescription, privacy: .public)")
                return nil
            }
        }
    }

    private struct Entry: Decodable {
        let file: String
        let title: String
        let input: String?
        let arguments: String?
    }
}

private let playgroundLog = Logger(subsystem: "local.learn.learn-things", category: "playground")
