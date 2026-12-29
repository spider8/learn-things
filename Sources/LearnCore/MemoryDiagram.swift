import Foundation

/// Um desenho da memória num ou mais pontos de um programa: os quadros da pilha à esquerda, o
/// heap à direita, ponteiros como setas. Escrito à mão nos capítulos, num bloco ```` ```memoria ````:
///
/// ```text
/// --- depois de `let s2 = s1;`
/// main
///   s1: movido
///   s2: -> a  len 8, cap 8
/// heap
///   a: [f e r r u g e m]
/// ```
///
/// `--- título` abre um passo (num desenho de um passo só, pode faltar). Uma linha sem recuo
/// abre um quadro da pilha, ou o heap. Dentro de um quadro, cada linha é `nome: valor`, e o
/// valor é um texto, `movido` (`moved` no inglês), ou `-> alvo` seguido de uma nota opcional. O alvo é um bloco do
/// heap (`a`), uma célula dele contando do zero (`a[4]`, para uma slice que começa no meio) ou
/// outra variável (`main.x`). No heap, cada linha é `id: [células]`, `id: texto` ou
/// `id: liberado` (`freed` no inglês). `sem dono` (`unowned`) antes das células diz que ninguém mais
/// aponta para o bloco, e o coletor de lixo ainda não passou.
public struct MemoryDiagram: Sendable, Hashable {
    public let steps: [Step]

    public struct Step: Sendable, Hashable {
        public let title: String?
        public let frames: [Frame]
        public let heap: [HeapBlock]
    }

    public struct Frame: Sendable, Hashable {
        public let name: String
        public let slots: [Slot]
    }

    public struct Slot: Sendable, Hashable {
        public let name: String
        public let value: Value
        /// O que vem depois do alvo de um ponteiro: `len 8, cap 8`.
        public let note: String?
    }

    public enum Value: Sendable, Hashable {
        case text(String)
        /// Alvo: o id de um bloco do heap, ou `quadro.variável`.
        case pointer(String)
        /// Valor movido para outro dono: o nome continua no quadro, mas não vale mais.
        case moved
    }

    public struct HeapBlock: Sendable, Hashable {
        public let id: String
        public let cells: [String]
        /// Memória já devolvida: quem aponta para cá aponta para lixo.
        public let freed: Bool
        /// Ninguém mais aponta para o bloco, e o coletor de lixo ainda não passou.
        public let orphan: Bool

        init(id: String, cells: [String], freed: Bool = false, orphan: Bool = false) {
            self.id = id
            self.cells = cells
            self.freed = freed
            self.orphan = orphan
        }
    }

    /// `language` é o das mensagens de erro: quem lê é o autor do capítulo, no app.
    public init(_ text: String, language: AppLanguage = .en) throws {
        func failure(_ line: Int, _ en: String, _ pt: String) -> DrawingParseError {
            DrawingParseError(line: line, message: language.t(en, pt), language: language)
        }

        var steps: [Step] = []
        var title: String?
        var frames: [Frame] = []
        var heap: [HeapBlock] = []
        var current: (name: String, slots: [Slot])?
        var inHeap = false
        var started = false

        func closeFrame() {
            if let frame = current { frames.append(Frame(name: frame.name, slots: frame.slots)) }
            current = nil
        }
        func closeStep() {
            closeFrame()
            if started || !frames.isEmpty || !heap.isEmpty {
                steps.append(Step(title: title, frames: frames, heap: heap))
            }
            title = nil
            frames = []
            heap = []
            inHeap = false
        }

        for (i, raw) in text.components(separatedBy: "\n").enumerated() {
            let n = i + 1
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if line.hasPrefix("---") {
                closeStep()
                started = true
                let rest = line.drop { $0 == "-" }.trimmingCharacters(in: .whitespaces)
                title = rest.isEmpty ? nil : rest
                continue
            }
            let indented = raw.first == " " || raw.first == "\t"
            if !indented {
                closeFrame()
                if line == "heap" {
                    inHeap = true
                } else {
                    inHeap = false
                    current = (line, [])
                }
                continue
            }
            guard let colon = line.firstIndex(of: ":") else {
                throw failure(n, "expected `name: value`", "esperava `nome: valor`")
            }
            let name = line[..<colon].trimmingCharacters(in: .whitespaces)
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty, !value.isEmpty else { throw failure(n, "empty name or value", "nome ou valor vazio") }

            if inHeap {
                if value == "liberado" || value == "freed" {
                    heap.append(HeapBlock(id: name, cells: [], freed: true))
                    continue
                }
                let mark = ["sem dono ", "unowned "].first { value.hasPrefix($0) }
                let content = value.dropFirst(mark?.count ?? 0).trimmingCharacters(in: .whitespaces)
                let cells = content.hasPrefix("[") && content.hasSuffix("]")
                    ? content.dropFirst().dropLast().split(separator: " ").map(String.init) : [content]
                heap.append(HeapBlock(id: name, cells: cells, orphan: mark != nil))
            } else {
                guard current != nil else { throw failure(n, "variable outside a frame", "variável fora de um quadro") }
                if value == "movido" || value == "moved" {
                    current!.slots.append(Slot(name: name, value: .moved, note: nil))
                } else if value.hasPrefix("->") {
                    let rest = value.dropFirst(2).trimmingCharacters(in: .whitespaces)
                    let parts = rest.split(separator: " ", maxSplits: 1)
                    guard let target = parts.first else { throw failure(n, "pointer without a target", "ponteiro sem alvo") }
                    let note = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespaces) : nil
                    current!.slots.append(Slot(name: name, value: .pointer(String(target)), note: note))
                } else {
                    current!.slots.append(Slot(name: name, value: .text(value), note: nil))
                }
            }
        }
        closeStep()
        guard !steps.isEmpty else { throw failure(1, "empty diagram", "desenho vazio") }

        for step in steps {
            let cells = step.heap.flatMap { block in block.cells.indices.map { "\(block.id)[\($0)]" } }
            let targets = Set(step.heap.map(\.id) + cells + step.frames.flatMap { f in f.slots.map { "\(f.name).\($0.name)" } })
            for frame in step.frames {
                for slot in frame.slots {
                    if case .pointer(let target) = slot.value, !targets.contains(target) {
                        let place = "\(frame.name).\(slot.name)", title = step.title ?? ""
                        throw failure(0, "\(place) points to \(target), which does not exist in step \(title)",
                                      "\(place) aponta para \(target), que não existe no passo \(title)")
                    }
                }
            }
        }
        self.steps = steps
    }
}
