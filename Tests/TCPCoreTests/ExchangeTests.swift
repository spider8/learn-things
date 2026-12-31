import Foundation
import Testing
@testable import TCPCore
@testable import TCPUI

/// The figures' `Exchange` against the reference `TCPSender` and `TCPReceiver`, at the same millisecond.

private struct Wire: Codable, Hashable {
    var t: Int
    var out: Bool
    var seq = 0
    var len = 0
    var fin = false
    var ack = 0
    var window = 0
}

private func reference(_ setup: Exchange.Setup, until end: Int) throws -> [Wire] {
    let script = try StackScript(edit: setup.probes ? nil : ("Math.max(this.window, 1)", "this.window"))
    let reader = if case .slow(let chunk, let every) = setup.reader { "{ chunk: \(chunk), every: \(every) }" } else { "null" }
    return try script.run("""
    const reader = \(reader), log = [], flying = [], isn = 7000;
    const outbound = new ByteStream(1e6), inbound = new ByteStream(\(setup.capacity));
    const receiver = new TCPReceiver(new Reassembler(inbound), inbound);
    const sender = new TCPSender(outbound, isn, \(setup.rto));
    sender.push(m => receiver.receive(m));
    sender.receive(receiver.send());
    let now = 0, written = 0, lastRead = -Infinity;
    const lost = new Set(\(setup.lost.sorted())), lostAcks = new Set(\(setup.lostAcks.sorted()));
    const send = m => {
      const seq = unwrap(m.seqno, isn, 0);
      log.push({ t: now, out: true, seq, len: m.payload.length, fin: m.FIN, ack: 0, window: 0 });
      if (!lost.delete(seq)) flying.push({ at: now + \(setup.delay), m });
    };
    const reply = () => {
      const r = receiver.send(), ack = unwrap(r.ackno, isn, 0);
      log.push({ t: now, out: false, seq: 0, len: 0, fin: false, ack, window: r.windowSize });
      if (!lostAcks.has(ack)) flying.push({ at: now + \(setup.delay), r });
    };
    for (now = 0; now <= \(end); now++) {
      if (now > 0) sender.tick(1, send);
      while (flying.length && flying[0].at <= now) {
        const { m, r } = flying.shift();
        if (r) { sender.receive(r); sender.push(send); continue; }
        receiver.receive(m);
        if (!reader) inbound.pop(inbound.bytesBuffered());
        reply();
      }
      if (written < \(setup.bytes) && (\(setup.pace) === 0 || now % \(max(setup.pace, 1)) === 0)) {
        const count = \(setup.pace) === 0 ? \(setup.bytes) : Math.min(1000, \(setup.bytes) - written);
        outbound.push('x'.repeat(count));
        written += count;
        if (\(setup.fin) && written === \(setup.bytes)) outbound.close();
      }
      sender.push(send);
      if (reader && inbound.bytesBuffered() && now - lastRead >= reader.every) {
        const shut = receiver.send().windowSize === 0;
        inbound.pop(reader.chunk);
        lastRead = now;
        if (shut && \(setup.announces)) reply();
      }
    }
    return log;
    """)
}

private func wire(_ exchange: Exchange) -> [Wire] {
    exchange.packets.filter { !$0.opening }.map {
        $0.outbound ? Wire(t: $0.sent, out: true, seq: $0.seq, len: $0.length, fin: $0.fin) : Wire(t: $0.sent, out: false, ack: $0.ack, window: $0.window)
    }
}

private func setup(_ change: (inout Exchange.Setup) -> Void) -> Exchange.Setup {
    var setup = Exchange.Setup()
    change(&setup)
    return setup
}

private let recoveries: [(lost: Set<Int>, acks: Set<Int>, timeout: Int, duplicates: Int, sack: Int)] = [
    ([], [], 54, 54, 54), ([1], [], 1042, 90, 90), ([1001], [], 1084, 92, 92),
    ([1001, 3001], [], 2126, 136, 96), ([6001], [], 1094, 1094, 1094), ([], [1001], 54, 54, 54),
]

@Test func lossRecoveryEndsWhenTheFigureSays() throws {
    for row in recoveries {
        for (recovery, end) in [(Exchange.Recovery.timeout, row.timeout), (.duplicates, row.duplicates), (.sack, row.sack)] {
            let setup = setup { $0.lost = row.lost; $0.lostAcks = row.acks; $0.recovery = recovery }
            let exchange = Exchange(setup)
            #expect(exchange.end == end, "perdeu \(row.lost) \(row.acks), \(recovery)")
            #expect(exchange.moments.last?.acked == 7001 && !exchange.stuck)
            if recovery == .timeout { #expect(try wire(exchange) == reference(setup, until: end)) }
        }
    }
}

@Test func windowsMoveLikeThePieces() throws {
    for window in [1000, 2000, 4000, 7000, 10000] {
        for delay in [5, 21, 100] {
            for lost in [Set<Int>(), [1], [2001], [9001]] {
                let setup = setup { $0.bytes = 10_000; $0.pace = 1; $0.capacity = window; $0.delay = delay; $0.lost = lost }
                let exchange = Exchange(setup)
                #expect(try wire(exchange) == reference(setup, until: exchange.end), "janela \(window), ida \(delay), perdeu \(lost)")
                for moment in exchange.moments {
                    #expect(moment.next <= moment.acked + window && moment.acked <= moment.next)
                }
            }
        }
    }
}

@Test func slowReadersFillTheQueueLikeThePieces() throws {
    for capacity in [1000, 2000, 4000] {
        for every in [100, 250, 500] {
            for (announces, probes) in [(false, true), (true, true), (true, false), (false, false)] {
                let setup = setup {
                    $0.bytes = 6000; $0.pace = 0; $0.capacity = capacity; $0.fin = true
                    $0.reader = .slow(chunk: 500, every: every); $0.announces = announces; $0.probes = probes
                }
                let exchange = Exchange(setup)
                #expect(try wire(exchange) == reference(setup, until: exchange.moments.last!.time), "\(setup)")
                // Without a notice and without a probe, both ends wait forever.
                #expect(exchange.stuck == (!announces && !probes), "\(setup)")
            }
        }
    }
}

/// The full window figure is the Janela cheia scenario, from the SYN+ACK to the last read.
@Test func fullWindowFigureIsTheScenario() async throws {
    let runner = NetworkRunner(sources: try StackSources.load(from: StackSources.resourceDirectory))
    guard case .finished(let sim) = await runner.run(scenario: "janela", files: []) else { throw CancellationError() }
    let exchange = Exchange(.fullWindow)
    let ends: [String: Bool] = ["ana": true, "web": false]
    let sent = sim.events.compactMap { event -> Wire? in
        guard event.kind == .send, let out = ends[event.node ?? ""], let tcp = event.frame.flatMap({ sim.frames[$0].tcp }),
              tcp.kind != .syn, tcp.kind != .synack, event.t < 3105 else { return nil }
        return out ? Wire(t: event.t, out: true, seq: tcp.relSeq!, len: tcp.len, fin: tcp.flags.contains("FIN"))
            : Wire(t: event.t, out: false, ack: tcp.relAck!, window: tcp.window)
    }
    #expect(wire(exchange) == sent)
    #expect(exchange.packets[0].opening && exchange.packets[0].sent == 63 && exchange.packets[0].window == 2000)
    #expect(exchange.moments.last?.time == 3105 && exchange.moments.last?.popped == 6000)
    #expect(exchange.silence == 252...1210)
    var announced = Exchange.Setup.fullWindow
    announced.announces = true
    let shown = Exchange(announced)
    // The notice alone barely shortens the silence: the probe byte, which web discarded, is a gap
    // only the RTO fills.
    #expect(shown.silence == 1418...2252)
    let hole = try #require(shown.moments.last { $0.time == 397 })
    #expect(hole.pushed == 2500 && hole.pending == [2502...3000])
    let filled = try #require(shown.packets.first { $0.retransmit })
    #expect(filled.sent == 1168 && filled.seq == 2501 && filled.length == 1)
    // The note for that instant can't say web discarded what it kept after the gap.
    let beats = shown.beats(splitting: true), beat = try #require(beats.firstIndex { shown.moments[$0].time == 397 })
    #expect(ExchangeStory(shown, beats: beats, lang: .en).notes[beat].contains("web had dropped the probe"))
}

@Test func theReceivingEndCountsLikeTheReceiver() throws {
    struct Answer: Codable, Equatable { let ack: Int, window: Int, pending: Int }
    let script = try StackScript()
    for order in [[1, 2001, 1001], [2001, 1001, 1], [1, 1, 1001], [3001, 4001, 1, 1001, 2001], [4001, 1, 2001, 2001, 1001, 3001]] {
        let real: [Answer] = try script.run("""
        const stream = new ByteStream(4000), assembler = new Reassembler(stream), receiver = new TCPReceiver(assembler, stream);
        receiver.receive({ seqno: 9, SYN: true, payload: '', FIN: false, RST: false });
        return \(order).map(seq => {
          receiver.receive({ seqno: wrap(seq, 9), SYN: false, payload: 'x'.repeat(1000), FIN: false, RST: false });
          const r = receiver.send();
          return { ack: unwrap(r.ackno, 9, 0), window: r.windowSize, pending: assembler.bytesPending() };
        });
        """)
        var end = ReceivingEnd(capacity: 4000)
        let drawn = order.map { seq -> Answer in
            end.absorb(seq, length: 1000)
            return Answer(ack: end.ack, window: end.window, pending: end.pending.reduce(0) { $0 + $1.count })
        }
        #expect(drawn == real, "\(order)")
    }
}
