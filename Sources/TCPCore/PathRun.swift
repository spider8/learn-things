import Foundation
import LearnCore
import PieceCore

/// What ana's computer does in the full path.
public enum PathScenario: String, CaseIterable, Sendable, Identifiable {
    case ping, trace, dns, page, book, burst

    public var id: String { rawValue }

    public func title(_ language: AppLanguage) -> String {
        switch self {
        case .ping: "Ping"
        case .trace: "Traceroute"
        case .dns: "DNS"
        case .page: language.t("A page", "Uma página")
        case .book: language.t("A long page", "Uma página longa")
        case .burst: language.t("A burst", "Uma rajada")
        }
    }

    public func summary(_ language: AppLanguage) -> String {
        switch self {
        case .ping: language.t("ana asks web whether it is there, twice. The first time she still does not know the router's MAC.",
                               "ana pergunta a web se está aí, duas vezes. Na primeira ela ainda não sabe o MAC do roteador.")
        case .trace: language.t("ana sends pings with a TTL of 1, 2 and 3, and each router where one dies gives its address away.",
                                "ana manda pings com TTL 1, 2 e 3, e cada roteador onde um morre entrega o próprio endereço.")
        case .dns: language.t("ana asks for the address of web.example in one UDP datagram.",
                              "ana pergunta o endereço de web.example num datagrama UDP.")
        case .page: language.t("rita opens a page that ana serves: TCP and HTTP, on top of your driver.",
                               "rita abre uma página servida por ana: TCP e HTTP, em cima do seu driver.")
        case .book: language.t("rita opens a page of 6,000 bytes. It takes more frames than the send ring has slots.",
                               "rita abre uma página de 6.000 bytes. São mais quadros do que as vagas do anel de envio.")
        case .burst: language.t("web sends 12 pings in a row, and ana has 8 empty buffers.",
                                "web manda 12 pings seguidos, e ana tem 8 buffers vazios.")
        }
    }
}

/// What goes wrong around the driver, on purpose.
public enum PathFault: String, CaseIterable, Sendable, Identifiable {
    case late, hold, short, flip

    public var id: String { rawValue }

    public func title(_ language: AppLanguage) -> String {
        switch self {
        case .late: language.t("Late interrupts", "Interrupções atrasadas")
        case .hold: language.t("The card holds the sent buffers", "A placa segura os buffers enviados")
        case .short: language.t("A wrong length", "Um tamanho errado")
        case .flip: language.t("A flipped bit", "Um bit virado")
        }
    }

    public func summary(_ language: AppLanguage) -> String {
        switch self {
        case .late: language.t("each one arrives 3 ms after the frame", "cada uma chega 3 ms depois do quadro")
        case .hold: language.t("they come back 5 ms later, and the ring fills up", "eles voltam 5 ms depois, e o anel enche")
        case .short: language.t("the card says one frame has only 20 bytes", "a placa diz que um quadro tem só 20 bytes")
        case .flip: language.t("one bit changes on the cable", "um bit muda no cabo")
        }
    }
}

/// The full path of a scenario, event by event, as `path.ts` returns it.
public struct PathRun: Hashable, Sendable, Decodable {
    /// Where an event happens, from the application to what is past the cable.
    public enum Layer: String, CaseIterable, Hashable, Sendable, Decodable {
        case app, transport, ip, link, driver, card, cable, outside
    }

    public enum Way: String, Hashable, Sendable, Decodable { case down, up }

    public struct Slot: Hashable, Sendable, Decodable {
        /// `card`: the card owns it. `done`: the card gave it back and the driver has not taken it yet.
        public enum State: String, Hashable, Sendable, Decodable { case empty, card, done }
        public let state: State
        public let frame: Int?
    }

    public struct Event: Hashable, Sendable, Decodable {
        /// Virtual microseconds.
        public let t: Int
        public let layer: Layer
        public let way: Way?
        public let title: String
        public let detail: String?
        public let frame: Int?
        public let bad: Bool
        /// The two rings after the event.
        public let send: [Slot]
        public let receive: [Slot]
        public let interrupts: Bool
        /// Frames waiting for a slot of the send ring.
        public let backlog: Int
    }

    public struct Counters: Hashable, Sendable, Decodable {
        public let interrupts: Int
        public let polls: Int
        public let dropped: Int
        public let refused: Int
    }

    /// The scenario got what it wanted.
    public let ok: Bool
    public let text: String
    public let crash: Crash?
    public let events: [Event]
    public let frames: [[UInt8]]
    public let counters: Counters

    /// The virtual clock, in milliseconds with one decimal place.
    public static func clock(_ microseconds: Int, _ language: AppLanguage) -> String {
        (Double(microseconds) / 1000).formatted(.number.precision(.fractionLength(2)).locale(language.locale)) + " ms"
    }
}
