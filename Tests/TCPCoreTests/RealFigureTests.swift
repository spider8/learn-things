import LearnCore
import Testing
@testable import TCPCore
@testable import TCPUI

/// What the checksum figure states: a flipped bit is caught; two swapped words and two errors that
/// cancel out aren't.
@Test func theChecksumMissesWhatTheFigureSaysItMisses() {
    let ana = DamagedHeader(stage: .ana), router = DamagedHeader(stage: .router), web = DamagedHeader(stage: .web)
    #expect(ana.sum == 0x196E2 && ana.folded == 0x96E3 && ~ana.folded == 0x691C)
    #expect(~router.folded == 0x6A1C)
    #expect(web.accepted && web.words[DamagedHeader.slot] == 0x6A1C)
    for word in web.words.indices {
        for bit in 0..<16 {
            var one = web
            one.flip(word, bit)
            #expect(!one.accepted, "palavra \(word), bit \(bit)")
        }
    }
    // Each button damages an intact header: the caption holds in any order of clicks.
    for damage in DamagedHeader.Damage.allCases {
        let header = DamagedHeader(damage)
        #expect(header.stage == .web && !header.untouched && header.accepted == (damage != .bit), "\(damage)")
    }
    // A bit clicked while ana or r1 adds up is a bit flipped on the way, and web is the one that checks.
    for stage in DamagedHeader.Stage.allCases {
        var clicked = DamagedHeader(stage: stage)
        clicked.flip(DamagedHeader.slot, 3)
        #expect(clicked.stage == .web && !clicked.accepted)
    }
    // What the chapter says about the one checking: the header ana sent, with its checksum, also gives FFFF.
    #expect(InternetChecksum.fold(InternetChecksum.sum(ana.words) + 0x691C) == 0xFFFF)
}

@Test(arguments: LastAck.Case.allCases)
func theEndOfTheConnectionKeepsItsClock(chosen: LastAck.Case) {
    let ending = LastAck.of(chosen), delay = 21
    for language in AppLanguage.allCases { #expect(LastAck.notes(chosen, language).count == ending.moments.count) }
    #expect(ending.moments.map(\.time) == ending.moments.map(\.time).sorted())
    for segment in ending.segments { #expect(segment.arrival.map { $0 - segment.sent == delay } ?? true) }
    #expect(ending.moments.last?.web == .closed && ending.moments.last?.ana == .closed)
    // The repeated FIN goes out one RTO after the first, and whoever receives it answers right away.
    let fins = ending.segments.filter { !$0.fromAna }
    if chosen == .arrives { #expect(fins.count == 1) } else {
        #expect(fins.map(\.sent) == [21, 1021] && ending.segments.last?.sent == fins.last?.arrival)
    }
    #expect(ending.segments.last?.label == (chosen == .gone ? "RST" : "ACK"))
    // TIME_WAIT restarts its count at the last FIN, and lasts 60 s.
    #expect(ending.wait.map { $0.upperBound - $0.lowerBound } == (chosen == .gone ? nil : 60_000))
    #expect(ending.wait?.lowerBound == (chosen == .gone ? nil : ending.segments.last?.sent))
    #expect(ending.moments.contains { $0.ana == .timeWait } == (chosen != .gone))
}

/// The script of each Nagle combination has a step for each note, and counts the time until the response.
@Test func everyNagleStoryEndsWithTheResponse() {
    for writes in [2, 6] {
        for (nagle, delayed) in [(false, false), (false, true), (true, false), (true, true)] {
            let run = SmallWrites(writes: writes, nagle: nagle, delayedAck: delayed)
            for language in AppLanguage.allCases {
                let story = NagleStory(run, lang: language)
                #expect(story.notes.count == story.stops.count && story.stops == story.stops.sorted())
                #expect(story.stops.last == story.script.entries.count - 1)
                #expect(story.script.waits.count == (nagle && delayed ? 1 : 0))
            }
        }
    }
}

@Test(arguments: 1...3)
func theTraceStoryShowsEveryHop(ttl: Int) {
    let probe = RouteProbe(ttl: ttl)
    for language in AppLanguage.allCases {
        let story = TraceStory(ttl: ttl, lang: language)
        #expect(story.notes.count == ttl + 2 && story.stops.count == story.notes.count)
        #expect(story.stops.last == story.script.entries.count - 1)
        #expect(story.notes.last?.contains(RouteProbe.path[probe.answerer].ip) == true)
    }
}

/// The measured RTO sentence against the math, with the samples at both extremes, the three
/// minimums and Karn's rule.
@Test func theEstimatorNoteSaysWhatTheSumDid() {
    var seed: UInt64 = 0x51ED_270B
    func next(_ bound: Int) -> Int { seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17; return Int(seed % UInt64(bound)) }
    var runs: [[Double]] = [[42, 42, 42, 42, 120, 120, 120, 42], Array(repeating: 5, count: 8), Array(repeating: 270, count: 8), [5, 270, 5, 270, 5, 270, 5, 270], [42, 42, 42, 42, 42, 42, 42, 46]]
    for _ in 0..<600 { runs.append((0..<8).map { _ in next(3) == 0 ? Double(5 + next(266)) : Double(40 + next(9)) }) }
    for samples in runs {
        for floor in [0.0, 200, 1000] {
            for karn in [true, false] {
                let estimate = RetransmissionTimeout(samples: samples, floor: floor, karn: karn)
                for (i, step) in estimate.steps.enumerated() {
                    let note = estimate.note(at: i, .en), before = i > 0 ? estimate.steps[i - 1] : nil, why = "\(samples), \(floor), \(karn), \(i): \(note)"
                    #expect(note.contains("for nothing") == step.spurious, "\(why)")
                    #expect(note.contains("the RTO doubles") == (step.timeout == 2 * step.before && step.discarded), "\(why)")
                    if note.contains("variation jumps") { #expect(step.variation > before!.variation && step.timeout > before!.timeout, "\(why)") }
                    if note.contains("variation shrinks") { #expect(step.variation < before!.variation, "\(why)") }
                    if note.contains("comes down") { #expect(step.timeout < before!.timeout && step.timeout > floor, "\(why)") }
                    if note.contains("the floor holds") { #expect(step.timeout == floor && step.smoothed + 4 * step.variation < floor, "\(why)") }
                    if note.contains("hardly moves") { #expect(abs(step.timeout - before!.timeout) < 7, "\(why)") }
                    if note.contains("**fast**") { #expect(step.sample < before!.smoothed, "\(why)") }
                    if note.contains("one eighth") { #expect(step.sample > before!.smoothed && abs(step.smoothed - before!.smoothed - (step.sample - before!.smoothed) / 8) < 1e-9, "\(why)") }
                }
            }
        }
    }
}
