import LearnCore
import PieceCore
import Testing
@testable import TCPCore

/// The numbers of the Gargalo scenario that the chapter and the `CongestionControl` piece cite.
private let sources = try! StackSources.load(from: StackSources.resourceDirectory)
private let runner = NetworkRunner(sources: sources)

private func bottleneck(_ files: [SourceFile] = []) async throws -> Simulation {
    guard case .finished(let sim) = await runner.run(scenario: "gargalo", files: files) else {
        throw NotFinished()
    }
    return sim
}

private struct NotFinished: Error {}

private func congestionControl() throws -> SourceFile {
    let book = try CheckpointBook.load(from: StackSources.resourceDirectory, sources: sources, part: .beyond)
    return SourceFile(name: "congestion", code: try #require(book.checkpoint(id: "congestion")).solution)
}

private extension Simulation {
    /// When each segment with data goes onto the wire, leaving a node.
    func dataSent(by node: String, on link: String) -> [Int] {
        events.filter { $0.kind == .send && $0.node == node && $0.link == link && ($0.frame.flatMap { frames[$0].tcp?.len } ?? 0) > 0 }.map(\.t)
    }

    var drops: [NetEvent] { events.filter { $0.kind == .drop } }
}

@Test func withoutACongestionWindowTheQueueOverflows() async throws {
    let sim = try await bottleneck()
    #expect(sim.status == .ok && sim.endedAt == 22_073)
    #expect(sim.dataSent(by: "ana", on: "lan").filter { $0 < 100 }.count == 32)
    #expect(sim.drops.count == 21 && sim.drops.allSatisfy { $0.t == 86 && $0.link == "wan" && $0.reason == "queue full" })
    // What lost its place goes out again later, one per RTO: 40 segments and the 21 copies.
    #expect(sim.dataSent(by: "ana", on: "lan").count == 61)
}

@Test func theCongestionWindowOfTheStudentFillsThePathInstead() async throws {
    let sim = try await bottleneck([congestionControl()])
    #expect(sim.status == .ok && sim.endedAt == 5_483)
    #expect(sim.dataSent(by: "ana", on: "lan").filter { $0 < 100 }.count == 10)
    #expect(sim.drops.count == 5)
}

/// The link carries one frame every 4 ms: 40 segments keep it busy for 160 ms.
@Test func theBottleneckTakesOneFrameEveryFourMilliseconds() async throws {
    for files in [[], [try congestionControl()]] {
        let sim = try await bottleneck(files)
        let dropped = Set(sim.drops.compactMap(\.frame))
        let leaving = sim.events.filter { $0.kind == .send && $0.node == "r1" && $0.link == "wan" && !dropped.contains($0.frame ?? -1) }.map(\.t)
        for (a, b) in zip(leaving, leaving.dropFirst()) { #expect(b - a >= 4) }
    }
}

/// Outside Gargalo nothing changes for whoever wrote the piece: the initial window already covers
/// the short scenarios.
@Test(arguments: ["handshake", "perda", "janela", "roteamento"])
func theOtherScenariosKeepTheirClock(scenario: String) async throws {
    guard case .finished(let plain) = await runner.run(scenario: scenario),
          case .finished(let own) = await runner.run(scenario: scenario, files: [try congestionControl()]) else { throw NotFinished() }
    #expect(plain.endedAt == own.endedAt && plain.frames.count == own.frames.count)
}
