import Foundation
import LearnCore

/// Um pipeline visto etapa por etapa: `cut -d, -f2 vendas.csv | sort | uniq -c` vira três
/// rodadas, `cut`, `cut | sort` e `cut | sort | uniq -c`, cada uma mostrando o que sai daquele
/// ponto do cano.
public struct PipelineTrace: Sendable, Hashable {
    /// O código que roda antes do pipeline em toda rodada (variáveis, arquivos criados).
    public let preamble: String
    /// O texto de cada etapa numa linha só, sem o `|`, para mostrar.
    public let stages: [String]
    /// O texto de cada etapa como está no código, com as quebras de linha: um `sed 'a\` ou um
    /// programa de `awk` de várias linhas só roda assim.
    let sources: [String]

    /// O script que mostra a saída depois da etapa `index` (contando do zero).
    public func script(through index: Int) -> String {
        let pipeline = sources[0...index].joined(separator: " | ")
        return preamble.isEmpty ? pipeline + "\n" : preamble + "\n" + pipeline + "\n"
    }

    /// O último comando do código, se ele for um pipeline de duas etapas ou mais. Um pipeline
    /// com here-document, ou que termina em `&`, não se divide.
    public static func find(in code: String) -> PipelineTrace? {
        let scan = Scanner(Array(code))
        guard let last = scan.commands.last else { return nil }
        let chars = scan.chars
        let body = String(chars[last.range])
        guard !last.hasHeredoc, !last.background, last.pipes.count >= 1 else { return nil }
        var stages: [String] = []
        var sources: [String] = []
        var from = last.range.lowerBound
        for pipe in last.pipes + [last.range.upperBound] {
            let text = String(chars[from..<pipe])
            stages.append(clean(text))
            sources.append(source(text))
            from = pipe + 1
        }
        guard stages.allSatisfy({ !$0.isEmpty }), !body.isEmpty else { return nil }
        let preamble = String(chars[..<last.range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        return PipelineTrace(preamble: preamble, stages: stages, sources: sources)
    }

    /// A etapa como está, sem os espaços das pontas e sem o `\` de continuação que levava ao
    /// `|`: a rodada junta as etapas com ` | ` na mesma linha.
    static func source(_ stage: String) -> String {
        var text = stage.trimmingCharacters(in: .whitespacesAndNewlines)
        while text.hasSuffix("\\") {
            text = String(text.dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return text
    }

    /// Junta as linhas continuadas (`\` no fim, ou um `|` que ficou na linha de cima) numa só.
    static func clean(_ stage: String) -> String {
        stage.replacingOccurrences(of: "\\\n", with: " ")
            .split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    /// Lê o código uma vez e marca onde cada comando de nível de cima começa e termina, e onde
    /// estão os `|` dele. Aspas, `$(...)`, comentários e blocos (`if … fi`, `for … done`, `{ }`,
    /// `( )`) são atravessados sem quebrar nada no meio.
    struct Scanner {
        struct Command {
            var range: Range<Int>
            var pipes: [Int]
            var hasHeredoc: Bool
            var background: Bool
        }

        let chars: [Character]
        private(set) var commands: [Command] = []

        init(_ chars: [Character]) {
            self.chars = chars
            scan()
        }

        private mutating func scan() {
            var i = 0
            var depth = 0
            var blocks: [String] = []
            var start = 0
            var pipes: [Int] = []
            var heredoc = false
            var heredocs: [String] = []
            var commandPosition = true
            /// O último token foi um `|`, `&&` ou `||`: a quebra de linha seguinte continua o comando.
            var continues = false
            var hasContent = false

            func close(at end: Int, background: Bool) {
                if hasContent {
                    commands.append(Command(range: start..<end, pipes: pipes, hasHeredoc: heredoc, background: background))
                }
                pipes = []
                heredoc = false
                hasContent = false
                commandPosition = true
            }

            while i < chars.count {
                let c = chars[i]
                switch c {
                case "\\":
                    i += 2
                    hasContent = true
                    continues = false
                    continue
                case "\n":
                    // Corpos de here-document começam na linha seguinte.
                    if !heredocs.isEmpty {
                        i += 1
                        for delimiter in heredocs {
                            while i < chars.count {
                                var end = i
                                while end < chars.count, chars[end] != "\n" { end += 1 }
                                let line = String(chars[i..<end]).drop { $0 == "\t" }
                                i = min(chars.count, end + 1)
                                if line == delimiter { break }
                            }
                        }
                        heredocs = []
                        if depth == 0, !continues { close(at: i, background: false); start = i }
                        continue
                    }
                    if depth == 0, !continues {
                        close(at: i, background: false)
                        start = i + 1
                    }
                    commandPosition = true
                    i += 1
                    continue
                case " ", "\t", "\r":
                    i += 1
                    continue
                case "#" where i == 0 || " \t\n;|&(".contains(chars[i - 1]):
                    while i < chars.count, chars[i] != "\n" { i += 1 }
                    continue
                case "'":
                    i += 1
                    while i < chars.count, chars[i] != "'" { i += 1 }
                    i += 1
                case "\"":
                    i += 1
                    while i < chars.count, chars[i] != "\"" {
                        if chars[i] == "\\" { i += 1 } else if chars[i] == "$", i + 1 < chars.count, chars[i + 1] == "(" {
                            i = skipParens(from: i + 1)
                            continue
                        }
                        i += 1
                    }
                    i += 1
                case "`":
                    i += 1
                    while i < chars.count, chars[i] != "`" {
                        if chars[i] == "\\" { i += 1 }
                        i += 1
                    }
                    i += 1
                case "$" where i + 1 < chars.count && (chars[i + 1] == "(" || chars[i + 1] == "{"):
                    i = chars[i + 1] == "(" ? skipParens(from: i + 1) : skipBraces(from: i + 1)
                case "<" where i + 2 < chars.count && chars[i + 1] == "<" && chars[i + 2] != "<":
                    i += 2
                    if i < chars.count, chars[i] == "-" { i += 1 }
                    while i < chars.count, chars[i] == " " { i += 1 }
                    var word = ""
                    while i < chars.count, !" \t\n;|&<>()".contains(chars[i]) {
                        if !"'\"\\".contains(chars[i]) { word.append(chars[i]) }
                        i += 1
                    }
                    if !word.isEmpty { heredocs.append(word); heredoc = true }
                    hasContent = true
                    continues = false
                    commandPosition = false
                    continue
                case "|", "&", ";":
                    let pair = i + 1 < chars.count ? chars[i + 1] : " "
                    if c == "|", pair == "|" || pair == "&" {
                        i += 2
                        if depth == 0, pair == "|" { close(at: i - 2, background: false); start = i }
                        continues = true
                        commandPosition = true
                        continue
                    }
                    if c == "&", pair == "&" {
                        if depth == 0 { close(at: i, background: false); start = i + 2 }
                        i += 2
                        continues = true
                        commandPosition = true
                        continue
                    }
                    if c == "&", pair == ">" || chars[max(i - 1, 0)] == ">" {
                        i += 1
                        continue
                    }
                    if c == ";", pair == ";" {
                        i += 2
                        commandPosition = true
                        continue
                    }
                    if depth == 0 {
                        if c == "|" { pipes.append(i) } else { close(at: i, background: c == "&"); start = i + 1 }
                    }
                    i += 1
                    continues = c == "|"
                    commandPosition = true
                    continue
                case "(":
                    if blocks.last != "case" || commandPosition {
                        depth += 1
                        blocks.append("(")
                    }
                    i += 1
                    hasContent = true
                    commandPosition = true
                    continue
                case ")":
                    if blocks.last == "(" {
                        depth -= 1
                        blocks.removeLast()
                    }
                    i += 1
                    commandPosition = false
                    continue
                default:
                    var end = i
                    while end < chars.count, !" \t\n;|&<>()'\"`".contains(chars[end]) {
                        if chars[end] == "\\" { end += 1 }
                        end += 1
                    }
                    if end == i { i += 1; continue }
                    let word = String(chars[i..<min(end, chars.count)])
                    if commandPosition {
                        switch word {
                        case "if", "for", "while", "until", "case", "select", "{":
                            depth += 1
                            blocks.append(word)
                            commandPosition = word == "{" || word == "if" || word == "while" || word == "until"
                        case "fi", "done", "esac", "}":
                            if depth > 0 { depth -= 1; blocks.removeLast() }
                            commandPosition = false
                        case "then", "do", "else", "elif", "!":
                            commandPosition = true
                        default:
                            commandPosition = word.contains("=") && !word.hasPrefix("=")
                        }
                    } else if word == "do" || word == "then" || word == "in" {
                        commandPosition = word != "in"
                    }
                    i = end
                    hasContent = true
                    continues = false
                    continue
                }
                hasContent = true
                continues = false
                commandPosition = false
            }
            if depth == 0 { close(at: chars.count, background: false) } else { commands = [] }
        }

        private func skipParens(from open: Int) -> Int {
            var depth = 0
            var j = open
            while j < chars.count {
                switch chars[j] {
                case "(": depth += 1
                case ")":
                    depth -= 1
                    if depth == 0 { return j + 1 }
                case "'":
                    j += 1
                    while j < chars.count, chars[j] != "'" { j += 1 }
                case "\"":
                    j += 1
                    while j < chars.count, chars[j] != "\"" {
                        if chars[j] == "\\" { j += 1 }
                        j += 1
                    }
                case "\\": j += 1
                default: break
                }
                j += 1
            }
            return chars.count
        }

        private func skipBraces(from open: Int) -> Int {
            var j = open
            while j < chars.count, chars[j] != "}" { j += 1 }
            return min(chars.count, j + 1)
        }
    }
}
