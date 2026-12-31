import Foundation
import LearnCore
import PieceCore
import Testing
@testable import BrowserUI
@testable import DatabaseUI
@testable import EditorUI
@testable import PieceUI
@testable import TCPUI

/// In My pieces, the lab uses the last version of each piece that passed every test, not the code
/// in the editor. Before, it was enough for the piece to have passed once: after that the lab ran
/// whatever was in the editor, and editing the piece broke the lab halfway.
@MainActor
struct LabPiecesTests {
    /// `-test solution` in the lab: the solutions as the learner's pieces and My pieces on, with
    /// progress in a temporary file.
    static func withSolutions<T>(_ make: (LaunchOptions) throws -> T) throws -> T {
        let suite = NSTemporaryDirectory() + "LabPiecesTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("solution", forKey: "test")
        return try make(LaunchOptions(defaults: defaults))
    }

    /// Runs the piece's tests with `code` along the same path as the checkpoint screen.
    private static func run(_ code: String, in session: CheckpointSession) async throws {
        session.code = code
        session.runTests()
        // No wall-clock deadline: with every suite on the machine the run just takes longer, and
        // what cuts off an endless loop is the runner's Watchdog.
        while session.running { try await Task.sleep(for: .milliseconds(50)) }
    }

    private static func labCode(_ id: String, _ pieces: [MinePiece]) -> String? {
        pieces.first { $0.file.name == id }?.file.code
    }

    /// Solving, breaking in the editor and solving another way, on a piece of the course.
    private static func breakAndFix(_ course: any PieceCourse, piece id: String? = nil, lab: () -> [MinePiece]) async throws {
        let piece = try #require(course.allCheckpoints.first { id == nil || $0.id == id })
        let session = CheckpointSession(checkpoint: piece, app: course)

        try await run(piece.solution, in: session)
        #expect(session.allPassed)
        #expect(labCode(piece.id, lab()) == piece.solution)

        // The starter code compiles and fails: the lab keeps the version that passed.
        try await run(piece.starter, in: session)
        #expect(!session.allPassed, "\(piece.id): the starting code passed the tests")
        #expect(course.progress.progress(piece.id).code == piece.starter)
        #expect(labCode(piece.id, lab()) == piece.solution, "\(piece.id): the lab took the code that fails")
        #expect(course.progress.progress(piece.id).solved)

        // Another version that passes replaces the previous one.
        let other = piece.solution + "\n// outra versão\n"
        try await run(other, in: session)
        #expect(session.allPassed)
        #expect(labCode(piece.id, lab()) == other)
    }

    @Test func databaseLabKeepsTheLastPassingVersion() async throws {
        let model = try Self.withSolutions {
            try DatabaseUI.CourseModel(language: .en, route: "pocket", launch: $0, study: .none(.database))
        }
        try await Self.breakAndFix(model) { model.lab.minePieces }
    }

    @Test func browserLabKeepsTheLastPassingVersion() async throws {
        let model = try Self.withSolutions {
            try BrowserUI.CourseModel(language: .pt, route: "pocket", launch: $0, study: .none(.browser))
        }
        try await Self.breakAndFix(model) { model.lab.minePieces }
    }

    @Test func editorLabKeepsTheLastPassingVersion() async throws {
        let model = try Self.withSolutions {
            try EditorUI.CourseModel(language: .en, route: "pocket", launch: $0, study: .none(.editor))
        }
        try await Self.breakAndFix(model) { model.lab.minePieces }
    }

    @Test func networkKeepsTheLastPassingVersion() async throws {
        let model = try Self.withSolutions {
            try TCPUI.CourseModel(language: .en, route: "network", launch: $0, study: .none(.tcp))
        }
        let first = try #require(model.book.checkpoints.first)
        try await Self.breakAndFix(model, piece: first.id) { model.lab.mine }
        #expect(model.lab.files.contains { $0.name == first.id })
        #expect(model.lab.isMine(try #require(first.pieces.first)))
    }

    /// Progress from before `passingCode`: a solved piece goes into the lab if the saved code
    /// passes now; if it doesn't, the reference stays until it passes again.
    @Test func solvedPiecesFromOldProgressAreConfirmedByTheirTests() async throws {
        let model = try Self.withSolutions {
            try DatabaseUI.CourseModel(language: .en, route: "pocket", launch: $0, study: .none(.database))
        }
        let checkpoints = model.allCheckpoints
        let passes = try #require(checkpoints.first)
        let fails = checkpoints[1]
        model.progress.update(passes.id) { $0.passingCode = nil }
        model.progress.update(fails.id) {
            $0.code = fails.starter
            $0.passingCode = nil
        }
        #expect(model.progress.progress(passes.id).needsPassingCheck)
        #expect(Self.labCode(passes.id, model.minePieces) == nil, "without checking, nothing goes in")

        #expect(await model.confirmSolvedPieces())
        #expect(Self.labCode(passes.id, model.minePieces) == passes.solution)
        #expect(Self.labCode(fails.id, model.minePieces) == nil)
        #expect(model.progress.progress(fails.id).solved, "the piece stays solved in the progress")
        #expect(await model.confirmSolvedPieces() == false, "the one that passed does not run again")
    }

    /// Solving in Portuguese and opening Challenges in English: the screen said no piece had passed.
    @Test func challengesSayWhereThePiecesSolvedInTheOtherLanguageAre() throws {
        let model = try Self.withSolutions {
            try TCPUI.CourseModel(language: .en, route: "challenges", launch: $0, study: .none(.tcp))
        }
        let pieces = model.allCheckpoints.filter { $0.part == "tcp" }
        for piece in pieces { model.progress.update(piece.id) { $0 = CheckpointProgress() } }
        for piece in pieces.suffix(2) { model.progress.update(piece.id) { $0.solved = true } }
        #expect(model.ownership(of: pieces) == (0, 2))
        #expect(ChallengesView.note(mine: [], elsewhere: 2, .en).hasPrefix("The 2 pieces you solved are saved in Portuguese"))
        #expect(ChallengesView.note(mine: [], elsewhere: 1, .pt).hasPrefix("A peça que você resolveu está guardada em inglês"))
        #expect(LabPieces.note(mine: [], of: 16, elsewhere: 8, split: "2 in the stack, 5 in HTTP, 1 optional", lab: "the network", .en)
            .hasPrefix("The 8 pieces you solved (2 in the stack, 5 in HTTP, 1 optional) are saved in Portuguese"))
        // The challenges beaten over there only go into the sentence when there are some.
        for language in AppLanguage.allCases {
            let clause = language.t("the challenges you won", "os desafios que venceu")
            #expect(!ChallengesView.note(mine: [], elsewhere: 2, language).contains(clause))
            #expect(ChallengesView.note(mine: [], elsewhere: 2, wonElsewhere: true, language).contains(clause))
        }
        #expect(ChallengesView.note(mine: [], elsewhere: 0, .en).hasPrefix("None of your pieces passes"))
        #expect(ChallengesView.note(mine: ["TCPSender"], elsewhere: 1, .en).hasSuffix("One more is saved in Portuguese: switch the app back to use it."))
    }
}
