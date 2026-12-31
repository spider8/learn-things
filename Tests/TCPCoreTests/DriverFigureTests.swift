import LearnCore
import Testing
@testable import TCPCore

@Test(arguments: FrameSample.allCases)
func theSampleFramesAreInTheRunTheyCameFrom(_ sample: FrameSample) async throws {
    let runner = NetworkRunner(sources: try StackSources.load(from: StackSources.resourceDirectory))
    guard case .finished(let run) = await runner.runPath(sample.scenario, language: .en) else {
        Issue.record("the path did not finish")
        return
    }
    #expect(run.frames.contains(sample.bytes))
    let frame = DecodedFrame(sample.bytes, language: .en)
    #expect(frame.layers.allSatisfy { $0.fields.allSatisfy { !$0.isBad } })
    #expect(frame.layers.map(\.kind).contains([.arp: .arp, .dns: .dns, .http: .http][sample]!))
}

@Test func theNameWalkCoversTheWholeAnswer() {
    let walk = NameWalk(Array(FrameSample.dns.bytes[42...]))
    #expect(walk.steps.map(\.stop) == [
        .header, .size(3, "web"), .size(7, "example"), .end, .question, .pointer(12), .record(size: 4), .address("192.168.7.10"),
    ])
    #expect(walk.steps.flatMap(\.bytes) == Array(walk.message.indices))
    #expect(walk.steps[5].target == 12..<25)
}

@Test func operationsOnlyTouchTheMask() {
    for operation in BitOperation.allCases where operation != .look {
        for byte in UInt8.min...UInt8.max { #expect((operation(byte, 0x12) ^ byte) & ~0x12 == 0) }
    }
    #expect(BitOperation.on(0x02, 0x02) == 0x02 && BitOperation.flip(0x12, 0x02) == 0x10)
    #expect(TCPFlags.on(0x12) == ["ACK", "SYN"])
    #expect(SplitNumber(80).swapped == 20480 && SplitNumber(443).swapped == 47873 && SplitNumber(1500).swapped == 56325)
}

@Test func theRingRefusesWhatEachSideMayNotDo() {
    var ring = RingModel()
    ring.make(.reclaim)
    #expect(ring.outcome == .nothingPosted)
    ring.make(.transmit)
    #expect(ring.outcome == .idle)
    for _ in 0..<4 { ring.make(.post) }
    ring.make(.post)
    #expect(ring.outcome == .full)
    ring.make(.reclaim)
    #expect(ring.outcome == .stillWithCard)
    ring.make(.transmit)
    ring.make(.reclaim)
    #expect(ring.outcome == .reclaimed(frame: 1, slot: 0))
    ring.make(.post)
    #expect(ring.outcome == .posted(frame: 5, slot: 0) && ring.slots == [.card(5), .card(2), .card(3), .card(4)])
}

@Test func onlyOneCaseLosesTheFrame() {
    for order in InterruptRace.Order.allCases {
        for arrival in InterruptRace.Arrival.allCases {
            #expect(InterruptRace(order, arrival).noticed == !(order == .lookFirst && arrival == .between), "\(order) \(arrival)")
        }
    }
}
