import Foundation
import LearnCore
import Testing
@testable import TCPCore
@testable import TCPUI

/// The connection figures against the pocket network and the reference pieces.

private func simulate(_ scenario: String) async throws -> Simulation {
    let runner = NetworkRunner(sources: try StackSources.load(from: StackSources.resourceDirectory))
    guard case .finished(let sim) = await runner.run(scenario: scenario, files: []) else { throw CancellationError() }
    return sim
}

@Test func normalOpeningIsTheHandshakeScenario() async throws {
    let sim = try await simulate("handshake"), opening = Opening.of(.normal)
    let sent = sim.events.filter { $0.kind == .send && ["ana", "web"].contains($0.node ?? "") && $0.frame.flatMap { sim.frames[$0].tcp } != nil }
    #expect(sent.count == opening.segments.count)
    for (event, shown) in zip(sent, opening.segments) {
        let tcp = try #require(event.frame.flatMap { sim.frames[$0].tcp })
        #expect(event.t == shown.sent && (event.node == "ana") == shown.fromAna)
        #expect(Set(tcp.flags) == Set(shown.flags.split(separator: "+").map(String.init)))
        #expect(tcp.relSeq == shown.seq && tcp.relAck == shown.ack && tcp.len == shown.bytes)
    }
    let arrivals = sim.events.filter { $0.kind == .arrive && ["ana", "web"].contains($0.node ?? "") && $0.ignored != true && $0.frame.flatMap { sim.frames[$0].tcp } != nil }
    #expect(arrivals.map(\.t).sorted() == opening.segments.compactMap(\.arrival).sorted())
    for moment in opening.moments {
        let event = try #require(sim.events.last { $0.t <= moment.time }), states = sim.connections(after: event)
        #expect(states.first { $0.node == "ana" }?.state == moment.ana, "\(moment.time) ms")
        #expect(states.first { $0.node == "web" }?.state ?? "LISTEN" == moment.web, "\(moment.time) ms")
    }
}

private struct Sent: Codable, Hashable {
    let t: Int, ana: Bool, flags: String, seq: Int, ack: Int?
}

/// Two ends built with the course's `TCPSender` and `TCPReceiver`, with a 21 ms one-way trip and an
/// RTO of 1,000.
@Test(arguments: [(Opening.Case.synLost, 1), (.replyLost, 2)])
func lostOpeningsRepairThemselvesLikeThePieces(chosen: Opening.Case, lost: Int) throws {
    let real: [Sent] = try StackScript().run("""
    const log = [], flying = [];
    let now = 0, count = 0, client, server;
    class End {
      constructor(ana, isn) {
        this.ana = ana; this.isn = isn;
        this.outbound = new ByteStream(1000); this.inbound = new ByteStream(32000);
        this.receiver = new TCPReceiver(new Reassembler(this.inbound), this.inbound);
        this.sender = new TCPSender(this.outbound, isn, 1000);
        this.transmit = m => {
          const r = this.receiver.send(), other = this.ana ? server : client;
          const flags = [m.SYN && 'SYN', r.ackno !== null && 'ACK', m.FIN && 'FIN'].filter(Boolean).join('+');
          log.push({ t: now, ana: this.ana, flags, seq: unwrap(m.seqno, isn, 0), ack: r.ackno === null ? null : unwrap(r.ackno, other.isn, 0) });
          this.spoke = true;
          if (++count !== \(lost)) flying.push({ at: now + 21, to: other, m, r });
        };
      }
      receive(m, r) {
        this.receiver.receive(m);
        this.sender.receive(r);
        this.spoke = false;
        if (!this.ana || this.receiver.send().ackno !== null) this.sender.push(this.transmit);
        if ((m.SYN || m.FIN || m.payload.length) && !this.spoke) this.transmit(this.sender.makeEmptyMessage());
      }
    }
    client = new End(true, 90);
    server = new End(false, 5000);
    client.sender.push(client.transmit);
    let open = false;
    for (now = 0; now <= 1200; now++) {
      if (now > 0) { client.sender.tick(1, client.transmit); if (open) server.sender.tick(1, server.transmit); }
      while (flying.length && flying[0].at <= now) { const { to, m, r } = flying.shift(); if (to === server) open = true; to.receive(m, r); }
    }
    return log;
    """)
    let shown = Opening.of(chosen).segments.map { Sent(t: $0.sent, ana: $0.fromAna, flags: $0.flags, seq: $0.seq, ack: $0.ack) }
    #expect(real == shown)
}

@Test func openingsAreToldStepByStep() {
    for chosen in Opening.Case.allCases {
        let opening = Opening.of(chosen)
        for lang in AppLanguage.allCases { #expect(Opening.notes(chosen, lang).count == opening.moments.count) }
        // Every step has something that happens at that instant, and nothing is left without a step.
        let instants = Set(opening.segments.flatMap { [$0.sent, $0.arrival].compactMap(\.self) })
        #expect(instants == Set(opening.moments.map(\.time)))
    }
    // Figure 8 of RFC 9293: old SYN 90, 300/91, RST 91, 100, 400/101 and 101/401.
    #expect(Opening.of(.oldSYN).segments.map(\.seq) == [90, 100, 300, 91, 400, 101] && Opening.of(.oldSYN).segments.map(\.ack) == [nil, nil, 91, nil, 101, 401])
}

@Test func acksJumpWhenTheHoleCloses() {
    var end = ReceivingEnd(capacity: 4000), seen: [[Int]] = []
    for seq in [1, 2001, 1001, 4001] {
        end.absorb(seq, length: 1000)
        seen.append([end.ack, end.window, end.pending.reduce(0) { $0 + $1.count }])
    }
    #expect(seen == [[1001, 3000, 0], [1001, 3000, 1000], [3001, 1000, 0], [3001, 1000, 0]])
}

@Test func wrapFigureCountsLikeThePiece() async throws {
    let sim = try await simulate("perda")
    let segments = sim.events.filter { $0.kind == .send && $0.node == "ana" }.compactMap { $0.frame.flatMap { sim.frames[$0].tcp } }
    #expect(Set(segments.compactMap(\.relSeq)).isSuperset(of: [0, 1, 1001, 2001]))
    for segment in segments { #expect(segment.seq == Lap.wire(try #require(segment.relSeq))) }
    #expect(Lap.wire(499) == .max && Lap.wire(500) == 0 && Lap.wire(1001) == Lap.seqno)

    let laps = stride(from: 0.0, through: 2.6, by: 0.05).map { $0 }
    let real: [Int] = try StackScript().run("return \(laps).map(l => Math.floor(unwrap(501, 4294966796, Math.trunc(l * 2 ** 32)) / 2 ** 32));")
    #expect(laps.map { Lap.chosen(checkpoint: $0) } == real)
    #expect(Lap.chosen(checkpoint: 0.49) == 0 && Lap.chosen(checkpoint: 0.51) == 1)
}
