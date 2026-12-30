import Foundation

/// Onde uma linha de código que não cabe na largura quebra, e onde começa a continuação dela.
public enum CodeWrap {
    /// O recuo da continuação, além do da própria linha.
    public static let hanging = 2

    /// Em que coluna a continuação começa. Com o recuo inteiro, um código bem recuado numa coluna estreita ficava
    /// com uma letra por linha: ela nunca passa de um terço da largura.
    public static func continuation(indent: Int, width: Int) -> Int { min(indent + hanging, max(width / 3, hanging)) }

    /// Quanto do recuo aparece, para o mais fundo não passar de pouco menos da metade da largura. Encolhem todos juntos, em
    /// colunas inteiras por nível: assim cada linha continua à direita de quem a contém, e a continuação, à direita dela.
    public static func indentScale(deepest: Int, level: Int, width: Int) -> Double {
        let room = Double(width) * 0.45
        guard level > 0, Double(deepest) > room else { return 1 }
        return max((Double(level) * room / Double(deepest)).rounded(.down), 1) / Double(level)
    }

    /// Antes de que letra quebrar uma linha da tela que começa em `start`, quando a letra `overflow` já não cabe: no último
    /// espaço, ou no último símbolo, e só sem nenhum dos dois no meio da palavra.
    public static func breakPoint(in text: NSString, from start: Int, overflow: Int) -> Int {
        var ink = start
        while ink < overflow, isBlank(text.character(at: ink)) { ink += 1 }
        var symbol: Int?
        for index in stride(from: overflow, to: ink, by: -1) {
            if isBlank(text.character(at: index - 1)) { return index }
            if symbol == nil, index < text.length, splits(text, at: index) { symbol = index }
        }
        return symbol ?? overflow
    }

    public static func rows(of line: Substring, width: Int) -> Int {
        guard width > 0, line.utf16.count > width else { return 1 }
        let text = String(line) as NSString
        let continuation = continuation(indent: line.prefix { $0 == " " }.count, width: width)
        var rows = 1, start = 0, room = width
        while start + room < text.length {
            var overflow = start + room
            // Os espaços no fim de uma linha da tela não ocupam lugar.
            while overflow < text.length, isBlank(text.character(at: overflow)) { overflow += 1 }
            if overflow == text.length { break }
            start = max(breakPoint(in: text, from: start, overflow: overflow), start + 1)
            room = max(width - continuation, 1)
            rows += 1
        }
        return rows
    }

    private static func isBlank(_ unit: unichar) -> Bool { unit == 0x20 || unit == 0x09 }

    private static let after = Set(",;({=|&/+".utf16), before = Set(".$".utf16), digits = Set("0123456789".utf16)
    private static let dollar = "$".utf16.first!, dot = ".".utf16.first!

    /// Um símbolo separa aqui. Os que andam juntos (`&&`, `=>`, `()`, `${`, `..`) e o ponto de um número não se partem.
    private static func splits(_ text: NSString, at index: Int) -> Bool {
        let left = text.character(at: index - 1), right = text.character(at: index)
        if before.contains(right) { return left != right && !(right == dot && digits.contains(left)) && !"({".utf16.contains(left) }
        guard after.contains(left), left != right, !"=>)}".utf16.contains(right) else { return false }
        return !("({".utf16.contains(left) && index > 1 && text.character(at: index - 2) == dollar)
    }
}
