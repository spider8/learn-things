import Foundation

/// O diagrama entidade-relacionamento de um schema: as tabelas, as chaves estrangeiras e onde cada coisa
/// é desenhada. Tudo vem do catálogo, então vale também para as tabelas que o aluno criou.
public struct SchemaDiagram: Sendable, Hashable {
    public struct Column: Sendable, Hashable {
        public let name: String
        public let type: String
        public let isPrimary: Bool
        public let isForeign: Bool

        /// "PK · integer", "PK, FK · integer".
        public var note: String {
            let keys = [isPrimary ? "PK" : nil, isForeign ? "FK" : nil].compactMap(\.self).joined(separator: ", ")
            return keys.isEmpty ? type : keys + " · " + type
        }
    }

    public struct Table: Sendable, Hashable {
        public let name: String
        /// `nil` na tabela de outro schema, que entra só com o nome.
        public let rows: Int?
        public var columns: [Column] = []
    }

    /// Uma chave estrangeira. Numa composta, `column` é a primeira coluna.
    public struct Link: Sendable, Hashable {
        public let from: String
        public let column: String
        public let to: String
        public let toColumn: String
    }

    public let tables: [Table]
    public let links: [Link]

    /// Os nomes curtos que o próprio PostgreSQL aceita, para a coluna caber na caixa.
    static func shortType(_ type: String) -> String {
        type.replacingOccurrences(of: #"^timestamp(\(\d\))? with time zone"#, with: "timestamptz$1", options: .regularExpression)
            .replacingOccurrences(of: " without time zone", with: "")
            .replacingOccurrences(of: "character varying", with: "varchar")
            .replacingOccurrences(of: "character(", with: "char(")
    }

    // MARK: Posições

    public static let gap = CGSize(width: 44, height: 20)
    public static let headerHeight: CGFloat = 25
    public static let rowHeight: CGFloat = 16
    static let margin: CGFloat = 14

    public struct Layout: Sendable {
        public var size: CGSize = .zero
        public var boxes: [String: CGRect] = [:]
        /// O caminho de cada chave estrangeira, da coluna que referencia até a referenciada. Os pontos vêm aos
        /// pares: entre um par e outro a linha faz a curva no vão das colunas.
        public var wires: [(link: Link, points: [CGPoint])] = []
    }

    /// A largura de todas as caixas: a do maior par nome e tipo, em letras monoespaçadas de `character`.
    public func boxWidth(character: CGFloat) -> CGFloat {
        var letters = 0
        for table in tables {
            letters = max(letters, table.name.count + (table.rows == nil ? 0 : 14))
            for column in table.columns { letters = max(letters, column.name.count + column.note.count + 3) }
        }
        return min(max(CGFloat(letters) * character + 18, 150), 250).rounded(.up)
    }

    /// Quem é referenciado fica à esquerda de quem referencia, em até `columns` colunas. Cada grupo de
    /// tabelas ligadas é arrumado à parte e posto no lugar mais alto em que cabe.
    public func layout(boxWidth: CGFloat, columns: Int) -> Layout {
        var out = Layout()
        let groups = groups()
        let across = max(columns, groups.map(\.count).max() ?? 1, 1)
        var bottoms = [CGFloat](repeating: 0, count: across)
        let pitch = boxWidth + Self.gap.width
        for group in groups {
            let first = (0...(across - group.count)).min { a, b in
                bottoms[a..<(a + group.count)].max()! < bottoms[b..<(b + group.count)].max()!
            }!
            let top = bottoms[first..<(first + group.count)].max()!
            var slots: [Item: CGRect] = [:]
            for (k, column) in group.enumerated() {
                var y = top
                for item in column {
                    let rect = CGRect(x: Self.margin + CGFloat(first + k) * pitch, y: Self.margin + y, width: boxWidth, height: height(item))
                    slots[item] = rect
                    if case .table(let name) = item { out.boxes[name] = rect }
                    y += rect.height + Self.gap.height
                }
                bottoms[first + k] = y
            }
            wire(group, slots, &out)
        }
        out.size = CGSize(width: Self.margin * 2 + CGFloat(across) * pitch - Self.gap.width,
                          height: Self.margin * 2 + max(0, (bottoms.max() ?? 0) - Self.gap.height))
        return out
    }

    /// O que ocupa lugar numa coluna: uma tabela, ou a passagem de uma linha que segue para a coluna seguinte.
    private enum Item: Hashable { case table(String), passage(Link, Int) }

    private func height(_ item: Item) -> CGFloat {
        guard case .table(let name) = item else { return 4 }
        let count = tables.first { $0.name == name }?.columns.count ?? 0
        return Self.headerHeight + (count == 0 ? 0 : CGFloat(count) * Self.rowHeight + 6)
    }

    /// As tabelas ligadas entre si, cada grupo dividido em colunas; os maiores primeiro.
    private func groups() -> [[[Item]]] {
        var levels: [String: Int] = [:]
        func level(_ name: String, _ path: Set<String>) -> Int {
            if let known = levels[name] { return known }
            let parents = links.filter { $0.from == name && !path.contains($0.to) && $0.to != name }.map(\.to)
            let found = parents.map { level($0, path.union([name])) + 1 }.max() ?? 0
            levels[name] = found
            return found
        }
        for table in tables { _ = level(table.name, []) }

        var rest = tables.map(\.name)
        var out: [[[Item]]] = []
        while let seed = rest.first {
            var members: Set = [seed], queue = [seed]
            while let name = queue.popLast() {
                for link in links where link.from == name || link.to == name {
                    for other in [link.from, link.to] where members.insert(other).inserted { queue.append(other) }
                }
            }
            let names = rest.filter(members.contains)
            rest.removeAll(where: members.contains)
            var columns = [[Item]](repeating: [], count: (names.map { levels[$0]! }.max() ?? 0) + 1)
            for name in names { columns[levels[name]!].append(.table(name)) }
            for link in links where members.contains(link.from) {
                let from = levels[link.from]!, to = levels[link.to]!
                if from > to + 1 { for k in (to + 1)..<from { columns[k].append(.passage(link, k)) } }
            }
            out.append(untangled(columns))
        }
        return out.enumerated().sorted { ($1.element.count, $0.offset) < ($0.element.count, $1.offset) }.map(\.element)
    }

    /// Cada item na altura média dos vizinhos, algumas vezes nos dois sentidos: é o que desfaz os cruzamentos.
    private func untangled(_ columns: [[Item]]) -> [[Item]] {
        var columns = columns
        func neighbors(_ item: Item, _ step: Int) -> [Item] {
            func along(_ link: Link, at k: Int) -> Item {
                let target = k + step
                let passage = Item.passage(link, target)
                if columns.indices.contains(target), columns[target].contains(passage) { return passage }
                return .table(step < 0 ? link.to : link.from)
            }
            switch item {
            case .passage(let link, let k): return [along(link, at: k)]
            case .table(let name):
                let k = columns.firstIndex { $0.contains(item) }!
                return links.filter { (step < 0 ? $0.from : $0.to) == name && $0.from != $0.to }.map { along($0, at: k) }
            }
        }
        for round in 0..<6 {
            let step = round.isMultiple(of: 2) ? -1 : 1
            for k in step < 0 ? Array(columns.indices) : columns.indices.reversed() where columns.indices.contains(k + step) {
                let place = Dictionary(uniqueKeysWithValues: columns[k + step].enumerated().map { ($1, CGFloat($0)) })
                let mean = columns[k].enumerated().map { index, item -> CGFloat in
                    let near = neighbors(item, step).compactMap { place[$0] }
                    return near.isEmpty ? CGFloat(index) : near.reduce(0, +) / CGFloat(near.count)
                }
                columns[k] = columns[k].indices.sorted { (mean[$0], $0) < (mean[$1], $1) }.map { columns[k][$0] }
            }
        }
        return columns
    }

    private func wire(_ group: [[Item]], _ slots: [Item: CGRect], _ out: inout Layout) {
        func row(_ table: String, _ column: String) -> CGFloat {
            let box = slots[.table(table)]!
            guard let k = tables.first(where: { $0.name == table })?.columns.firstIndex(where: { $0.name == column }) else { return box.midY }
            return box.minY + Self.headerHeight + 3 + (CGFloat(k) + 0.5) * Self.rowHeight
        }
        for link in links {
            guard let from = slots[.table(link.from)], let to = slots[.table(link.to)] else { continue }
            let start = CGPoint(x: from.minX, y: row(link.from, link.column)), end = CGPoint(x: to.maxX, y: row(link.to, link.toColumn))
            // Dentro da mesma coluna (a tabela que referencia a si mesma, ou um ciclo) a volta é pela direita.
            guard from.minX > to.minX else {
                out.wires.append((link, [CGPoint(x: from.maxX, y: start.y), end]))
                continue
            }
            var points = [start]
            for k in group.indices.reversed() {
                guard let passage = slots[.passage(link, k)] else { continue }
                points += [CGPoint(x: passage.maxX, y: passage.midY), CGPoint(x: passage.minX, y: passage.midY)]
            }
            out.wires.append((link, points + [end]))
        }
    }
}
