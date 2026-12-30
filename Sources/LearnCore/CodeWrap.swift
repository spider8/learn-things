/// Quantas linhas da tela uma linha de código ocupa quando quebra nas palavras, com a continuação
/// recuada sob o começo dela.
public enum CodeWrap {
    /// O recuo da continuação, além do da própria linha.
    private static let hanging = 2

    /// Em que coluna a continuação começa. Com o recuo inteiro, um código bem recuado numa coluna estreita ficava
    /// com uma letra por linha: ela nunca passa de um terço da largura.
    public static func continuation(indent: Int, width: Int) -> Int { min(indent + hanging, max(width / 3, hanging)) }

    public static func rows(of line: Substring, width: Int) -> Int {
        guard width > 0, line.count > width else { return 1 }
        let indent = line.prefix { $0 == " " }.count
        let continuation = max(width - continuation(indent: indent, width: width), 1)
        var rows = 1, room = width - indent
        var startsRow = true
        for part in line.dropFirst(indent).split(separator: " ", omittingEmptySubsequences: false) {
            if part.count > room, !startsRow {
                rows += 1
                room = continuation
            }
            // Uma palavra maior que a linha quebra no meio.
            var left = part.count
            while left > room {
                left -= max(room, 0)
                rows += 1
                room = continuation
            }
            room -= left + 1
            startsRow = false
        }
        return rows
    }
}
