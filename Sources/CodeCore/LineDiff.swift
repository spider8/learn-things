/// Duas saídas alinhadas linha a linha: uma linha a mais no começo não faz as outras parecerem erradas.
public struct LineDiff: Sendable, Hashable {
    /// As linhas do esperado que não vieram, contadas do zero.
    public let missing: Set<Int>
    /// As linhas do obtido que não têm par no esperado.
    public let extra: Set<Int>

    public init(expected: [String], got: [String]) {
        var missing: Set<Int> = [], extra: Set<Int> = []
        for change in got.difference(from: expected) {
            switch change {
            case .remove(let offset, _, _): missing.insert(offset)
            case .insert(let offset, _, _): extra.insert(offset)
            }
        }
        self.missing = missing
        self.extra = extra
    }
}
