import Foundation
import LearnCore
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

/// O que os textos e as barras da figura dizem de cada perda, com o modelo que o `ExchangeTests` confere.
@Test func lossFigureOffersTheCasesOfTheText() {
    func ends(_ loss: LossFigures.Loss) -> [Int] { Exchange.Recovery.allCases.map { Exchange(LossFigures.recovery(loss, $0)).end } }
    #expect(ends(.none) == [54, 54, 54] && ends(.second) == [1084, 92, 92] && ends(.two) == [2126, 136, 96])
    #expect(ends(.last) == [1094, 1094, 1094] && ends(.ack) == [54, 54, 54] && ends(.first) == [1042, 90, 90])
}

@Test func middleLossIsLikeTheTextSays() async throws {
    let sim = try await simulate("perda")
    let drop = try #require(sim.events.first { $0.kind == .drop })
    #expect(drop.link == "wan" && drop.frame.flatMap { sim.frames[$0].tcp?.relSeq } == 1001)
    let resent = sim.events.filter { e in e.kind == .send && e.node == "ana" && e.frame.flatMap { sim.frames[$0].tcp?.retransmit } == true }
    #expect(resent.map(\.t) == [1126])
    let repeated = sim.events.filter { e in e.kind == .arrive && e.node == "ana" && e.frame.flatMap { sim.frames[$0].tcp?.relAck } == 1001 }
    #expect(repeated.map(\.t) == [126, 126])
}

/// Os passos de cada conversa cobrem todos os momentos, na ordem, e toda nota diz alguma coisa.
@MainActor
@Test func exchangeStoriesCoverEveryMoment() {
    var setups = LossFigures.Loss.allCases.flatMap { loss in Exchange.Recovery.allCases.map { LossFigures.recovery(loss, $0) } }
    setups += [1000, 4000, 10_000].flatMap { window in [10, 42, 200].map { WindowFigures.sliding(window: window, roundTrip: $0) } }
    setups += [WindowFigures.sliding(window: 4000, roundTrip: 42, lost: [1]), .fullWindow]
    for setup in setups {
        let exchange = Exchange(setup)
        for beats in [exchange.beats(), exchange.beats(splitting: true)] {
            #expect(beats == beats.sorted() && Set(beats).count == beats.count && beats.last == exchange.moments.count - 1)
            for lang in AppLanguage.allCases {
                #expect(ExchangeStory(exchange, beats: beats, lang: lang).notes.allSatisfy { !$0.isEmpty })
            }
        }
    }
    #expect(WindowFigures.ceiling(window: 32_000, roundTrip: 42).rounded() == 762)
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
    // 1 + 2 + 4 + … + 256 s: depois da oitava repetição, a espera seguinte acaba com a conexão.
    let long = BackoffStep.schedule(from: 0, rto: 1000, count: 10)
    #expect(long[9].time == 511_000 && BackoffStep.givesUp == 511)
}
