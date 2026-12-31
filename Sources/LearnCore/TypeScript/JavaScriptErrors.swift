import Foundation

/// The messages from sucrase (which strips the types) and from JavaScriptCore, in words that say
/// what is missing in the code. The error name (`SyntaxError`, `TypeError`) is left out: the caller
/// writes it.
public enum JavaScriptErrors {
    /// A sucrase syntax error. `position` counts in UTF-16 from the start of `code`. The line
    /// returned is the defect's: an unmatched `{` is only noticed at the end of the file.
    public static func syntax(_ raw: String, position: Int?, line: Int?, in code: String, language: AppLanguage) -> (message: String, line: Int?) {
        let t = language.t
        let source = TSTokens(code)
        func lineNumber(_ offset: Int) -> Int {
            source.text.substring(to: min(offset, source.text.length)).count { $0.isNewline } + 1
        }
        if raw.hasPrefix("Unterminated string") {
            return (t("this text is not closed: its quote has no pair on the same line", "falta fechar este texto: a aspa não tem par na mesma linha"), line)
        }
        if raw.hasPrefix("Unterminated template") {
            let start = source.all.last { $0.kind == .string && $0.text.hasPrefix("`") }?.start
            return (t("this text is not closed: a ` is missing", "falta um ` para fechar este texto"), start.map(lineNumber) ?? line)
        }
        if raw.hasPrefix("Unterminated comment") {
            return (t("this comment is not closed: a */ is missing", "falta um */ para fechar este comentário"),
                    source.comments.last.map { lineNumber($0.location) } ?? line)
        }
        if raw.hasPrefix("Unterminated regular") {
            return (t("this regular expression is not closed: a / is missing", "falta uma / para fechar esta expressão regular"), line)
        }
        guard raw.hasPrefix("Unexpected"), let position else {
            // "Invalid scope depth at end of file": sucrase got lost and doesn't say where.
            return (raw.hasPrefix("Invalid scope") ? t("something in the file is not valid code", "algo no arquivo não é código válido") : raw, line)
        }

        switch source.misplacedBracket(before: position) {
        case .unclosed(let i):
            let open = source.all[i].text, close = TSTokens.closing[open]!, opened = lineNumber(source.all[i].start)
            return (t("a \(close) is missing to close the \(open) on line \(opened)", "falta um \(close) para fechar o \(open) da linha \(opened)"), opened)
        case .extra(let i):
            let mark = source.all[i].text
            return (t("there is a \(mark) too many: nothing is open for it to close", "sobra um \(mark): não há nada aberto para ele fechar"),
                    lineNumber(source.all[i].start))
        case nil: break
        }
        guard let at = source.all.firstIndex(where: { $0.start >= position }) else {
            return (t("the file ends in the middle of a statement", "o arquivo acaba no meio de uma instrução"), line)
        }

        let found = quoted(source.all[at])
        let expected = raw.firstMatch(of: /expected "(.+)"/).map { String($0.output.1) }
        switch expected {
        case ","?:
            let close = source[source.parent[at]].flatMap { TSTokens.closing[$0.text] }
            let missing = close.map { t(", or \($0)", ", ou \($0)") } ?? ","
            return (t("a \(missing) is missing before \(found)", "falta \(missing) antes de \(found)"), line)
        case ";"?, nil:
            guard let before = source[at - 1].map(quoted) else {
                return (t("\(found) cannot start a statement", "\(found) não pode começar uma instrução"), line)
            }
            return (expected == nil
                ? t("\(found) cannot come after \(before)", "\(found) não pode vir depois de \(before)")
                : t("\(found) cannot come right after \(before): an operator or a ; is missing between them, or a word is misspelled",
                    "\(found) não pode vir logo depois de \(before): falta um operador ou um ; entre os dois, ou uma palavra está escrita errado"), line)
        case let symbol?:
            return (t("a \(symbol) is missing before \(found)", "falta \(symbol) antes de \(found)"), line)
        }
    }

    /// A word in quotes; a symbol or a string, as is.
    private static func quoted(_ token: TSToken) -> String {
        let text = token.text.count > 30 ? token.text.prefix(30) + "…" : token.text[...]
        return token.kind == .word ? "\"\(text)\"" : String(text)
    }

    /// A JavaScriptCore message in the app's language. One it doesn't know, such as the one the
    /// learner wrote in a `throw`, comes back unchanged.
    public static func engine(_ message: String, language: AppLanguage) -> String {
        guard language == .pt else { return message }
        for (pattern, translation) in portuguese {
            guard let match = message.wholeMatch(of: pattern) else { continue }
            var out = translation
            for i in 1..<max(1, match.output.count) {
                out = out.replacingOccurrences(of: "$\(i)", with: match.output[i].substring.map(String.init) ?? "")
            }
            return out
        }
        return message
    }

    /// The specific ones before the general ones: "Unexpected identifier 'x'. import call…" is an `import`.
    private nonisolated(unsafe) static let portuguese: [(Regex<AnyRegexOutput>, String)] = [
        // Syntax.
        (#"Cannot declare an? \w+(?: \w+)? twice: '(.+)'\.?"#, "\"$1\" já foi declarado neste mesmo bloco"),
        (#"Cannot declare .+ that shadows .+: '(.+)'\.?"#, "\"$1\" já foi declarado neste mesmo bloco"),
        (#"Unexpected .+\. const declared variable '(.+)' must have an initializer\.?"#, "a constante \"$1\" precisa de um valor na declaração"),
        (#"Unexpected .+\. import call expects .+"#, "o arquivo não aceita import: ele roda sozinho, com as peças do curso já à mão"),
        (#"Unexpected keyword 'export'.*"#, "o arquivo não aceita export: basta declarar a função ou a classe"),
        (#"'break' is only valid inside .+"#, "break só vale dentro de um laço ou de um switch"),
        (#"'continue' is only valid inside .+"#, "continue só vale dentro de um laço"),
        (#"Left side of assignment is not a reference\.?"#, "o lado esquerdo do = não é algo que receba um valor"),
        (#"Decimal integer literals with a leading zero are forbidden in strict mode"#, "um número inteiro não pode começar com 0"),
        (#"Invalid character:? '?\\u201[89cd]'?"#, "há uma aspa curva no código: use \" ou '"),
        (#"Invalid character:? (.+)"#, "o caractere $1 não vale no código"),
        (#"super is not valid in this context\.?"#, "super só vale dentro de uma classe que estende outra"),
        (#"Unexpected end of script"#, "o arquivo acaba no meio de uma instrução"),
        (#"Unexpected [a-z ]+ '([^']+)'(?:\..*)?"#, "\"$1\" não pode vir aqui"),
        // At run time.
        (#"Can't find variable: (.+)"#, "não existe nada com o nome \"$1\""),
        (#"Cannot access '(.+)' before initialization\.?"#, "\"$1\" foi usado antes da linha que lhe dá um valor"),
        (#"(undefined|null) is not an object \(evaluating '(.+)'\)"#, "algo aqui é $1, e não um objeto: $2"),
        (#"(undefined|null) is not an object"#, "algo aqui é $1, e não um objeto"),
        (#"(.+) is not a function\. \(In '(.+)', '.+' is (.+)\)"#, "$1 não é uma função: em $2, o valor é $3"),
        (#"(.+) is not a constructor \(evaluating '(.+)'\)"#, "não dá para usar new com $1: $2"),
        (#"(.+) is not (?:iterable|a function) \(near '(.+)'\)"#, "$1 não é uma lista que se possa percorrer: $2"),
        (#"(.+) is not iterable"#, "$1 não é uma lista que se possa percorrer"),
        (#"(.+) is not a function"#, "$1 não é uma função"),
        (#"Cannot destructure property '(.+)' from null or undefined value"#, "não dá para tirar \"$1\" de null ou undefined"),
        (#"Attempted to assign to readonly property\."#, "tentativa de mudar uma constante ou uma propriedade só de leitura"),
        (#"Cannot call a class constructor (\S+) without \|new\|"#, "falta o new antes da classe $1"),
        (#"Maximum call stack size exceeded\."#, "recursão sem fim (a pilha de chamadas estourou)"),
        (#"Invalid mix of BigInt and other type in .+"#, "a conta mistura um BigInt com outro tipo de número"),
        (#"Array length must be a positive integer of safe magnitude\."#, "o tamanho de um array precisa ser um inteiro de 0 para cima"),
        (#"Invalid array length"#, "o tamanho de um array precisa ser um inteiro de 0 para cima"),
        (#"length cannot be negative"#, "o tamanho não pode ser negativo"),
        (#"length larger than \(2 \*\* 53\) - 1"#, "o tamanho passa de 2^53 - 1"),
        (#"Out of bounds access"#, "a posição fica fora dos bytes"),
        (#"index is out of range"#, "a posição fica fora da lista"),
        (#"Range consisting of offset and length are out of bounds"#, "o trecho não cabe no destino: a posição mais o tamanho passam do fim"),
        (#"Offset should not be negative"#, "a posição não pode ser negativa"),
        (#"byteOffset cannot be negative"#, "a posição não pode ser negativa"),
        (#"Length out of range of buffer"#, "o trecho pedido passa do fim dos bytes"),
        (#"byteOffset exceeds source ArrayBuffer byteLength"#, "a posição passa do fim dos bytes"),
        (#"String\.prototype\.repeat argument must be .+"#, "repeat precisa de um número de 0 para cima"),
        (#"(toString\(\) radix|toFixed\(\)|toPrecision\(\)) argument must be between (\d+) and (\d+)"#, "$1 só aceita de $2 a $3"),
        (#"Arguments contain a value that is out of range of code points"#, "o número não é o código de nenhum caractere"),
        (#"Not an integer"#, "o número não é inteiro, e não vira um BigInt"),
        (#"Failed to parse String to BigInt"#, "o texto não é um número inteiro, e não vira um BigInt"),
        (#"Conversion from 'BigInt' to 'number' is not allowed\."#, "um BigInt não vira um número comum sozinho: use Number(…)"),
        (#"Invalid argument type in ToBigInt operation"#, "aqui precisa vir um BigInt, e não um número comum"),
        (#"0 is an invalid divisor value\."#, "divisão de um BigInt por 0"),
        (#"JSON Parse error: .+"#, "o texto não é um JSON válido"),
        (#"JSON\.stringify cannot serialize cyclic structures\."#, "o objeto aponta para ele mesmo, e não vira JSON"),
        (#"JSON\.stringify cannot serialize BigInt\."#, "um BigInt não vira JSON"),
        (#"reduce of empty array with no initial value"#, "reduce numa lista vazia, sem valor inicial"),
        (#"Attempting to define property on object that is not extensible\."#, "o objeto não aceita propriedades novas"),
        (#"Spread syntax requires \.\.\.iterable not be null or undefined"#, "os três pontos (...) receberam null ou undefined, e não uma lista"),
    ].map { (try! Regex("(?s)" + $0.0), $0.1) }
}

extension TSTokens {
    enum MisplacedBracket { case unclosed(Int), extra(Int) }

    /// What opens and doesn't close, or closes without having opened, before the point where the
    /// reader stopped.
    ///
    /// Counting pairs isn't enough: without an `if`'s `}`, the function's closes the `if`, and what
    /// is left over is the function. When the count doesn't add up, the indent says which one it
    /// is: a `}` that starts a line sits at the indent of the line that opened its match.
    func misplacedBracket(before position: Int) -> MisplacedBracket? {
        var open: [Int] = []
        var unclosed: [Int] = []
        var extra: [Int] = []
        var crooked: [(open: Int, close: Int)] = []
        for (i, token) in all.enumerated() where token.kind == .mark {
            if Self.closing[token.text] != nil { open.append(i); continue }
            guard [")", "]", "}"].contains(token.text) else { continue }
            guard let k = open.lastIndex(where: { Self.closing[all[$0].text] == token.text }) else { extra.append(i); continue }
            unclosed += open[(k + 1)...]
            if token.text == "}", token.startsLine, indent(i) != indent(open[k]) { crooked.append((open[k], i)) }
            open.removeSubrange(k...)
        }
        unclosed += open
        if let first = unclosed.min(), all[first].start < position {
            let hint = crooked.first { indent($0.close) < indent($0.open) && all[$0.open].start < position }?.open
            return .unclosed(all[first].text == "{" ? hint ?? first : first)
        }
        if let first = extra.first {
            let place = crooked.first { indent($0.close) > indent($0.open) }?.close ?? first
            if all[place].start <= position { return .extra(place) }
        }
        return nil
    }

    /// How many spaces open the symbol's line.
    private func indent(_ i: Int) -> Int {
        let line = text.lineRange(for: NSRange(location: all[i].start, length: 0))
        return text.substring(with: line).prefix { $0 == " " || $0 == "\t" }.count
    }
}
