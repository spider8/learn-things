/// A tabela `eventos` do capítulo 14, sem o servidor: em que página cada linha caiu e o que ela guarda. As figuras de
/// índice contam páginas com ela. `EventosTableTests` confere cada linha contra o `ctid` do servidor.
public struct EventosTable: Sendable {
    public static let shared = EventosTable()

    public static let rows = 200_000
    public static let users = 20_000
    /// A primeira linha de cada página.
    public let firsts: [Int]
    private let pages: [Int32]

    public var pageCount: Int { firsts.count }

    private init() {
        // O espaço de uma página depois do cabeçalho; cada linha gasta também 4 bytes de ponteiro.
        let space = 8192 - 24
        var firsts = [1], pages = [Int32](repeating: 0, count: Self.rows + 1), used = 0
        for id in 1...Self.rows {
            let size = Self.size(id) + 4
            if used + size > space {
                firsts.append(id)
                used = 0
            }
            used += size
            pages[id] = Int32(firsts.count - 1)
        }
        self.firsts = firsts
        self.pages = pages
    }

    public func page(_ id: Int) -> Int { Int(pages[id]) }
    /// A posição da linha na página dela, a partir de 1.
    public func position(_ id: Int) -> Int { id - firsts[page(id)] + 1 }
    public func rows(in page: Int) -> ClosedRange<Int> { firsts[page]...(page + 1 < firsts.count ? firsts[page + 1] - 1 : Self.rows) }

    public enum Kind: String, CaseIterable, Sendable { case view, click, compra, erro }

    public static func kind(_ id: Int) -> Kind {
        switch id % 1000 {
        case ..<700: .view
        case ..<950: .click
        case ..<995: .compra
        default: .erro
        }
    }

    public static func user(_ id: Int) -> Int { id * 7919 % users + 1 }

    /// Os minutos desde 1º de janeiro de 2025: um evento a cada dois.
    public static func minutes(_ id: Int) -> Int { id * 2 }

    /// Os bytes da linha no arquivo: cabeçalho e dois `int`, os textos, a data alinhada em 8, o valor das compras e o booleano.
    private static func size(_ id: Int) -> Int {
        func aligned(_ n: Int) -> Int { (n + 7) / 8 * 8 }
        let text = 32 + 1 + kind(id).rawValue.count + (id % 10 == 0 ? 0 : 3)
        return aligned(aligned(text) + 8 + (kind(id) == .compra ? 7 : 0) + 1)
    }
}
