import Foundation

/// Como os campos de uma struct ficam na memória, num bloco ```` ```alinhamento ````:
///
/// ```text
/// --- Espalhada
/// Ativo: bool 1
/// Saldo: int64 8
/// ```
///
/// `--- nome` abre uma struct, e cada linha é `campo: tipo bytes`. O preenchimento e o tamanho
/// saem da conta do compilador: um campo começa num múltiplo do próprio tamanho, e a struct termina
/// num múltiplo do maior deles.
public struct StructLayout: Sendable, Hashable {
    public static let word = 8

    public let name: String
    public let fields: [Field]
    public let size: Int

    public struct Field: Sendable, Hashable {
        public let name: String
        public let type: String
        public let size: Int
        public let offset: Int
    }

    /// Um pedaço de uma palavra: um campo, ou bytes de preenchimento.
    public struct Segment: Sendable, Hashable {
        public let field: Field?
        public let count: Int
    }

    init(name: String, fields: [(name: String, type: String, size: Int)]) {
        var offset = 0
        var placed: [Field] = []
        for field in fields {
            offset = offset.roundedUp(to: field.size)
            placed.append(Field(name: field.name, type: field.type, size: field.size, offset: offset))
            offset += field.size
        }
        self.name = name
        self.fields = placed
        size = offset.roundedUp(to: fields.map(\.size).max() ?? 1)
    }

    /// A struct em palavras de 8 bytes. Nenhum campo passa de uma palavra para a outra, porque todos
    /// começam num múltiplo do próprio tamanho; a última pode ter menos de 8 bytes.
    public var words: [[Segment]] {
        stride(from: 0, to: size, by: Self.word).map { start in
            let end = min(start + Self.word, size)
            var segments: [Segment] = []
            var at = start
            for field in fields where (start..<end).contains(field.offset) {
                if field.offset > at { segments.append(Segment(field: nil, count: field.offset - at)) }
                segments.append(Segment(field: field, count: field.size))
                at = field.offset + field.size
            }
            if at < end { segments.append(Segment(field: nil, count: end - at)) }
            return segments
        }
    }

    public static func parse(_ text: String, language: AppLanguage = .en) throws(DrawingParseError) -> [StructLayout] {
        func failure(_ line: Int, _ en: String, _ pt: String) -> DrawingParseError {
            DrawingParseError(line: line, message: language.t(en, pt), language: language)
        }
        var structs: [(line: Int, name: String, fields: [(name: String, type: String, size: Int)])] = []
        for (i, raw) in text.components(separatedBy: "\n").enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if line.hasPrefix("---") {
                let name = line.drop { $0 == "-" }.trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty else { throw failure(i + 1, "struct without a name", "struct sem nome") }
                structs.append((i + 1, name, []))
                continue
            }
            guard !structs.isEmpty else { throw failure(i + 1, "expected `--- name` first", "esperava `--- nome` antes") }
            guard let match = line.wholeMatch(of: /([^:\s]+)\s*:\s*(\S+)\s+(\d+)/) else {
                throw failure(i + 1, "expected `field: type bytes`", "esperava `campo: tipo bytes`")
            }
            guard let size = Int(match.3), [1, 2, 4, 8].contains(size) else {
                throw failure(i + 1, "a field has 1, 2, 4 or 8 bytes", "um campo tem 1, 2, 4 ou 8 bytes")
            }
            structs[structs.count - 1].fields.append((String(match.1), String(match.2), size))
        }
        guard !structs.isEmpty else { throw failure(0, "empty drawing", "desenho vazio") }
        if let empty = structs.first(where: { $0.fields.isEmpty }) {
            throw failure(empty.line, "\(empty.name) has no fields", "\(empty.name) não tem campos")
        }
        return structs.map { StructLayout(name: $0.name, fields: $0.fields) }
    }
}

private extension Int {
    func roundedUp(to multiple: Int) -> Int { (self + multiple - 1) / multiple * multiple }
}
