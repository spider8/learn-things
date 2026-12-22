import Foundation
import Testing
@testable import TCPCore
@testable import TCPUI

/// As figuras de perda e janela: cada passo delas acontece na rede de bolso, no mesmo milissegundo.

private func simulate(_ scenario: String) async throws -> Simulation {
    let runner = NetworkRunner(sources: try StackSources.load(from: StackSources.resourceDirectory))
    guard case .finished(let sim) = await runner.run(scenario: scenario, files: []) else {
        throw CocoaError(.featureUnsupported)
    }
    return sim
}

private extension Simulation {
    /// Os eventos da rede que são este passo da figura.
    func matches(_ step: WireStep) -> [NetEvent] {
        events.filter { e in
            guard e.t == step.time, let tcp = e.frame.flatMap({ frames[$0].tcp }) else { return false }
            switch step.message {
            case .synack(let window):
                return e.kind == .send && e.node == "web" && tcp.kind == .synack && tcp.window == window
            case .bytes(let range, let fin):
                return e.kind == .send && e.node == "ana" && tcp.relSeq == range.lowerBound && tcp.len == range.count
                    && tcp.flags.contains("FIN") == fin && tcp.retransmit == step.retransmit
            case .ack(let number, let window):
                return e.kind == (step.arriving ? .arrive : .send) && e.node == (step.arriving ? "ana" : "web")
                    && tcp.kind == .ack && tcp.relAck == number && (window == nil || tcp.window == window)
            case .read:
                return false
            }
        }
    }

    /// Bytes que a aplicação de web já leu ao fim do milissegundo `t`.
    func popped(at t: Int) -> Int? {
        events.last { $0.t <= t }.flatMap { connections(after: $0).first { $0.node == "web" }?.receiver.popped }
    }
}

@Test(arguments: [("janela", WireStep.windowFills), ("perda", WireStep.lossRecovery), ("janela", WireStep.windowProbe)])
func lossFiguresHappenInTheNetwork(scenario: String, steps: [WireStep]) async throws {
    let sim = try await simulate(scenario)
    for step in steps {
        if case .read(let count) = step.message {
            #expect(try #require(sim.popped(at: step.time)) - (sim.popped(at: step.time - 1) ?? 0) == count, "\(step.time) ms")
        } else {
            let twins = steps.filter { $0.time == step.time && $0.message == step.message }.count
            #expect(sim.matches(step).count == twins, "\(step.time) ms: \(step.message)")
        }
    }
    // Entre o primeiro passo e o último, nenhum segmento das duas pontas fica fora da figura.
    let span = steps[0].time...steps[steps.count - 1].time
    let sent = sim.events.filter { e in
        e.kind == .send && e.node == "ana" && span.contains(e.t) && e.frame.flatMap { sim.frames[$0].tcp }.map { $0.len > 0 } == true
    }
    let drawn = steps.filter { if case .bytes = $0.message { true } else { false } }
    #expect(sent.map(\.t) == drawn.map(\.time))
}

@Test func lossFigureDropsTheMiddleSegment() async throws {
    let sim = try await simulate("perda")
    let drop = try #require(sim.events.first { $0.kind == .drop })
    #expect(drop.t == 95 && drop.link == "wan")
    #expect(drop.frame.flatMap { sim.frames[$0].tcp?.relSeq } == 1001)
}

@Test func probeSilenceIsRealAndTheReaderWorksThroughIt() async throws {
    let sim = try await simulate("janela")
    for t in WireStep.laterReads {
        #expect(try #require(sim.popped(at: t)) - (sim.popped(at: t - 1) ?? 0) == 500, "\(t) ms")
    }
    let atAna = sim.events.filter { $0.node == "ana" && $0.frame != nil && $0.ignored != true }.map(\.t)
    let silence = WireStep.probeSilence
    #expect(atAna.contains(silence.lowerBound) && atAna.contains(silence.upperBound) && atAna.contains(1252))
    #expect(!atAna.contains { $0 > silence.lowerBound && $0 < silence.upperBound })
}

@Test func backoffFigureDoublesLikeTheSender() async throws {
    #expect(BackoffStep.routing.map(\.time) == [50, 1050, 3050, 7050])
    let sim = try await simulate("roteamento")
    let retries = sim.events.filter { e in
        e.kind == .send && e.node == "ana" && e.frame.flatMap { sim.frames[$0].tcp }.map { $0.kind == .syn && $0.retransmit } == true
    }
    #expect(retries.map(\.t) == BackoffStep.routing[1...2].map(\.time))
    let last = try #require(retries.last)
    let timer = sim.connections(after: last).first { $0.node == "ana" }?.sender.timer
    #expect(timer?.deadline == Double(BackoffStep.routing[3].time))
    #expect(sim.endedAt < BackoffStep.routing[3].time)
}
