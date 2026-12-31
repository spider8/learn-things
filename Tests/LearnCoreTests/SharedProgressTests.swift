import Foundation
import Testing
@testable import LearnCore

/// What was solved and read in one language counts in the other; the code doesn't.
@MainActor
struct SharedProgressTests {
    struct State: BilingualProgress, Equatable {
        func hasCode(_ id: String) -> Bool { code[id] != nil }
        var code: [String: String] = [:]
        var solved: Set<String> = []
        var read: Set<String> = []

        var shared: SharedProgress {
            get { SharedProgress(items: Dictionary(uniqueKeysWithValues: solved.map { ($0, .init(solved: true)) }), read: read) }
            set {
                solved = Set(newValue.items.filter(\.value.solved).keys)
                read = newValue.read
            }
        }
    }

    private let root = FileManager.default.temporaryDirectory.appendingPathComponent("learn-things-\(UUID().uuidString)")
    private var pt: URL { root.appendingPathComponent("progresso.json") }
    private var en: URL { root.appendingPathComponent("progress-en.json") }

    private func saved(_ url: URL) throws -> State { try JSONDecoder().decode(State.self, from: Data(contentsOf: url)) }

    @Test func switchingLanguageKeepsWhatWasSolvedAndRead() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let file = BilingualProgressFile<State>(url: en)
        file.save(State(code: ["a": "let x"], solved: ["a"], read: ["intro"]))
        file.move(to: pt)
        #expect(file.load(orElse: State()) == State(solved: ["a"], read: ["intro"]))
    }

    @Test func twoFilesFromBeforeAreJoined() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        ProgressFile<State>(url: en).with(State(code: ["a": "en"], solved: ["a"]))
        ProgressFile<State>(url: pt).with(State(code: ["b": "pt"], solved: ["b"], read: ["fim"]))
        #expect(BilingualProgressFile<State>(url: pt).load(orElse: State())
            == State(code: ["b": "pt"], solved: ["a", "b"], read: ["fim"]))
    }

    /// Unmarking a chapter or resetting progress can't come back through the other language's file.
    @Test func whatIsUndoneStaysUndoneAndTheOtherCodeStays() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        ProgressFile<State>(url: en).with(State(code: ["a": "en"], solved: ["a"], read: ["intro"]))
        let file = BilingualProgressFile<State>(url: pt)
        #expect(file.load(orElse: State()).solved == ["a"])
        file.save(State())
        file.flush()
        #expect(try saved(en) == State(code: ["a": "en"]))
        #expect(file.load(orElse: State()) == State())
    }

    @Test func anUnreadableTwinIsLeftAlone() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("{ not json".utf8).write(to: en)
        let file = BilingualProgressFile<State>(url: pt)
        file.save(State(solved: ["a"]))
        file.flush()
        #expect(try String(contentsOf: en, encoding: .utf8) == "{ not json")
        #expect(try saved(pt).solved == ["a"])
    }

    @Test func theAnswerThatWasRightWins() {
        let wrong = SharedProgress.Item(hintsShown: 2, prediction: "b")
        let right = SharedProgress.Item(solved: true, hintsShown: 1, prediction: "c")
        let both = SharedProgress.Item(solved: true, hintsShown: 2, prediction: "c")
        #expect(wrong.union(right) == both && right.union(wrong) == both)
    }
}

private extension ProgressFile {
    func with(_ state: State) {
        save(state)
        flush()
    }
}
