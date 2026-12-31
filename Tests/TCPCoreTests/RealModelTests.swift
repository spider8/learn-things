import Testing
@testable import TCPCore

/// The time until web has everything, counted by hand: 21 ms one way, writes at 0 and 1, delayed ack of 40.
@Test func nagleAndDelayedAcksWaitForEachOther() {
    func run(_ writes: Int, _ nagle: Bool, _ delayed: Bool) -> SmallWrites { SmallWrites(writes: writes, nagle: nagle, delayedAck: delayed) }
    #expect(run(2, false, false).complete == 22 && run(2, false, true).complete == 22)
    #expect(run(2, true, false).complete == 63)
    #expect(run(2, true, true).complete == 103)
    // With six writes Nagle joins five into a single segment, and the time is the same.
    #expect(run(6, false, false).complete == 26 && run(6, false, true).complete == 26)
    #expect(run(6, true, false).complete == 63 && run(6, true, true).complete == 103)
    func outbound(_ run: SmallWrites) -> [Int] { run.segments.filter(\.outbound).map(\.pieces) }
    #expect(outbound(run(6, false, false)) == [1, 1, 1, 1, 1, 1] && outbound(run(6, true, true)) == [1, 5])
    // On their own both save segments; the delayed ack vanishes inside the response.
    #expect([run(6, false, false), run(6, false, true), run(6, true, false), run(6, true, true)].map(\.segments.count) == [12, 7, 4, 4])
    for writes in [2, 6] {
        for nagle in [false, true] {
            for delayed in [false, true] {
                let story = run(writes, nagle, delayed)
                #expect(outbound(story).reduce(0, +) == writes && story.answered == story.complete + SmallWrites.delay)
                #expect(story.moments.map(\.time) == story.moments.map(\.time).sorted())
            }
        }
    }
}

@Test func eachTTLFindsOneMoreRouter() {
    let probes = (1...3).map { RouteProbe(ttl: $0) }
    #expect(probes.map(\.answerer) == [1, 2, 3] && probes.map(\.expired) == [true, true, false])
    #expect(probes.map(\.roundTrip) == [2, 42, 62])
    #expect(probes[2].hops.compactMap(\.ttl) == [3, 2, 1])
    // Extra TTL makes no difference: the destination is the one that answers.
    #expect(RouteProbe(ttl: 64).answerer == 3 && RouteProbe(ttl: 64).roundTrip == 62)
}

@Test func theTranslatorKeepsOnePortPerConversation() {
    typealias Endpoint = AddressTranslator.Endpoint
    let ana = Endpoint("10.0.0.2", 50000), bia = Endpoint("10.0.0.3", 50000), server = Endpoint("198.51.100.10", 80)
    var router = AddressTranslator(address: "203.0.113.5", firstPort: 61001)
    #expect(router.enter(from: server, to: Endpoint("203.0.113.5", 61001)) == nil)
    #expect(router.leave(from: ana, to: server).text == "203.0.113.5:61001" && router.leave(from: bia, to: server).text == "203.0.113.5:61002")
    #expect(router.leave(from: ana, to: server).port == 61001 && router.rows.count == 2)
    #expect(router.enter(from: server, to: Endpoint("203.0.113.5", 61002)) == bia)
    #expect(router.enter(from: Endpoint("192.0.2.77", 4444), to: Endpoint("203.0.113.5", 61001)) == nil)
}
