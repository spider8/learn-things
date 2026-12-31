import Foundation
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import Testing
@testable import TCPCore
@testable import TCPUI

/// The badge and counter of the Challenges apply to the current pieces: a piece that changes after
/// the win calls for a new run.
@MainActor
struct ChallengeBoardTests {
    let resources = StackSources.resourceDirectory
    let file = FileManager.default.temporaryDirectory.appending(path: "desafios-\(UUID().uuidString)/progresso.json")

    private struct Course {
        let board: ChallengeBoard
        let progress: PieceProgressStore
        let sender: Checkpoint
        let requestLine: Checkpoint
    }

    private func course() throws -> Course {
        let sources = try StackSources.load(from: resources)
        let runner = NetworkRunner(sources: sources)
        let book = try CheckpointBook.load(from: resources, sources: sources, language: .pt)
        let http = try CheckpointBook.load(from: resources, sources: sources, part: .http, language: .pt)
        let progress = PieceProgressStore(url: file, defaults: PieceProgressStore.tcpDefaults)
        let lab = NetworkLab(
            runner: runner, books: [book, http], scenarios: [:],
            challenges: try Challenge.loadAll(from: resources, language: .pt),
            progress: progress, language: .pt, launch: LaunchOptions(defaults: UserDefaults(suiteName: NSTemporaryDirectory() + UUID().uuidString)!)
        )
        return Course(
            board: ChallengeBoard(runner: runner, lab: lab, progress: progress, language: .pt),
            progress: progress, sender: try #require(book.checkpoint(id: "sender")),
            requestLine: try #require(http.checkpoints.first)
        )
    }

    @Test func aChangedPieceRunsItsChallengesAgain() async throws {
        let c = try course()
        let challenge = try #require(c.board.challenges.first { $0.id == "desafio-perdas" })
        c.progress.update("sender") { $0.passingCode = c.sender.solution }
        await c.board.run(challenge)
        #expect(c.board.won(challenge))
        #expect(c.board.wonCount == 1)

        // An RTO that never goes back to the initial value misses the deadline.
        let slow = c.sender.solution.replacingOccurrences(of: "    this.rto = this.initialRTO;\n", with: "")
        #expect(slow != c.sender.solution)
        c.progress.update("sender") { $0.passingCode = slow }
        #expect(!c.board.won(challenge))
        #expect(c.board.outcome(challenge) == nil)

        await c.board.refresh()
        #expect(c.board.outcome(challenge)?.passed == false)
        #expect(!c.board.won(challenge))

        c.progress.update("sender") { $0.passingCode = c.sender.solution }
        await c.board.refresh()
        #expect(c.board.won(challenge))
    }

    @Test func aWinIsKeptAcrossSessionsWithTheSamePieces() async throws {
        let first = try course()
        let challenge = try #require(first.board.challenges.first)
        first.progress.update("sender") { $0.passingCode = first.sender.solution }
        await first.board.run(challenge)
        first.progress.flush()

        let second = try course()
        #expect(second.board.won(challenge))
        await second.board.refresh()
        #expect(second.board.outcome(challenge) == nil, "nothing changed, nothing runs again")

        second.progress.update("sender") { $0.passingCode = second.sender.solution + "\n// outra" }
        #expect(!second.board.won(challenge))
    }

    /// The challenges don't go through HTTP: an HTTP piece doesn't enter the run or count as a win.
    @Test func anHTTPPieceDoesNotCount() async throws {
        let c = try course()
        let challenge = try #require(c.board.challenges.first)
        let before = c.board.piecesVersion
        c.progress.update(c.requestLine.id) { $0.passingCode = c.requestLine.solution }
        #expect(c.board.piecesVersion == before)
        await c.board.run(challenge)
        #expect(!c.board.ranWithMine.contains(challenge.id))
        #expect(!c.board.won(challenge))
    }

    /// A win saved before `challengePieces`: it counts until the screen checks with the current pieces.
    @Test func anOldWinIsCheckedOnce() async throws {
        let c = try course()
        let challenge = try #require(c.board.challenges.first)
        c.progress.update("sender") { $0.passingCode = c.sender.solution }
        c.progress.setExtra("challenges", .array([.string(challenge.id)]))
        #expect(c.board.won(challenge))
        await c.board.refresh()
        #expect(c.board.outcome(challenge)?.passed == true)
        #expect(c.board.won(challenge))
    }
}
