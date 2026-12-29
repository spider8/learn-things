import LearnCore
import Testing
@testable import TCPCore
@testable import TCPUI

/// O que a figura do checksum afirma: um bit virado é pego; duas palavras trocadas e dois erros que se anulam, não.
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
    var swapped = web, cancelled = web
    swapped.swap()
    cancelled.cancel()
    #expect(swapped.accepted && !swapped.untouched && cancelled.accepted && !cancelled.untouched)
    // O que o capítulo diz de quem confere: o cabeçalho que ana mandou, com o checksum dela, também dá FFFF.
    #expect(InternetChecksum.fold(InternetChecksum.sum(ana.words) + 0x691C) == 0xFFFF)
}

@Test(arguments: LastAck.Case.allCases)
func theEndOfTheConnectionKeepsItsClock(chosen: LastAck.Case) {
    let ending = LastAck.of(chosen), delay = 21
    for language in AppLanguage.allCases { #expect(LastAck.notes(chosen, language).count == ending.moments.count) }
    #expect(ending.moments.map(\.time) == ending.moments.map(\.time).sorted())
    for segment in ending.segments { #expect(segment.arrival.map { $0 - segment.sent == delay } ?? true) }
    #expect(ending.moments.last?.web == .closed && ending.moments.last?.ana == .closed)
    // O FIN repetido sai um RTO depois do primeiro, e quem o recebe responde na hora.
    let fins = ending.segments.filter { !$0.fromAna }
    if chosen == .arrives { #expect(fins.count == 1) } else {
        #expect(fins.map(\.sent) == [21, 1021] && ending.segments.last?.sent == fins.last?.arrival)
    }
    #expect(ending.segments.last?.label == (chosen == .gone ? "RST" : "ACK"))
    // O TIME_WAIT recomeça a contar no último FIN, e dura 60 s.
    #expect(ending.wait.map { $0.upperBound - $0.lowerBound } == (chosen == .gone ? nil : 60_000))
    #expect(ending.wait?.lowerBound == (chosen == .gone ? nil : ending.segments.last?.sent))
    #expect(ending.moments.contains { $0.ana == .timeWait } == (chosen != .gone))
}

/// O roteiro de cada combinação do Nagle tem um passo para cada nota, e conta o tempo até a resposta.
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
