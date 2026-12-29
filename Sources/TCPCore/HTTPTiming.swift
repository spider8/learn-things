import Foundation

// As contas de tempo das figuras do HTTP: quem espera por quem, em ms ou em quadros.

/// Os mesmos recursos pedidos de quatro jeitos. Uma linha por recurso, como o painel de rede de um
/// navegador: quanto ele esperou a vez, o aperto de mãos, a ida e volta e, se a resposta ficou pronta
/// antes de poder sair, quanto ela ficou presa.
public struct ConnectionPlan: Equatable, Sendable {
    public enum Mode: CaseIterable, Sendable { case closes, keeps, pipelines, six }
    public enum Phase: Equatable, Sendable { case handshake, exchange, thinking, blocked }

    public struct Span: Equatable, Sendable {
        public let phase: Phase
        public let start: Int
        public let end: Int
    }

    public struct Row: Equatable, Identifiable, Sendable {
        public let id: Int
        public let connection: Int
        public let spans: [Span]
        public var end: Int { spans.last?.end ?? 0 }
    }

    public let rows: [Row]
    public let connections: Int
    public var total: Int { rows.map(\.end).max() ?? 0 }

    /// - slow: quanto o servidor demora para montar a primeira resposta; as outras saem na hora.
    public init(_ mode: Mode, count: Int, rtt: Int, slow: Int = 0) {
        func work(_ resource: Int) -> Int { resource == 0 ? slow : 0 }
        func exchange(_ resource: Int, at start: Int) -> [Span] {
            let sent = Span(phase: .exchange, start: start, end: start + rtt)
            return work(resource) == 0 ? [sent] : [sent, Span(phase: .thinking, start: sent.end, end: sent.end + work(resource))]
        }
        var rows: [Row] = []
        switch mode {
        case .closes:
            var now = 0
            for i in 0..<count {
                let spans = [Span(phase: .handshake, start: now, end: now + rtt)] + exchange(i, at: now + rtt)
                now = spans.last!.end
                rows.append(Row(id: i, connection: i, spans: spans))
            }
        case .keeps, .six:
            // Cada conexão nova paga o aperto de mãos; o recurso seguinte vai para a que ficar livre antes.
            var free = Array(repeating: 0, count: mode == .six ? min(6, count) : 1)
            var opened = Set<Int>()
            for i in 0..<count {
                let c = free.indices.min { (free[$0], $0) < (free[$1], $1) }!
                let hello = opened.insert(c).inserted ? [Span(phase: .handshake, start: free[c], end: free[c] + rtt)] : []
                let spans = hello + exchange(i, at: hello.last?.end ?? free[c])
                free[c] = spans.last!.end
                rows.append(Row(id: i, connection: c, spans: spans))
            }
        case .pipelines:
            // Todos os pedidos saem juntos; as respostas voltam na ordem, e a de trás espera a da frente.
            var last = 0
            for i in 0..<count {
                var spans = i == 0 ? [Span(phase: .handshake, start: 0, end: rtt)] : []
                spans += exchange(i, at: rtt)
                let ready = spans.last!.end
                if ready < last { spans.append(Span(phase: .blocked, start: ready, end: last)) }
                last = max(last, ready)
                rows.append(Row(id: i, connection: 0, spans: spans))
            }
        }
        self.rows = rows
        connections = Set(rows.map(\.connection)).count
    }
}

/// Um quadro (ou, no HTTP/1.1, o mesmo tanto de bytes) de uma das três respostas.
public struct StreamFrame: Hashable, Sendable {
    /// O número do fluxo: os abertos pelo cliente são ímpares.
    public let stream: Int
    /// A posição dele dentro da resposta, a contar de 0.
    public let index: Int
    public let isLast: Bool

    public init(stream: Int, index: Int, isLast: Bool) {
        self.stream = stream
        self.index = index
        self.isLast = isLast
    }
}

/// Três respostas num fio só: html (fluxo 1, 3 quadros), css (3, 2) e imagem (5, 4).
public enum FrameSchedule {
    public static let streams: [(id: Int, frames: Int)] = [(1, 3), (3, 2), (5, 4)]

    static func frame(_ stream: Int, _ index: Int) -> StreamFrame {
        StreamFrame(stream: stream, index: index, isLast: index == streams.first { $0.id == stream }!.frames - 1)
    }

    /// O HTTP/1.1: as respostas saem inteiras, na ordem dos pedidos. Nulo é o fio parado.
    /// - delay: em que instante o html fica pronto.
    public static func inOrder(delay: Int) -> [StreamFrame?] {
        Array(repeating: nil, count: delay) + streams.flatMap { stream in (0..<stream.frames).map { frame(stream.id, $0) } }
    }

    /// O HTTP/2: a cada instante sai um quadro do próximo fluxo que tem o que mandar.
    /// - first: um fluxo urgente, que passa à frente dos outros enquanto tiver quadros.
    public static func interleaved(delay: Int, first: Int? = nil) -> [StreamFrame?] {
        var sent = Dictionary(uniqueKeysWithValues: streams.map { ($0.id, 0) })
        var wire: [StreamFrame?] = [], turn = 0
        while sent.contains(where: { id, count in count < streams.first { $0.id == id }!.frames }) {
            let ready = { (i: Int) in sent[streams[i].id]! < streams[i].frames && (streams[i].id != 1 || wire.count >= delay) }
            let urgent = streams.indices.first { streams[$0].id == first && ready($0) }
            let next = urgent ?? (0..<streams.count).map { (turn + $0) % streams.count }.first(where: ready)
            guard let next else {
                wire.append(nil)
                continue
            }
            let id = streams[next].id
            wire.append(frame(id, sent[id]!))
            sent[id]! += 1
            if urgent == nil { turn = (next + 1) % streams.count }
        }
        return wire
    }

    /// Em que instante o último quadro do fluxo acaba de sair.
    public static func finish(_ stream: Int, in wire: [StreamFrame?]) -> Int {
        (wire.lastIndex { $0?.stream == stream } ?? -1) + 1
    }

    /// Os 9 bytes que abrem todo quadro do HTTP/2 (RFC 9113, seção 4.1): tamanho, tipo, flags e fluxo.
    public static func header(length: Int, endStream: Bool, stream: Int) -> [UInt8] {
        [UInt8(length >> 16 & 0xFF), UInt8(length >> 8 & 0xFF), UInt8(length & 0xFF), 0x00, endStream ? 0x01 : 0x00,
         UInt8(stream >> 24 & 0x7F), UInt8(stream >> 16 & 0xFF), UInt8(stream >> 8 & 0xFF), UInt8(stream & 0xFF)]
    }
}

/// Nove pacotes com um quadro cada, um deles perdido: o que cada receptor já entregou.
public struct HeadOfLine: Equatable, Sendable {
    public enum Status: Equatable, Sendable {
        case onTheWay, lost
        /// Chegou, mas espera um anterior.
        case held
        case delivered
    }

    public static let frames: [StreamFrame] = FrameSchedule.interleaved(delay: 0).compactMap { $0 }
    /// Um passo por chegada, o começo e a retransmissão.
    public static let lastStep = frames.count + 1

    public let lost: Int
    /// 0 é antes de tudo; `n` é depois da vez do pacote `n`; o último é a chegada do reenvio.
    public let step: Int

    public init(lost: Int, step: Int) {
        self.lost = lost
        self.step = step
    }

    public var resent: Bool { step >= Self.lastStep }
    private func arrived(_ i: Int) -> Bool { i == lost ? resent : i < step }

    private func status(_ i: Int, after before: [Int]) -> Status {
        guard arrived(i) else { return i == lost && step > i ? .lost : .onTheWay }
        return before.allSatisfy(arrived) ? .delivered : .held
    }

    /// Uma ordem só para tudo: o pacote espera todos os anteriores.
    public var tcp: [Status] { Self.frames.indices.map { i in status(i, after: Array(0..<i)) } }
    /// Uma ordem por fluxo: o pacote espera só os do fluxo dele.
    public var quic: [Status] {
        Self.frames.indices.map { i in status(i, after: (0..<i).filter { Self.frames[$0].stream == Self.frames[i].stream }) }
    }
}
