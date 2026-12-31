import LearnCore
import PieceCore
import TCPCore
import Testing
@testable import PieceUI
@testable import TCPUI

/// The full path as the screen runs it: which pieces it takes, what is on screen at each step, and what
/// it says when a piece fails.
@MainActor struct PathLabTests {
    private static func model(_ language: AppLanguage = .en) throws -> TCPUI.CourseModel {
        try LabPiecesTests.withSolutions {
            try TCPUI.CourseModel(language: language, route: "path", launch: $0, study: .none(.tcp))
        }
    }

    @Test func everyScenarioReachesItsOutcomeOnTheStudentsPieces() async throws {
        let model = try Self.model(), lab = model.pathLab
        #expect(model.route == .path && model.lab.myPieces)
        for part in [Part.driver, .wire, .tcp, .http] {
            #expect(model.book(part).checkpoints.allSatisfy { piece in lab.files.contains { $0.name == piece.id } }, "\(part)")
        }
        #expect(!lab.files.contains { $0.name == CourseModel.congestion })
        for scenario in PathScenario.allCases {
            lab.scenario = scenario
            await lab.loadIfStale()
            #expect(lab.problem == nil, "\(scenario)")
            #expect(lab.run?.ok == true && lab.run?.crash == nil, "\(scenario)")
            #expect(lab.player.count == lab.run?.events.count && lab.player.step == 0)
            lab.player.go(.max)
            #expect(lab.player.atEnd && lab.decoded != nil)
        }
    }

    @Test func theFrameFollowsTheStepUntilOneIsPicked() async throws {
        let lab = try Self.model().pathLab
        await lab.loadIfStale()
        let run = try #require(lab.run)
        let withFrame = try #require(run.events.firstIndex { $0.frame != nil })
        lab.player.go(withFrame)
        #expect(lab.frame == run.events[withFrame].frame)
        lab.pickedFrame = run.frames.count - 1
        #expect(lab.frame == run.frames.count - 1)
        lab.player.go(withFrame + 1)
        #expect(lab.pickedFrame == nil)
    }

    @Test func aFaultRunsThePathAgain() async throws {
        let lab = try Self.model().pathLab
        await lab.loadIfStale()
        let before = lab.key, clean = try #require(lab.run)
        lab.player.go(5)
        lab.faults = [.flip]
        #expect(lab.key != before)
        await lab.loadIfStale()
        #expect(lab.player.step == 0)
        #expect(lab.run?.counters.refused ?? 0 > clean.counters.refused)
    }

    @Test(arguments: ["ring", "transmit", "poll", "dns", "tcpbytes"])
    func aPieceLeadsToTheFullPath(id: String) throws {
        let model = try Self.model()
        model.route = .overview
        let piece = try #require(model.allCheckpoints.first { $0.id == id })
        try #require(model.extraAction(for: piece)).perform()
        #expect(model.route == .path)
    }
}
