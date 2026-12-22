/// Quantas linhas da tela uma linha de código ocupa quando quebra nas palavras, com a continuação
/// recuada sob o começo dela.
public enum CodeWrap {
    /// O recuo da continuação, além do da própria linha.
    static let hanging = 2

    public static func rows(of line: Substring, width: Int) -> Int {
        guard width > 0, line.count > width else { return 1 }
        let indent = line.prefix { $0 == " " }.count
        let continuation = max(width - indent - hanging, 10)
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
