import Foundation

/// Uma árvore de pastas, num bloco ```` ```pastas ````:
///
/// ```text
/// loja/
///   main.go          package main
///   preco/
///     preco.go       package preco
/// ```
///
/// Cada nível é um recuo de dois espaços, e o nome de uma pasta termina em `/`. Depois de dois ou
/// mais espaços vem uma nota, opcional.
public struct FolderTree: Sendable, Hashable {
    /// Em profundidade, cada pasta antes do que está nela.
    public let entries: [Entry]

    public struct Entry: Sendable, Hashable {
        public let name: String
        public let depth: Int
        public let note: String?
        public var isFolder: Bool { name.hasSuffix("/") }
    }

    public init(_ text: String, language: AppLanguage = .en) throws(DrawingParseError) {
        func failure(_ line: Int, _ en: String, _ pt: String) -> DrawingParseError {
            DrawingParseError(line: line, message: language.t(en, pt), language: language)
        }
        var entries: [Entry] = []
        for (i, line) in text.components(separatedBy: "\n").enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            let indent = line.prefix { $0 == " " }.count
            guard indent.isMultiple(of: 2), line.dropFirst(indent).first != "\t" else {
                throw failure(i + 1, "each level is two spaces", "cada nível são dois espaços")
            }
            let depth = indent / 2
            // Só se entra numa pasta, e um nível de cada vez.
            if let last = entries.last {
                if depth > last.depth, !last.isFolder {
                    throw failure(i + 1, "\(last.name) is a file: a folder ends in /", "\(last.name) é um arquivo: uma pasta termina em /")
                }
                guard depth <= last.depth + 1 else {
                    throw failure(i + 1, "skipped a level", "pulou um nível")
                }
            } else if depth > 0 {
                throw failure(i + 1, "the first line has no indent", "a primeira linha não tem recuo")
            }
            let parts = trimmed.split(separator: /\s{2,}/, maxSplits: 1).map(String.init)
            entries.append(Entry(name: parts[0], depth: depth, note: parts.count > 1 ? parts[1] : nil))
        }
        guard !entries.isEmpty else { throw failure(0, "empty tree", "árvore vazia") }
        self.entries = entries
    }

    /// Se, depois desta linha, ainda vem algo na mesma pasta do nível `depth`: a haste segue para baixo.
    public func goesOn(after index: Int, depth: Int) -> Bool {
        entries[(index + 1)...].first { $0.depth <= depth }?.depth == depth
    }
}
