import LearnCore
import Testing
@testable import TCPCore
@testable import TCPUI

/// O que as figuras das camadas e da conexão mostram, contra o que a rede de bolso faz.

private func simulate(_ scenario: String, _ language: AppLanguage = .en) async throws -> Simulation {
    let runner = NetworkRunner(sources: try StackSources.load(from: StackSources.resourceDirectory))
    guard case .finished(let sim) = await runner.run(scenario: scenario, language: language) else { throw CancellationError() }
    return sim
}

private extension Simulation {
    func sent(by nodes: String...) -> [Frame] {
        events.filter { $0.kind == .send && nodes.contains($0.node ?? "") }.compactMap { $0.frame.map { frames[$0] } }
    }
}

@MainActor @Test(arguments: AppLanguage.allCases)
func envelopesFigureShowsTheFramesOfTheDataSegment(language: AppLanguage) async throws {
    let sim = try await simulate("handshake", language)
    let frames = sim.sent(by: "ana", "r1").filter { $0.tcp?.len == 24 }
    #expect(frames.count == LayersFigures.hops.count)
    for (frame, hop) in zip(frames, LayersFigures.hops) {
        #expect(frame.src == hop.fromMAC && frame.dst == hop.toMAC && frame.type == "ipv4")
        #expect(sim.topology.owner(ofMAC: hop.fromMAC)?.name == hop.from && sim.topology.owner(ofMAC: hop.toMAC)?.name == hop.to)
        #expect(frame.ip?.ttl == hop.ttl && frame.ip?.src == "10.0.0.2" && frame.ip?.dst == "192.168.7.10")
        #expect(frame.tcp?.srcPort == 50000 && frame.tcp?.dstPort == 80)
        #expect(frame.tcp?.preview == LayersFigures.data(language))
    }
}
