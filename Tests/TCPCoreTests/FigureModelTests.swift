import Foundation
import LearnCore
import Testing
@testable import TCPCore
@testable import TCPUI

/// The figure models against the RFCs and the reference pieces.

// MARK: States

/// The transitions in Figure 5 of RFC 9293 (with note 2), and the CLOSED from an RST.
private let allowed: [TCPState: Set<TCPState>] = [
    .closed: [.synSent], .listen: [.synReceived], .synSent: [.established, .closed], .synReceived: [.established, .listen, .closed],
    .established: [.finWait1, .closeWait, .closed], .finWait1: [.finWait2, .closing, .timeWait, .closed], .finWait2: [.timeWait, .closed],
    .closing: [.timeWait, .closed], .timeWait: [.closed], .closeWait: [.lastAck, .closed], .lastAck: [.closed],
]

@Test func statesOnlyMoveAsTheRFCAllows() {
    var seen: Set<[TCPState]> = [], visited: Set<ConnectionStates> = [], open = [ConnectionStates()]
    while let machine = open.popLast() {
        guard visited.insert(machine).inserted, visited.count < 20_000 else { continue }
        seen.insert([machine.ana, machine.web])
        #expect(!machine.possible.isEmpty || machine.finished, "parou em \(machine.ana), \(machine.web)")
        for action in machine.possible {
            var next = machine
            next.perform(action)
            for side in ConnectionStates.Side.allCases where next.state(side) != machine.state(side) {
                #expect(allowed[machine.state(side)]!.contains(next.state(side)), "\(machine.state(side)) → \(next.state(side)) with \(action)")
            }
            open.append(next)
        }
    }
    // All states show up, and only the one that closed first goes through TIME_WAIT.
    #expect(Set(seen.flatMap { $0 }) == Set(TCPState.allCases))
}

@Test func readyRoutesEndWhereTheTextSays() {
    func path(_ route: ConnectionStates.Route) -> (ana: [TCPState], web: [TCPState], last: ConnectionStates) {
        var machine = ConnectionStates(), ana = [machine.ana], web = [machine.web]
        for action in ConnectionStates.actions(route) {
            #expect(machine.possible.contains(action), "\(route): \(action)")
            machine.perform(action)
            if ana.last != machine.ana { ana.append(machine.ana) }
            if web.last != machine.web { web.append(machine.web) }
        }
        return (ana, web, machine)
    }
    let normal = path(.normal)
    #expect(normal.ana == [.closed, .synSent, .established, .finWait1, .finWait2, .timeWait, .closed])
    #expect(normal.web == [.listen, .synReceived, .established, .closeWait, .lastAck, .closed])
    #expect(path(.together).ana == [.closed, .synSent, .established, .finWait1, .timeWait, .closed])
    let both = path(.simultaneous)
    #expect(both.ana.suffix(4) == [.finWait1, .closing, .timeWait, .closed] && both.web.suffix(4) == [.finWait1, .closing, .timeWait, .closed])
    let half = path(.half)
    #expect(half.last.ana == .finWait2 && half.last.web == .closeWait)
    let reset = path(.reset)
    #expect(reset.last.ana == .closed && reset.last.web == .closed && reset.last.finished)
}

/// The ack web owed for ana's FIN goes out only once: on its own, or inside web's FIN.
@Test func anOwedAckLeavesOnce() {
    var machine = ConnectionStates()
    for action in ConnectionStates.actions(.together).prefix(6) { machine.perform(action) }
    #expect(machine.web == .closeWait && machine.wire.map(\.kind) == [.ack] && machine.wire[0].held)
    machine.perform(.close(.web))
    #expect(machine.wire.map(\.kind) == [.finAck] && !machine.wire[0].held)
}

/// RFC 9293, 3.10.5: in SYN_SENT, giving up just deletes the connection; after that an RST goes out.
@Test func abortingBeforeTheAnswerSendsNoReset() {
    var machine = ConnectionStates()
    machine.perform(.connect)
    machine.perform(.abort(.ana))
    #expect(machine.ana == .closed && machine.wire.map(\.kind) == [.syn])
    // The SYN still arrives, and the SYN+ACK finds a connection that no longer exists: then, yes, an RST.
    for side in [ConnectionStates.Side.ana, .web] { machine.perform(.deliver(from: side)) }
    #expect(machine.wire.map(\.kind) == [.rst] && machine.web == .synReceived)
    machine.perform(.deliver(from: .ana))
    #expect(machine.web == .listen && machine.finished)
}

// MARK: Congestion

@Test func renoFollowsTheTableInTheText() {
    let trace = RenoTrace(path: Bottleneck(capacity: 20, queue: 10), rounds: 40)
    let windows = trace.rounds.map(\.window)
    #expect(Array(windows.prefix(8)) == [1, 2, 4, 8, 16, 32, 16, 17])
    #expect(Array(windows[6...21]) == Array(16...31) && windows[22] == 15 && windows[23] == 16)
    #expect(trace.rounds[5].event == .loss && trace.rounds[21].event == .loss && trace.rounds[22].threshold == 15)
    // The queue grows before the loss: with 30 in flight, the round trip is already one and a half
    // times that of the empty path.
    #expect(trace.path.load(20).waiting == 0 && trace.path.load(21).waiting == 1)
    #expect(trace.path.load(30).roundTrip == 1.5 && trace.path.load(30).dropped == 0 && trace.path.load(31).dropped == 1)
    // A timeout goes back to 1 and climbs in slow start up to half.
    let slow = RenoTrace(path: trace.path, rounds: 40, forced: [16: .timeout]).rounds.map(\.window)
    #expect(slow[16] == 26 && Array(slow[17...22]) == [1, 2, 4, 8, 13, 14])
}

/// The sentence says where the window goes from and to. It has to hold at any round trip the
/// learner spoils, including with 1 in flight, when "cai à metade" raised the window to 2, and on
/// the last one, which has no next.
@Test(arguments: [AppLanguage.pt, .en]) func theWindowNoteAgreesWithTheWindow(lang: AppLanguage) throws {
    let path = Bottleneck(capacity: 20, queue: 10)
    var halved = 0
    for ruined in 0..<40 {
        for event in [RenoTrace.Event.loss, .timeout] {
            let trace = RenoTrace(path: path, rounds: 40, forced: [ruined: event]), longer = RenoTrace(path: path, rounds: 41, forced: [ruined: event])
            #expect(trace.rounds == Array(longer.rounds.prefix(40)))
            for (round, after) in zip(trace.rounds, longer.rounds.dropFirst()) {
                #expect(round.next == after.window)
                let note = round.note(lang), numbers = note.matches(of: /\d+/).compactMap { Int($0.output) }
                switch round.event {
                case .loss:
                    #expect(numbers == [round.window, after.window] && after.window == round.window / 2 && round.window >= 4)
                    halved += 1
                case .timeout: #expect(after.window == 1 && after.threshold == max(round.window / 2, 2) && numbers.first == round.window && numbers.last == 1)
                case nil where round.phase == .slowStart:
                    #expect(numbers == [round.window, after.window] && note.contains("ssthresh") == (after.window < 2 * round.window))
                case nil: #expect(after.window == round.window + 1)
                }
            }
        }
    }
    #expect(halved > 0)
}

@Test func halvingBringsTwoFlowsTogether() {
    let halves = SharedLink(from: .init(x: 4, y: 24), capacity: 30, rounds: 40).points.filter(\.halved).prefix(4)
    #expect(halves.map(\.x) == [3, 5.5, 6.75, 7.375] && halves.map(\.y) == [13, 10.5, 9.25, 8.625])
    // Those that only subtract on loss never narrow the difference.
    #expect(SharedLink(from: .init(x: 4, y: 24), capacity: 30, rounds: 40, decrease: 1, subtract: 3).points.allSatisfy { $0.gap == 20 })
}

@Test func recoveringALongFatPathTakesMinutes() {
    let segments = 1e9 * 0.1 / 8 / 1460
    #expect(Int(segments) == 8561)
    #expect((segments / 2 * 0.1 / 60).rounded() == 7)
    #expect(abs(cbrt(segments * 0.3 / 0.4) - 18.6) < 0.05)
}

// MARK: RTO

@Test func timeoutFollowsTheRFC() {
    func tenth(_ value: Double) -> Double { (value * 10).rounded() / 10 }
    let steps = RetransmissionTimeout(samples: [42, 42, 42, 42, 120, 120, 120, 42], karn: false).steps
    #expect(steps.map { tenth($0.smoothed) } == [42, 42, 42, 42, 51.8, 60.3, 67.7, 64.5])
    #expect(steps.map { tenth($0.variation) } == [21, 15.8, 11.8, 8.9, 26.1, 36.7, 42.4, 38.3])
    #expect(steps.map { tenth($0.timeout) } == [126, 105, 89.3, 77.4, 156.3, 207, 237.5, 217.6])
    #expect(steps.map(\.spurious) == [false, false, false, false, true, false, false, false])
    let karn = RetransmissionTimeout(samples: [42, 42, 42, 42, 120]).steps[4]
    #expect(karn.discarded && tenth(karn.timeout) == 154.9 && tenth(karn.smoothed) == 42)
    #expect(RetransmissionTimeout(samples: [42, 42, 42, 42, 120], floor: 200).steps.allSatisfy { !$0.spurious })
}

// MARK: Headers

@Test func synBytesAreTheScenarios() async throws {
    let runner = NetworkRunner(sources: try StackSources.load(from: StackSources.resourceDirectory))
    guard case .finished(let sim) = await runner.run(scenario: "handshake", files: []) else { throw CancellationError() }
    let syns = sim.events.filter { $0.kind == .send }.compactMap { $0.frame.map { sim.frames[$0] } }.filter { $0.tcp?.kind == .syn }
    #expect(syns.count == 2)
    for (frame, after) in zip(syns, [false, true]) {
        let drawn = SYNFrame(afterRouter: after)
        func value(_ id: String) -> UInt64 { drawn.value(SYNFrame.fields.first { $0.id == id }!) }
        func mac(_ text: String) -> UInt64 { UInt64(text.replacingOccurrences(of: ":", with: ""), radix: 16)! }
        #expect(value("to") == mac(frame.dst) && value("from") == mac(frame.src) && value("type") == 0x0800)
        #expect(value("src") == UInt64(IPv4.number(frame.ip!.src)) && value("dst") == UInt64(IPv4.number(frame.ip!.dst)) && value("ttl") == UInt64(frame.ip!.ttl))
        #expect(value("sport") == UInt64(frame.tcp!.srcPort) && value("dport") == UInt64(frame.tcp!.dstPort))
        #expect(value("seq") == UInt64(frame.tcp!.seq) && value("window") == UInt64(frame.tcp!.window) && value("flags") == 2)
        // The receiver adds everything up, checksum included, and the result is all ones.
        #expect(InternetChecksum.fold(InternetChecksum.sum(InternetChecksum.words(drawn.ip))) == 0xFFFF)
    }
    let first = SYNFrame(afterRouter: false), second = SYNFrame(afterRouter: true)
    let hex = { (bytes: [UInt8]) in bytes.map { String(format: "%02X", $0) }.joined(separator: " ") }
    #expect(hex(first.ip) == "45 00 00 28 00 00 40 00 40 06 69 1C 0A 00 00 02 C0 A8 07 0A")
    #expect(hex(first.tcp) == "C3 50 00 50 FF FF FE 0C 00 00 00 00 50 02 7D 00 9F 80 00 00")
    #expect(first.tcp == second.tcp && hex(second.ip) == "45 00 00 28 00 00 40 00 3F 06 6A 1C 0A 00 00 02 C0 A8 07 0A")
    #expect(first.ethernet.count + first.ip.count + first.tcp.count + SYNFrame.padding + SYNFrame.trailer == 64)
}

@Test func checksumMissesASwapAndCatchesABit() {
    var words = InternetChecksum.words(SYNFrame(afterRouter: false).ip)
    words[5] = 0
    #expect(InternetChecksum.sum(words) == 0x196E2 && InternetChecksum.fold(0x196E2) == 0x96E3 && InternetChecksum.of(words) == 0x691C)
    var swapped = words
    swapped.swapAt(6, 8)
    #expect(InternetChecksum.of(swapped) == 0x691C)
    for word in words.indices { for bit in 0..<16 {
        var flipped = words
        flipped[word] ^= 1 << bit
        #expect(InternetChecksum.of(flipped) != 0x691C)
    } }
    // The TTL drops 1, the high byte of the word drops 1, and the checksum goes up 0x0100.
    words[4] = 0x3F06
    #expect(InternetChecksum.sum(words) == 0x195E2 && InternetChecksum.of(words) == 0x6A1C)
}

@Test func headersCostTheSameForEverySegment() {
    let expected: [(Int, Int, Double)] = [(1, 84, 1.2), (24, 102, 23.5), (100, 178, 56.2), (536, 614, 87.3), (1000, 1078, 92.8), (1460, 1538, 94.9)]
    for (payload, total, percent) in expected {
        let cost = WireCost(payload: payload)
        #expect(cost.total == total && (cost.efficiency * 1000).rounded() / 10 == percent, "\(payload)")
    }
}

// MARK: Addresses

@Test func prefixesCompareLikeTheRouter() throws {
    let script = try StackScript()
    for (address, prefix, length) in [("172.31.255.254", "172.16.0.0", 12), ("172.32.0.1", "172.16.0.0", 12), ("172.15.255.255", "172.16.0.0", 12),
                                      ("192.168.7.10", "192.168.0.0", 20), ("192.168.16.1", "192.168.0.0", 20), ("8.8.8.8", "8.8.8.8", 32)] {
        let real: Int = try script.run("return (ipToNumber('\(address)') ^ ipToNumber('\(prefix)')) >>> (32 - \(length));")
        #expect((IPv4.mismatch(IPv4.number(address), IPv4.number(prefix), length: length) == nil) == (real == 0), "\(address) \(prefix)/\(length)")
    }
    #expect(IPv4.mismatch(IPv4.number("172.32.0.1"), IPv4.number("172.16.0.0"), length: 12) == 11)
    #expect(IPv4.text(IPv4.number("192.168.7.10")) == "192.168.7.10")
}

@Test func translatorOnlyLetsAnswersIn() {
    var nat = AddressTranslator(address: "203.0.113.5", firstPort: 61001)
    let web = AddressTranslator.Endpoint("198.51.100.7", 443)
    let first = nat.leave(from: .init("10.0.0.2", 50000), to: web), second = nat.leave(from: .init("10.0.0.3", 50000), to: web)
    #expect(first.text == "203.0.113.5:61001" && second.text == "203.0.113.5:61002")
    #expect(nat.leave(from: .init("10.0.0.2", 50000), to: web) == first && nat.rows.count == 2)
    #expect(nat.enter(from: web, to: second)?.ip == "10.0.0.3" && nat.enter(from: web, to: .init("203.0.113.5", 61003)) == nil)
}
