import LearnCore
import PieceCore
import Testing
@testable import TCPCore

private let sources = try! StackSources.load(from: StackSources.resourceDirectory)
private let runner = NetworkRunner(sources: sources)

private struct NotFinished: Error { let outcome: PathOutcome }

private func path(_ scenario: PathScenario, _ faults: Set<PathFault> = [], files: [SourceFile] = [], language: AppLanguage = .en) async throws -> PathRun {
    let outcome = await runner.runPath(scenario, faults: faults, files: files, language: language)
    guard case .finished(let run) = outcome else { throw NotFinished(outcome: outcome) }
    return run
}

private func solutions(_ parts: [Part]) throws -> [SourceFile] {
    try parts.flatMap { try CheckpointBook.load(from: StackSources.resourceDirectory, sources: sources, part: $0).checkpoints }
        .map { SourceFile(name: $0.id, code: $0.solution) }
}

private func solution(_ id: String, replacing find: String, with replacement: String) throws -> SourceFile {
    let file = try #require(try solutions(Part.allCases).first { $0.name == id })
    #expect(file.code.contains(find), "\(id): \(find)")
    return SourceFile(name: id, code: file.code.replacingOccurrences(of: find, with: replacement))
}

@Test(arguments: PathScenario.allCases, AppLanguage.allCases)
func everyPathScenarioWorksWithTheReference(_ scenario: PathScenario, _ language: AppLanguage) async throws {
    let run = try await path(scenario, language: language)
    #expect(run.ok && run.crash == nil && !run.text.isEmpty)
    #expect(run.counters.refused == 0 && run.counters.dropped == 0)
    #expect(run.events.allSatisfy { $0.send.count == 4 && $0.receive.count == 8 })
    #expect(run.events.compactMap(\.frame).allSatisfy { run.frames.indices.contains($0) })
    #expect(zip(run.events, run.events.dropFirst()).allSatisfy { $0.t <= $1.t })
}

/// The student's files, all of them, give the same log as the reference.
@Test(arguments: PathScenario.allCases)
func theSolutionsRunTheSamePath(_ scenario: PathScenario) async throws {
    let mine = try await path(scenario, files: solutions([.bits, .driver, .wire, .tcp, .http]))
    #expect(try await mine == path(scenario))
}

@Test func thePathIsTheSameInBothLanguagesExceptForTheText() async throws {
    let en = try await path(.trace), pt = try await path(.trace, language: .pt)
    #expect(en.frames == pt.frames && en.events.map(\.t) == pt.events.map(\.t) && en.events.map(\.layer) == pt.events.map(\.layer))
    #expect(en.text != pt.text)
}

@Test(arguments: [PathScenario.page, .book, .dns])
func protocolsThatTryAgainSurviveEveryFault(_ scenario: PathScenario) async throws {
    for fault in PathFault.allCases { #expect(try await path(scenario, [fault]).ok, "\(fault)") }
    #expect(try await path(scenario, Set(PathFault.allCases)).ok)
}

@Test func faultsShowInTheRun() async throws {
    #expect(try await path(.burst, [.late]).counters.dropped == 4)
    #expect(try await path(.burst, [.hold]).ok)
    #expect(try await path(.ping, [.short]).text == "1 of 2 replies came back")
    #expect(try await path(.ping, [.flip]).text == "1 of 2 replies came back")
    #expect(try await path(.book, [.hold]).events.contains { $0.backlog > 0 })
}

/// A burst costs fewer interrupts than frames.
@Test func theBurstIsTakenInTurns() async throws {
    let run = try await path(.burst)
    let received = run.events.filter { $0.layer == .driver && $0.title.contains("turns interrupts off") }.count
    #expect(received == 3)
    #expect(run.events.contains { !$0.interrupts })
}

@Test func aMistakeInAPieceShowsInThePath() async throws {
    // A sum over the wrong bytes: r1 refuses every packet.
    let sum = try await path(.ping, files: [solution("ipv4", replacing: "internetChecksum(header)", with: "internetChecksum(header) ^ 1")])
    #expect(!sum.ok && sum.crash == nil && sum.counters.refused > 0)
    // An exception stops the run and says where.
    let crash = try await path(.ping, files: [SourceFile(name: "ring", code: "class DescriptorRing { constructor(slots) {} free() { throw new Error('boom'); } }")])
    #expect(!crash.ok && crash.crash?.message.contains("boom") == true)
}

@Test func anInfiniteLoopInTheDriverIsStopped() async throws {
    let file = SourceFile(name: "receive", code: "class FrameReceiver { constructor() {} fill() { while (true) {} } receive() { return 0; } stats() { return { frames: 0, bytes: 0, errors: 0 }; } }")
    #expect(await runner.runPath(.ping, files: [file], language: .en) == .timeout(piece: "FrameReceiver"))
}

// MARK: The decoder

/// Every frame of every scenario is read to the last byte, with no gap and nothing out of place.
@Test(arguments: PathScenario.allCases, AppLanguage.allCases)
func theDecoderReadsEveryFrame(_ scenario: PathScenario, _ language: AppLanguage) async throws {
    let run = try await path(scenario, language: language)
    #expect(!run.frames.isEmpty)
    for bytes in run.frames {
        let frame = DecodedFrame(bytes, language: language)
        #expect(!frame.summary.isEmpty)
        #expect(frame.layers.flatMap { Array($0.bytes) } == Array(bytes.indices))
        for layer in frame.layers {
            #expect(layer.fields.flatMap { Array($0.bytes) } == Array(layer.bytes), "\(layer.kind)")
            #expect(!layer.fields.contains { $0.isBad }, "\(layer.kind)")
        }
    }
}

@Test func theDecoderNamesWhatItReads() async throws {
    let ping = try await path(.ping).frames.map { DecodedFrame($0, language: .en) }
    #expect(ping.prefix(4).map(\.summary) == [
        "who has 10.0.0.1? tell 10.0.0.2", "10.0.0.1 is at 02:00:00:00:00:01",
        "10.0.0.2 to 192.168.7.10, ping, request 1", "192.168.7.10 to 10.0.0.2, ping, reply 1",
    ])
    #expect(ping[0].layers.map(\.kind) == [.ethernet, .arp, .padding])
    let dns = try await path(.dns).frames.map { DecodedFrame($0, language: .en) }
    #expect(dns.suffix(2).map(\.summary) == ["DNS, what is the address of web.example?", "DNS, web.example: 192.168.7.10"])
    let page = try await path(.page).frames.map { DecodedFrame($0, language: .en) }
    #expect(page.contains { $0.summary == "GET / HTTP/1.1" } && page.contains { $0.summary == "HTTP/1.1 200 OK" })
    let trace = try await path(.trace).frames.map { DecodedFrame($0, language: .en) }
    #expect(trace.contains { $0.summary == "10.0.0.1 to 10.0.0.2, the TTL ran out" })
}

@Test func aFlippedBitIsABadField() async throws {
    var bytes = try await path(.ping).frames[2]
    bytes[30] ^= 1
    let bad = DecodedFrame(bytes, language: .en).layers.flatMap { layer in layer.fields.filter(\.isBad).map { (layer.kind, $0.name) } }
    #expect(bad.map(\.0) == [.ipv4] && bad.map(\.1) == ["checksum"])
}

/// Nothing that arrives brings the decoder down: every cut and every changed byte of real frames.
@Test func theDecoderSurvivesDamage() async throws {
    for bytes in try await path(.dns).frames + [path(.page).frames[4]] {
        for size in 0...bytes.count { _ = DecodedFrame(Array(bytes.prefix(size)), language: .en) }
        for at in bytes.indices {
            for value: UInt8 in [0, 1, 0x3F, 0xC0, 0xFF] {
                var damaged = bytes
                damaged[at] = value
                _ = DecodedFrame(damaged, language: .pt)
            }
        }
    }
}
