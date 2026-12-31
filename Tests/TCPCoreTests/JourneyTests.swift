import LearnCore
import Testing
@testable import TCPCore
@testable import TCPUI

/// The journey of the 24 bytes: each step touches one envelope only, and the TTL is that of the
/// network's frames.
@MainActor @Test func theJourneyOpensAndClosesOneEnvelopeAtATime() {
    let journey = LayerStop.journey
    for (before, after) in zip(journey, journey.dropFirst()) {
        if before.machine == after.machine {
            #expect(abs(before.wraps - after.wraps) == 1 && abs(before.layer.rawValue - after.layer.rawValue) == 1)
        } else {
            // Between machines, only over the wire: Ethernet to Ethernet, and the frame doesn't change.
            #expect(before.layer == .ethernet && after.layer == .ethernet && before.wraps == 3 && after.wraps == 3 && before.ttl == after.ttl)
        }
    }
    for stop in journey {
        #expect(stop.wraps == 3 - stop.layer.rawValue)
        #expect((stop.ttl != nil) == (stop.wraps >= 2))
    }
    let sent = journey.filter { $0.layer == .ethernet && $0.wraps == 3 }.compactMap(\.ttl)
    #expect(sent == [64, 64, 63, 63] && LayersFigures.hops.map(\.ttl) == [64, 63])
    for lang in AppLanguage.allCases { #expect(LayerStop.notes(lang).count == journey.count) }
}

/// Tap or click any field, on both sides of r1: the text has to cite the value that is in the bytes.
@MainActor @Test(arguments: AppLanguage.allCases)
func everyHeaderFieldTellsItsValue(lang: AppLanguage) {
    let first = SYNFrame(afterRouter: false), second = SYNFrame(afterRouter: true)
    let changed = SYNFrame.fields.filter { first.value($0) != second.value($0) }.map(\.id)
    #expect(changed == ["to", "from", "ttl", "ipsum"])
    let ttl = SYNFrame.fields.first { $0.id == "ttl" }!
    #expect(HeaderFieldStory(ttl, in: first, lang: lang).value == "64" && HeaderFieldStory(ttl, in: second, lang: lang).value == "63")
    let expected = ["seq": "4294966796", "src": "10.0.0.2", "dst": "192.168.7.10", "ipsum": "0x691C", "sum": "0x9F80", "sport": "50000", "from": "02:00:00:00:00:02"]
    for (id, value) in expected {
        #expect(HeaderFieldStory(SYNFrame.fields.first { $0.id == id }!, in: first, lang: lang).value == value)
    }
    for layer in SYNFrame.Layer.allCases {
        let bits = SYNFrame.fields.filter { $0.layer == layer }.reduce(0) { $0 + $1.bits }
        #expect(bits == first.bytes(layer).count * 8)
    }
}
