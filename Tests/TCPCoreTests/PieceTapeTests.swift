import Testing
@testable import TCPCore

/// Every arrival order of the four chunks, with the application reading in the middle or not,
/// against the reference `Reassembler`.
@Test func theReassemblyTapeDoesWhatTheReassemblerDoes() throws {
    struct State: Decodable, Equatable { let pushed: Int, pending: Int, free: Int, closed: Bool }
    let script = try StackScript(), text = ReassemblyTape.text.joined()
    func orders(_ rest: [Int]) -> [[Int]] { rest.isEmpty ? [[]] : rest.flatMap { first in orders(rest.filter { $0 != first }).map { [first] + $0 } } }
    for order in orders([0, 1, 2, 3, 4]) {
        // 4 is the read. The first round may discard; the second brings everything again, as the
        // sender would.
        let moves = order + [4] + order
        var tape = ReassemblyTape(), mine: [State] = [], calls = ""
        for move in moves {
            if move == 4 {
                tape.read()
                calls += "stream.pop(stream.bytesBuffered());"
            } else {
                let piece = ReassemblyTape.pieces[move]
                tape.insert(piece)
                #expect(Set(piece.bytes).isSubset(of: tape.fates.keys))
                calls += "r.insert(\(piece.bytes.lowerBound), '\(text)'.slice(\(piece.bytes.lowerBound), \(piece.bytes.upperBound)), \(piece.last));"
            }
            calls += "log.push({ pushed: stream.bytesPushed(), pending: r.bytesPending(), free: stream.availableCapacity(), closed: stream.isClosed() });"
            mine.append(State(pushed: tape.bytesPushed, pending: tape.bytesPending, free: tape.limit - tape.bytesPushed, closed: tape.closed))
        }
        let real: [State] = try script.run("const stream = new ByteStream(\(ReassemblyTape.capacity)); const r = new Reassembler(stream); const log = []; \(calls) return log;")
        #expect(mine == real, "\(moves)")
    }
}

@Test func theFateOfEachByteIsNamed() {
    var tape = ReassemblyTape()
    tape.insert(ReassemblyTape.pieces[3])
    #expect(tape.fates == [8: .held, 9: .outside] && tape.bytesPending == 1)
    tape.insert(ReassemblyTape.pieces[0])
    tape.insert(ReassemblyTape.pieces[1])
    #expect(tape.fates == [2: .known, 3: .known, 4: .queued, 5: .queued])
    // 6 and 7 fill the gap, and 8, which was waiting, goes along.
    tape.insert(ReassemblyTape.pieces[2])
    #expect(tape.fates == [6: .queued, 7: .queued, 8: .queued] && tape.bytesPushed == 9 && !tape.closed)
    tape.read()
    tape.insert(ReassemblyTape.pieces[3])
    #expect(tape.fates == [8: .known, 9: .queued] && tape.closed)
}

/// Every sequence of four windows the figure offers, against the reference `TCPSender`.
@Test func theSendingTapeDoesWhatTheSenderDoes() throws {
    struct Sent: Decodable, Equatable { let seq: Int, syn: Bool, payload: String, fin: Bool }
    let script = try StackScript(), windows = [0, 1, 3, 4, 8]
    for index in 0..<windows.count * windows.count * windows.count * windows.count {
        let picks = [index % 5, index / 5 % 5, index / 25 % 5, index / 125].map { windows[$0] }
        var tape = SendingTape(), mine: [[Sent]] = []
        func push() {
            var burst: [Sent] = []
            while let segment = tape.push() { burst.append(Sent(seq: segment.seq, syn: segment.syn, payload: segment.payload, fin: segment.fin)) }
            #expect(burst.count <= 1, "the figure shows one segment per push")
            mine.append(burst)
        }
        push()
        for window in picks {
            tape.acknowledge(window: window)
            push()
        }
        let real: [[Sent]] = try script.run("""
        const input = new ByteStream(100); input.push('\(SendingTape.text)'); input.close();
        const sender = new TCPSender(input, 0, 1000), log = [];
        let sent = [], next = 0;
        const push = () => { sent = []; sender.push((m) => { sent.push({ seq: m.seqno, syn: m.SYN, payload: m.payload, fin: m.FIN }); next += m.payload.length + (m.SYN ? 1 : 0) + (m.FIN ? 1 : 0); }); log.push(sent); };
        push();
        for (const windowSize of [\(picks.map(String.init).joined(separator: ","))]) { sender.receive({ ackno: next, windowSize, RST: false }); push(); }
        return log;
        """)
        #expect(mine == real, "\(picks)")
    }
}

@Test func thePrefixCheckIsTheJavaScriptOne() throws {
    let script = try StackScript()
    for destination in ["192.168.7.10", "192.168.4.1", "8.8.8.8"] {
        let real: [UInt32] = try script.run("const out = []; for (let n = 0; n <= 32; n++) out.push((ipToNumber('\(destination)') ^ ipToNumber('192.168.7.0')) >>> (32 - n)); return out;")
        let mine = (0...32).map { PrefixCheck(destination, against: "192.168.7.0", length: $0) }
        #expect(mine.map(\.result) == real)
        for check in mine { #expect(check.matches == (IPv4.mismatch(check.destination, check.prefix, length: check.length) == nil)) }
    }
    // The three numbers the addresses chapter cites for /0: without the special case, it would match nothing.
    #expect(PrefixCheck("192.168.7.10", against: "192.168.7.0", length: 0).result == 10)
}
