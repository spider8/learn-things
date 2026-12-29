import Foundation

// Os modelos por trás das figuras dos capítulos de concorrência. Cada um segue uma regra do Go, e o
// `SketchTests` confere a regra rodando um programa no `go`.

/// Um canal de números, com quem envia de um lado e quem recebe do outro. Os números enviados são
/// 1, 2, 3…, e cada casa do buffer fica no lugar: quem anda são os índices, como na fila circular do Go.
package struct ChannelSketch: Equatable, Sendable {
    package enum Event: Equatable, Sendable {
        case idle
        /// O valor foi para uma casa do buffer.
        case stored(Int)
        /// O valor passou de uma goroutine para a outra, sem casa.
        case handed(Int)
        /// Quem envia parou com o valor na mão.
        case senderParked(Int)
        case receiverParked
        case received(Int)
        /// O valor saiu do buffer, e a vaga foi para o envio que esperava.
        case receivedAndRefilled(Int, stored: Int)
        case closed
        /// O fechamento acordou quem esperava um valor.
        case closedWakingReceiver
        /// Zero e `false`: o canal está fechado e vazio.
        case drained
        case panicSendOnClosed
        /// Fechar com alguém parado no envio: é essa goroutine que entra em pânico.
        case panicInWaitingSend
        case panicCloseOfClosed
    }

    package let capacity: Int
    package private(set) var slots: [Int?]
    package private(set) var sendIndex = 0
    package private(set) var receiveIndex = 0
    /// O valor na mão de quem parou no envio.
    package private(set) var waitingSend: Int?
    package private(set) var receiverWaits = false
    package private(set) var received: [Int] = []
    package private(set) var nextValue = 1
    package private(set) var isClosed = false
    package private(set) var last = Event.idle

    package init(capacity: Int, filled: Int = 0) {
        self.capacity = capacity
        slots = Array(repeating: nil, count: capacity)
        for _ in 0..<min(filled, capacity) { send() }
        last = .idle
    }

    package var count: Int { slots.compactMap { $0 }.count }

    /// Quem envia só tem uma goroutine: parada, ela não chega ao envio seguinte.
    package var canSend: Bool { waitingSend == nil }
    package var canReceive: Bool { !receiverWaits }

    package mutating func send() {
        guard canSend else { return }
        guard !isClosed else { last = .panicSendOnClosed; return }
        let value = nextValue
        nextValue += 1
        if receiverWaits {
            receiverWaits = false
            received.append(value)
            last = .handed(value)
        } else if count < capacity {
            store(value)
            last = .stored(value)
        } else {
            waitingSend = value
            last = .senderParked(value)
        }
    }

    package mutating func receive() {
        guard canReceive else { return }
        if count > 0, let value = slots[receiveIndex] {
            slots[receiveIndex] = nil
            receiveIndex = (receiveIndex + 1) % capacity
            received.append(value)
            last = .received(value)
            if let waiting = waitingSend {
                waitingSend = nil
                store(waiting)
                last = .receivedAndRefilled(value, stored: waiting)
            }
        } else if let value = waitingSend {
            waitingSend = nil
            received.append(value)
            last = .handed(value)
        } else if isClosed {
            last = .drained
        } else {
            receiverWaits = true
            last = .receiverParked
        }
    }

    package mutating func close() {
        guard !isClosed else { last = .panicCloseOfClosed; return }
        guard waitingSend == nil else { last = .panicInWaitingSend; return }
        isClosed = true
        last = receiverWaits ? .closedWakingReceiver : .closed
        receiverWaits = false
    }

    private mutating func store(_ value: Int) {
        slots[sendIndex] = value
        sendIndex = (sendIndex + 1) % capacity
    }
}

/// Um `select` com três canais: vence um dos prontos, sorteado.
package struct SelectSketch: Sendable {
    /// O que há além dos três canais.
    package enum Fallback: CaseIterable, Sendable { case none, `default`, timeout }
    package enum Outcome: Equatable, Sendable { case channel(Int), fallback, parked }

    package static func run(ready: Set<Int>, fallback: Fallback, using random: inout some RandomNumberGenerator) -> Outcome {
        if let winner = ready.sorted().randomElement(using: &random) { return .channel(winner) }
        // O prazo é mais um canal, que ainda não está pronto: quem não tem outro espera por ele.
        return fallback == .default ? .fallback : .parked
    }
}
