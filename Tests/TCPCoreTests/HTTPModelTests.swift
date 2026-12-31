import Foundation
import JavaScriptCore
import LearnCore
import PieceCore
import Testing
@testable import TCPCore
@testable import TCPUI

/// What the HTTP figures state, against the reference pieces and against the math in the text.

private let sources = try! StackSources.load(from: StackSources.resourceDirectory)
private let runner = NetworkRunner(sources: sources)

/// Evaluates `script` with the reference pieces loaded and reads the result as JSON.
private func reference<T: Decodable & Sendable>(_ script: String, as type: T.Type) async throws -> T {
    let output = await runner.pieces.perform { () -> String? in
        guard let ctx = JSContext() else { return nil }
        for (name, source) in [("stack", sources.stack), ("http", sources.http)] {
            try? runner.pieces.load(PieceScript(name: name, source: source), into: ctx)
        }
        return ctx.evaluateScript("JSON.stringify((() => { \(script) })())")?.toString()
    }
    return try JSONDecoder().decode(T.self, from: Data(try #require(output).utf8))
}

private func js(_ text: String) -> String { PieceRunner.jsString(text) }

// MARK: The request in chunks

/// The same rule as the figure, with the real pieces: a chunk arrives, the piece keeps trying until
/// it uses 0.
private func feed(cuts: [Int]) async throws -> [Int] {
    try await reference("""
        const all = \(js(RequestFeed.request)), edges = \(cuts + [RequestFeed.request.utf8.count]);
        let buffer = '', at = 0, line = null, done = false;
        const headers = new Headers(), used = [];
        for (const edge of edges) {
          buffer += all.slice(at, edge);
          at = edge;
          while (!done && buffer.length > 0) {
            let n;
            if (!line) ({ line, consumed: n } = parseRequestLine(buffer));
            else ({ n, done } = headers.parse(buffer));
            used.push(n);
            buffer = buffer.slice(n);
            if (n === 0) break;
          }
        }
        return used;
        """, as: [Int].self)
}

@Test(arguments: [[8, 19], [], [1], [16], [17, 18], [15], [71], [16, 36, 57, 70]])
func requestFeedConsumesLikeThePieces(cuts: [Int]) async throws {
    let steps = RequestFeed.steps(cuts: Set(cuts))
    #expect(try await feed(cuts: cuts) == steps.compactMap(\.used))
    #expect(steps.last?.consumed == 72)
}

@Test func requestFeedOneByteAtATime() async throws {
    let cuts = Array(1..<72)
    let steps = RequestFeed.steps(cuts: Set(cuts), merged: true)
    #expect(try await feed(cuts: cuts) == steps.compactMap(\.used))
    #expect(steps.count == 72)
    #expect(steps.allSatisfy { $0.brought == 1 })
    #expect(RequestFeed.lines.map(\.count) == [16, 20, 21, 13, 2])
}

/// The figure's request is what ana sends on the pocket network.
@Test func requestFeedIsThePocketRequest() async throws {
    guard case .finished(let sim) = await runner.run(scenario: "http-get", files: [], language: .en, request: nil) else {
        throw EngineFailure.message("http-get não terminou")
    }
    #expect(try #require(sim.flows.first?.http).request == RequestFeed.request)
}

// MARK: Boundaries in TCP and UDP

@Test func socketReadsKeepBytesOrEdges() {
    for size in [4, 8, 16, 64] {
        #expect(SocketReads.tcp(size: size).map(\.bytes).joined() == "AAABBCCCCCC")
        for mishap in SocketReads.Mishap.allCases {
            let reads = SocketReads.udp(size: size, mishap)
            #expect(reads.count == (mishap == .lost ? 2 : 3))
            #expect(reads.allSatisfy { SocketReads.sends.contains($0.bytes + $0.cut) })
        }
    }
    #expect(SocketReads.tcp(size: 4).map(\.bytes) == ["AAAB", "BCCC", "CCC"])
    #expect(SocketReads.udp(size: 4, .none).last == SocketReads.Read(bytes: "CCCC", cut: "CC"))
}

// MARK: Where the body ends

@Test func bodyLengthFollowsTheRFCOrder() {
    func verdict(_ body: BodyLength) -> BodyLength.Verdict { body.path.verdict }
    // Request.
    #expect(verdict(.init()) == .noBody)
    #expect(verdict(.init(length: .five)) == .bytes(5))
    #expect(verdict(.init(chunked: true)) == .untilZeroChunk)
    #expect(verdict(.init(chunked: true, length: .five)) == .refuse)
    #expect(verdict(.init(length: .conflicting)) == .refuse)
    #expect(verdict(.init(length: .malformed)) == .refuse)
    // Response.
    #expect(verdict(.init(isResponse: true)) == .untilClose)
    #expect(verdict(.init(isResponse: true, chunked: true, length: .five)) == .untilZeroChunk)
    #expect(verdict(.init(isResponse: true, length: .malformed)) == .broken)
    for answer in [BodyLength.Answer.noContent, .notModified, .toHead] {
        #expect(verdict(.init(isResponse: true, answer: answer, chunked: true, length: .five)) == .noBody)
    }
    // The questions in view are all the ones asked, up to the last.
    func asked(_ body: BodyLength) -> [BodyLength.Question] { body.path.asked.map(\.question) }
    #expect(asked(.init()) == [.neverHasBody, .chunked, .length, .response])
    #expect(asked(.init(length: .five)) == [.neverHasBody, .chunked, .length, .validLength])
    #expect(asked(.init(chunked: true)) == [.neverHasBody, .chunked])
    #expect(asked(.init(isResponse: true, answer: .toHead)) == [.neverHasBody])
    // A request never reads until close.
    for chunked in [true, false] {
        for length in BodyLength.Length.allCases {
            #expect(verdict(.init(answer: .noContent, chunked: chunked, length: length)) != .untilClose)
        }
    }
}

// MARK: Request smuggling

@Test func smuggledBytesAreTheOnesInTheText() {
    let both = Smuggling(.bothFields)
    let head = "POST / HTTP/1.1\r\nHost: web\r\nContent-Length: 29\r\nTransfer-Encoding: chunked\r\n\r\n".utf8.count
    #expect(both.stream.hasPrefix("POST / HTTP/1.1\r\nHost: web\r\nContent-Length: 29\r\nTransfer-Encoding: chunked\r\n\r\n0\r\n\r\nGET /admin"))
    #expect(both.bodyEnd(.contentLength) - head == 29)
    #expect(both.bodyEnd(.other) - head == 5)
    #expect(both.bodyEnd(.contentLength) - both.bodyEnd(.other) == 24)

    for attack in Smuggling.Attack.allCases {
        let bytes = Smuggling(attack)
        let total = bytes.stream.utf8.count
        // Whoever uses Content-Length sees bia's whole request after the body; the other one, the
        // smuggled one.
        #expect(bytes.spans(.contentLength, strict: false).last == .init(role: .next, range: total - Smuggling.next.joined().utf8.count..<total))
        #expect(bytes.spans(.other, strict: false).last?.role == .smuggled)
        for reader in Smuggling.Reader.allCases {
            for strict in [true, false] {
                let spans = bytes.spans(reader, strict: strict)
                #expect(spans.first?.range.lowerBound == 0 && spans.last?.range.upperBound == total)
                #expect(zip(spans, spans.dropFirst()).allSatisfy { $0.range.upperBound == $1.range.lowerBound })
            }
        }
    }
}

/// What is left for whoever follows chunked is a whole request, and bia's line becomes the value of `X`.
@Test func smuggledRestIsAWholeRequest() async throws {
    struct Seen: Decodable, Sendable { let target: String, x: String?, host: String? }
    for attack in Smuggling.Attack.allCases {
        let bytes = Smuggling(attack)
        let rest = String(bytes.stream.utf8.dropFirst(bytes.bodyEnd(.other)))!
        let seen = try await reference("""
            const p = new RequestParser();
            p.push(\(js(rest)));
            const r = p.request();
            return { target: r.target, x: r.headers.get('x'), host: r.headers.get('host') };
            """, as: Seen.self)
        #expect(seen.target == "/admin")
        #expect(seen.x == "GET / HTTP/1.1")
        #expect(seen.host == "web")
    }
}

/// The "refuse the ambiguous" switch is what our pieces do.
@Test func strictReaderIsWhatThePiecesDo() async throws {
    for attack in Smuggling.Attack.allCases {
        let out = try await reference("""
            let out = '';
            const c = new PersistentConnection(() => { out += 'handler'; }, { push: d => { out += d; }, close() {} });
            c.receive(\(js(Smuggling(attack).stream)));
            return out.split('\\r\\n')[0];
            """, as: String.self)
        #expect(out == "HTTP/1.1 400 Bad Request")
    }
}

// MARK: The end of the response

@Test func responseTapesCarryTheSameBody() async throws {
    #expect(ResponseTape.body.utf8.count == 12)
    #expect(ResponseTape.contentLength.wire == "hello, world")
    let chunked = try await reference("""
        let out = '';
        const w = new ResponseWriter({ push: d => { out += d; }, close() {} });
        w.writeStatusLine(200);
        w.writeHeaders(new Headers());
        out = '';
        const body = new ChunkedBody(w);
        body.write('hello');
        body.write(', world');
        body.end();
        return out;
        """, as: String.self)
    #expect(ResponseTape.chunked.wire == chunked)
    for tape in ResponseTape.allCases {
        #expect(tape.parts.filter(\.isBody).map(\.bytes).joined() == ResponseTape.body)
        // The body that arrived is always what the control says.
        for got in 0...12 {
            let arrived = tape.wire.utf8.prefix(tape.arrived(got: got, whole: false)).count
            var seen = 0, at = 0
            for part in tape.parts {
                let here = max(0, min(part.bytes.utf8.count, arrived - at))
                if part.isBody { seen += here }
                at += part.bytes.utf8.count
            }
            #expect(seen == got, "\(tape) with \(got)")
        }
        #expect(tape.arrived(got: 12, whole: true) == tape.wire.utf8.count)
    }
}

@Test func onlyTheCloseDelimitedResponseLies() {
    for got in 0..<12 {
        #expect(ResponseTape.contentLength.verdict(got: got, whole: false) == .short(got: got, of: 12))
        #expect(ResponseTape.chunked.verdict(got: got, whole: false) == .unfinished)
        #expect(ResponseTape.untilClose.verdict(got: got, whole: false) == .deceived(got: got))
    }
    // With the whole body and without the zero chunk, chunked doesn't yet know it's over.
    #expect(ResponseTape.chunked.verdict(got: 12, whole: false) == .unfinished)
    #expect(ResponseTape.allCases.allSatisfy { $0.verdict(got: 12, whole: true) == .complete })
}

// MARK: Chunked

@Test func chunkTapeWritesWhatThePieceWrites() async throws {
    for sizes in [[5, 26, 255, 256], [1], [16, 15]] {
        let tape = ChunkTape(sizes, ended: true)
        let wire = try await reference("""
            let out = '';
            const w = new ResponseWriter({ push: d => { out += d; }, close() {} });
            w.writeStatusLine(200);
            w.writeHeaders(new Headers());
            out = '';
            const body = new ChunkedBody(w);
            for (const n of \(sizes)) body.write('x'.repeat(n));
            body.end();
            return out;
            """, as: String.self)
        #expect(wire.utf8.count == tape.wire)
        #expect(wire == tape.chunks.map { "\($0.hex)\r\n\(String(repeating: "x", count: $0.size))\r\n" }.joined() + "0\r\n\r\n")
    }
    #expect(ChunkTape([5, 26, 255, 256], ended: false).chunks.map(\.hex) == ["5", "1a", "ff", "100"])
    let cut = ChunkTape([5, 0, 26], ended: true)
    #expect(cut.received == 5 && cut.clientDone && cut.chunks.map(\.orphan) == [false, false, true])
    #expect(!ChunkTape([5], ended: false).clientDone)
}

// MARK: Persistent connection

@Test func persistentFeedCutsLikeThePiece() async throws {
    let total = PersistentFeed.stream.utf8.count
    #expect(PersistentFeed.ends == [30, 60])
    for cut in [1, 12, 29, 30, 31, 45, 59, 60] {
        let steps = PersistentFeed.steps(cut: cut)
        #expect(steps.last?.answered == 2 && steps.last?.consumed == total)
        let answered = try await reference("""
            let calls = 0;
            const seen = [];
            const c = new PersistentConnection((r, w) => { calls++; w.writeStatusLine(204); w.writeHeaders(new Headers()); }, { push() {}, close() {} });
            const all = \(js(PersistentFeed.stream));
            for (const piece of [all.slice(0, \(cut)), all.slice(\(cut))]) if (piece) { c.receive(piece); seen.push(calls); }
            return seen;
            """, as: [Int].self)
        var perPiece: [Int] = []
        for step in steps { if step.isArrival { perPiece.append(step.answered) } else { perPiece[perPiece.count - 1] = step.answered } }
        #expect(answered == perPiece, "corte em \(cut)")
    }
}

// MARK: The timing math

@Test func connectionPlansAddUpToTheNumbersInTheText() {
    func total(_ mode: ConnectionPlan.Mode, _ count: Int, rtt: Int = 42, slow: Int = 0) -> Int { ConnectionPlan(mode, count: count, rtt: rtt, slow: slow).total }
    #expect(total(.closes, 6) == 504)
    #expect(total(.keeps, 6) == 294)
    #expect(total(.pipelines, 6) == 84)
    #expect(total(.six, 6) == 84)
    #expect(total(.six, 12) == 126)
    #expect(total(.closes, 6, slow: 200) == 704)
    #expect(total(.keeps, 6, slow: 200) == 494)

    // With the first one slow, pipelining holds all of them; the six connections, only that one.
    let pipelined = ConnectionPlan(.pipelines, count: 6, rtt: 42, slow: 200)
    #expect(pipelined.rows.map(\.end) == Array(repeating: 284, count: 6))
    #expect(pipelined.rows.dropFirst().allSatisfy { $0.spans.last?.phase == .blocked })
    #expect(ConnectionPlan(.six, count: 6, rtt: 42, slow: 200).rows.map(\.end) == [284, 84, 84, 84, 84, 84])

    #expect(ConnectionPlan(.closes, count: 6, rtt: 42).connections == 6)
    #expect(ConnectionPlan(.keeps, count: 6, rtt: 42).connections == 1)
    #expect(ConnectionPlan(.six, count: 12, rtt: 42).connections == 6)
    #expect(ConnectionPlan(.six, count: 4, rtt: 42).connections == 4)
    // The caption counts the connections the drawing shows.
    #expect(ConnectionPlan(.six, count: 12, rtt: 5).note(.six, .en).contains("six handshakes and six connections"))
    #expect(ConnectionPlan(.six, count: 4, rtt: 42).note(.six, .en) == "With 4 resources, only 4 of the six open. Each one pays its own handshake.")
    #expect(ConnectionPlan(.six, count: 1, rtt: 42).note(.six, .pt) == "Com 1 recurso, só 1 das seis se abre. Cada uma paga o próprio aperto de mãos.")
}

@Test func framesInterleaveAsTheTextSays() {
    let plain = FrameSchedule.interleaved(delay: 0)
    #expect(plain.map { $0!.stream } == [1, 3, 5, 1, 3, 5, 1, 5, 5])
    #expect(FrameSchedule.inOrder(delay: 0).map { $0!.stream } == [1, 1, 1, 3, 3, 5, 5, 5, 5])
    #expect(FrameSchedule.finish(3, in: plain) == 5)
    #expect(FrameSchedule.finish(3, in: FrameSchedule.inOrder(delay: 0)) == 5)

    // The delayed html holds everything in HTTP/1.1, and nothing in HTTP/2.
    #expect(FrameSchedule.finish(3, in: FrameSchedule.inOrder(delay: 4)) == 9)
    #expect(FrameSchedule.finish(3, in: FrameSchedule.interleaved(delay: 4)) == 3)
    // The urgent css goes out first.
    #expect(FrameSchedule.interleaved(delay: 0, first: 3).prefix(2).allSatisfy { $0?.stream == 3 })

    for delay in 0...6 {
        for first in [nil, 3] {
            let frames = FrameSchedule.interleaved(delay: delay, first: first).compactMap { $0 }
            #expect(Set(frames).count == 9)
            for (id, count) in FrameSchedule.streams {
                #expect(frames.filter { $0.stream == id }.map(\.index) == Array(0..<count))
            }
        }
    }
    #expect(FrameSchedule.header(length: 5, endStream: true, stream: 3) == [0, 0, 5, 0, 1, 0, 0, 0, 3])
}

@Test func headOfLineHoldsOneOrder() {
    // Packet 2 is the first of the css.
    #expect(HeadOfLine.frames[1].stream == 3)
    let end = HeadOfLine(lost: 1, step: 9)
    #expect(end.tcp == [.delivered, .lost] + Array(repeating: .held, count: 7))
    #expect(end.quic.enumerated().filter { $0.element == .held }.map(\.offset) == [4])
    #expect(HeadOfLine(lost: 1, step: 10).tcp.allSatisfy { $0 == .delivered })

    for lost in 0..<9 {
        for step in 0...HeadOfLine.lastStep {
            let run = HeadOfLine(lost: lost, step: step)
            // QUIC never delivers less than TCP.
            for (tcp, quic) in zip(run.tcp, run.quic) where tcp == .delivered { #expect(quic == .delivered) }
        }
        #expect(HeadOfLine(lost: lost, step: 10).quic.allSatisfy { $0 == .delivered })
    }
}

// MARK: Cache

@Test func cacheWalkAsksOnlyWhenStale() {
    var walk = CacheWalk()
    walk.ask()
    #expect(walk.last == .downloaded && walk.cited == nil)
    walk.wait(30)
    walk.ask()
    #expect(walk.last == .fresh && walk.received == 0 && walk.cited == nil)
    walk.wait(30)
    // 60 seconds with max-age=60: it has expired.
    #expect(!walk.isFresh)
    walk.ask()
    #expect(walk.last == .notModified && walk.age == 0 && walk.cited == 1)
    #expect(walk.received == CacheWalk.response(.notModified, version: 1).utf8.count && walk.received < 100)

    // Publishing notifies no one: within the lifetime, the old copy stays valid.
    walk.publish()
    walk.ask()
    #expect(walk.last == .fresh && walk.copy?.version == 1)
    walk.wait(60)
    walk.ask()
    #expect(walk.last == .downloaded && walk.copy?.version == 2 && walk.cited == 1 && walk.received > CacheWalk.bodySize)
}

// MARK: TLS

@Test func firstByteTimesMatchTheText() {
    #expect(SecureStart.allCases.map { $0.firstByte(rtt: 42) } == [84, 168, 126, 84, 42])
    for start in SecureStart.allCases {
        #expect(start.flights.last?.messages.last?.name == "200 OK")
        #expect(start.flights.last?.arrives == start.roundTrips * 4)
        // Only without TLS does r1's page get through, and r1 reads the request.
        #expect(start.impostor.contains { $0.messages.contains { $0.name == "GET /" && !$0.sealed } } == (start == .plain))
        let fooled = start.impostor.contains { $0.messages.contains { $0.name == "200 OK" } }
        #expect(fooled == (start == .plain))
        #expect(start.impostor.allSatisfy { $0.from != .web && $0.to != .web })
    }
    // In 1.2 the certificate goes in the clear; in 1.3, it doesn't.
    func certificate(_ start: SecureStart) -> SecureStart.Message? { start.flights.flatMap(\.messages).first { $0.name == "Certificate" } }
    #expect(certificate(.tls12)?.sealed == false)
    #expect(certificate(.tls13)?.sealed == true)
}

@Test func keyAgreementMeetsInTheMiddle() {
    let example = KeyAgreement()
    #expect(example.anaPublic == 8 && example.webPublic == 19)
    #expect(example.anaKey == 2 && example.webKey == 2)
    for ana in 1..<KeyAgreement.p {
        for web in 1..<KeyAgreement.p {
            let pair = KeyAgreement(ana: ana, web: web)
            #expect(pair.anaKey == pair.webKey)
            #expect(pair.guesses == ana)
        }
    }
}

// MARK: UTF-8

@Test func utf8PointsRebuildTheCodePoint() {
    for char in "aéñ€🙂\u{0}\u{7F}\u{80}\u{7FF}\u{800}\u{FFFF}\u{10000}".unicodeScalars {
        let point = UTF8Point(char)
        #expect(point.bytes.allSatisfy { $0.prefix.count + $0.payload.count == 8 })
        #expect(UInt32(point.bytes.map(\.payload).joined(), radix: 2) == char.value)
        #expect(point.bytes.map(\.value) == Array(String(Character(char)).utf8))
        #expect(point.bytes.first?.prefix == ["0", "110", "1110", "11110"][point.bytes.count - 1])
        #expect(point.bytes.dropFirst().allSatisfy { $0.prefix == "10" })
    }
    #expect(UTF8Point.javaScriptLength("aá€🙂") == 5)
    #expect("aá€🙂".utf8.count == 10)
}
