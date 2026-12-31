import LearnCore

/// Three frames of the full path, kept here so that a chapter does not have to run it. A test finds each of
/// them in the run it came from.
package enum FrameSample: String, CaseIterable, Sendable {
    case arp, dns, http

    package var scenario: PathScenario { self == .http ? .page : .dns }

    package func title(_ language: AppLanguage) -> String {
        switch self {
        case .arp: language.t("An ARP request", "Uma pergunta ARP")
        case .dns: language.t("A DNS answer", "Uma resposta DNS")
        case .http: language.t("A page request", "Um pedido de página")
        }
    }

    package var bytes: [UInt8] {
        let digits = switch self {
        case .arp: "ffffffffffff020000000002080600010800060400010200000000020a0000020000000000000a000001" + String(repeating: "00", count: 18)
        case .dns: "020000000002020000000001080045000049000040003e116ac5c0a807350a0000020035cf08003509e1"
            + "1d058180000100010000000003776562076578616d706c650000010001c00c000100010000012c0004c0a8070a"
        case .http: "02000000000202000000000108004500005d000040003e066addc0a807140a000002c7380050fffffe0d47cc0e2550187d0033b60000"
            + "474554202f20485454502f312e310d0a486f73743a2031302e302e302e320d0a436f6e6e656374696f6e3a20636c6f73650d0a0d0a"
        }
        return stride(from: 0, to: digits.count, by: 2).map { at in
            let start = digits.index(digits.startIndex, offsetBy: at)
            return UInt8(digits[start..<digits.index(start, offsetBy: 2)], radix: 16)!
        }
    }
}

/// How a program walks over a DNS answer to get to the address, one stop at a time.
package struct NameWalk: Sendable {
    package enum Stop: Hashable, Sendable {
        case header, size(Int, String), end, question, pointer(Int), record(size: Int), address(String)
    }

    package struct Step: Hashable, Sendable {
        package let stop: Stop
        /// Positions in the message.
        package let bytes: Range<Int>
        /// Where the pointer leads.
        package let target: Range<Int>?
    }

    package let message: [UInt8]
    package let steps: [Step]

    /// - message: an answer with one question and one address, as in `FrameSample.dns`.
    package init(_ message: [UInt8]) {
        self.message = message
        var steps = [Step(stop: .header, bytes: 0..<12, target: nil)], at = 12
        while message[at] != 0 {
            let size = Int(message[at])
            steps.append(Step(stop: .size(size, String(decoding: message[at + 1..<at + 1 + size], as: UTF8.self)), bytes: at..<at + 1 + size, target: nil))
            at += 1 + size
        }
        steps.append(Step(stop: .end, bytes: at..<at + 1, target: nil))
        steps.append(Step(stop: .question, bytes: at + 1..<at + 5, target: nil))
        let name = 12..<at + 1
        at += 5
        let target = Int(message[at] & 0x3F) << 8 | Int(message[at + 1])
        steps.append(Step(stop: .pointer(target), bytes: at..<at + 2, target: target..<name.upperBound))
        let size = Int(message[at + 10]) << 8 | Int(message[at + 11])
        steps.append(Step(stop: .record(size: size), bytes: at + 2..<at + 12, target: nil))
        steps.append(Step(stop: .address(message[at + 12..<at + 12 + size].map(String.init).joined(separator: ".")), bytes: at + 12..<at + 12 + size, target: nil))
        self.steps = steps
    }
}
