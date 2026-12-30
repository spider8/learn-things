import Foundation

/// Onde ficam linhas, palavras e pares num texto. As posições são as do `NSString`, como no editor.
struct VimBuffer {
    let s: NSString
    /// Onde a última linha acaba: o fim do texto, ou a quebra final, que só fecha a linha dela.
    let end: Int
    /// Sem `endsInBreak`, depois do último `\n` há mais uma linha, vazia.
    init(_ s: NSString, endsInBreak: Bool = false) {
        self.s = s
        end = endsInBreak && s.hasSuffix("\n") ? s.length - 1 : s.length
    }

    private static let newline: unichar = 10
    private static let wordCharacters = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_"))

    func at(_ i: Int) -> unichar? { i >= 0 && i < end ? s.character(at: i) : nil }
    func isBreak(_ i: Int) -> Bool { at(i) == Self.newline }
    func isBlank(_ i: Int) -> Bool { at(i) == 32 || at(i) == 9 }

    // MARK: linhas

    func lineStart(_ i: Int) -> Int {
        var j = min(i, end)
        while j > 0, !isBreak(j - 1) { j -= 1 }
        return j
    }
    /// A posição da quebra, ou o fim do texto.
    func lineEnd(_ i: Int) -> Int {
        var j = min(i, end)
        while j < end, !isBreak(j) { j += 1 }
        return j
    }
    func nextLine(_ i: Int) -> Int? { let f = lineEnd(i); return f < end ? f + 1 : nil }
    func previousLine(_ i: Int) -> Int? { let c = lineStart(i); return c > 0 ? lineStart(c - 1) : nil }
    func isEmptyLine(_ i: Int) -> Bool { lineStart(i) == lineEnd(i) }
    func firstNonBlank(_ i: Int) -> Int {
        var j = lineStart(i)
        let f = lineEnd(i)
        while j < f, isBlank(j) { j += 1 }
        return j == f ? lastInLine(i) : j
    }
    func indent(_ i: Int) -> String {
        let a = lineStart(i), f = lineEnd(i)
        var j = a
        while j < f, isBlank(j) { j += 1 }
        return s.substring(with: NSRange(location: a, length: j - a))
    }
    /// O último caractere da linha, onde o cursor do modo Normal para.
    func lastInLine(_ i: Int) -> Int { let c = lineStart(i), f = lineEnd(i); return f > c ? before(f) : c }
    func line(_ number: Int) -> Int {
        var j = 0
        for _ in 1..<max(1, number) { guard let k = nextLine(j) else { break }; j = k }
        return j
    }
    var lineCount: Int { var n = 1, j = 0; while let k = nextLine(j) { n += 1; j = k }; return n }
    /// O começo da linha `n` abaixo (ou acima), parando na última; `nil` se já não há nenhuma.
    func skipLines(_ i: Int, _ n: Int) -> Int? {
        let a = lineStart(i)
        var j = a
        for _ in 0..<abs(n) { guard let k = n > 0 ? nextLine(j) : previousLine(j) else { break }; j = k }
        return n != 0 && j == a ? nil : j
    }

    // MARK: caracteres

    /// Um emoji ou uma letra com acento separado ocupa mais de uma posição e conta como um.
    func after(_ i: Int) -> Int { i < end ? NSMaxRange(s.rangeOfComposedCharacterSequence(at: i)) : end }
    func before(_ i: Int) -> Int { i > 0 ? s.rangeOfComposedCharacterSequence(at: i - 1).location : 0 }
    func characterStart(_ i: Int) -> Int { i < end ? s.rangeOfComposedCharacterSequence(at: max(0, i)).location : end }

    /// A coluna que se vê, com a tabulação de quatro em quatro. O cursor do modo Normal fica na
    /// ponta direita de uma tabulação.
    func column(_ i: Int, atTabEnd: Bool = false) -> Int {
        if atTabEnd, at(i) == 9 { return (column(i) / 4 + 1) * 4 - 1 }
        var j = lineStart(i), c = 0
        while j < i { c = at(j) == 9 ? (c / 4 + 1) * 4 : c + 1; j = after(j) }
        return c
    }
    func positionAt(_ column: Int, inLine i: Int, toBreak: Bool) -> Int {
        var j = lineStart(i), c = 0
        let u = toBreak ? lineEnd(i) : lastInLine(i)
        while j < u {
            let k = at(j) == 9 ? (c / 4 + 1) * 4 : c + 1
            if k > column { break }
            c = k; j = after(j)
        }
        return j
    }

    // MARK: palavras

    enum Kind { case blank, word, symbol }
    func kind(_ i: Int, _ big: Bool) -> Kind {
        guard let c = at(i), c != 32, c != 9, c != Self.newline else { return .blank }
        if big { return .word }
        return Unicode.Scalar(c).map(Self.wordCharacters.contains) ?? false ? .word : .symbol
    }
    // O vim anda por palavras um caractere de cada vez, e o fim de cada linha conta como uma casa.
    // As quatro funções abaixo param nos mesmos lugares que as dele.

    private enum Step { case sameLine, lineEnd, otherLine, finished }
    private func atEdge(_ i: Int) -> Bool { i >= end || isBreak(i) }
    private func atColumnZero(_ i: Int) -> Bool { i == 0 || isBreak(i - 1) }
    private func isAtEmptyLine(_ i: Int) -> Bool { atEdge(i) && atColumnZero(i) }
    private func forward(_ i: inout Int) -> Step {
        if atEdge(i) { if i < end { i += 1; return .otherLine } else { return .finished } }
        i = after(i)
        return atEdge(i) ? .lineEnd : .sameLine
    }
    private func backward(_ i: inout Int) -> Step {
        guard i > 0 else { return .finished }
        let other = isBreak(i - 1)
        i = other ? i - 1 : before(i)
        return other ? .otherLine : .sameLine
    }
    /// Passa por quem é desta classe; verdadeiro se o texto acabou antes.
    private func skip(_ i: inout Int, _ c: Kind, _ big: Bool, _ advance: (inout Int) -> Step) -> Bool {
        while kind(i, big) == c { if advance(&i) == .finished { return true } }
        return false
    }

    /// `w`. Com `stopsAtLine`, usado pelos operadores, a última palavra não passa do fim da linha.
    func nextWord(_ start: Int, _ count: Int, _ big: Bool, stopsAtLine: Bool) -> Int {
        var i = start
        for remaining in (0..<count).reversed() {
            let c = kind(i, big), lastLine = lineEnd(i) == end, stops = stopsAtLine && remaining == 0
            var p = forward(&i)
            if p == .finished || p != .sameLine && lastLine { return i }
            if p != .sameLine, stops { return i }
            if c != .blank {
                while kind(i, big) == c {
                    p = forward(&i)
                    if p == .finished || p != .sameLine && stops { return i }
                }
            }
            while kind(i, big) == .blank, !isAtEmptyLine(i) {
                p = forward(&i)
                if p == .finished || p != .sameLine && (lastLine || stops) { return i }
            }
        }
        return i
    }
    /// `b`. Só falha quando uma das palavras da contagem começaria antes do texto.
    func previousWord(_ start: Int, _ count: Int, _ big: Bool) -> (position: Int, found: Bool) {
        var i = start
        words: for _ in 0..<count {
            if backward(&i) == .finished { return (i, false) }
            while kind(i, big) == .blank {
                if isAtEmptyLine(i) { continue words }
                if backward(&i) == .finished { return (i, true) }
            }
            if skip(&i, kind(i, big), big, backward) { return (i, true) }
            _ = forward(&i)
        }
        return (i, true)
    }
    /// `e`, e o `w` de `cw`. `staying`: quem já está no fim da palavra fica.
    func wordEnd(_ start: Int, _ count: Int, _ big: Bool, staying: Bool = false, stopsAtEmpty: Bool = false) -> (position: Int, found: Bool) {
        var i = start, staying = staying
        words: for _ in 0..<count {
            defer { staying = false }
            let c = kind(i, big)
            if forward(&i) == .finished { return (i, false) }
            if kind(i, big) == c, c != .blank {
                if skip(&i, c, big, forward) { return (beforeEnd(i), count == 1) }
            } else if !staying || c == .blank {
                while kind(i, big) == .blank {
                    if stopsAtEmpty, isAtEmptyLine(i) { continue words }
                    if forward(&i) == .finished { return (i, false) }
                }
                if skip(&i, kind(i, big), big, forward) { return (beforeEnd(i), count == 1) }
            }
            _ = backward(&i)
        }
        return (i, true)
    }
    private func beforeEnd(_ i: Int) -> Int { atColumnZero(i) ? i : before(i) }
    /// `ge`. Quando o texto acaba antes da contagem, o cursor fica onde chegou.
    func previousWordEnd(_ start: Int, _ count: Int, _ big: Bool) -> (position: Int, found: Bool) {
        var i = start
        for _ in 0..<count {
            let c = kind(i, big)
            if backward(&i) == .finished { return (i, false) }
            if c != .blank, skip(&i, c, big, backward) { return (i, true) }
            while kind(i, big) == .blank, !isAtEmptyLine(i) { if backward(&i) == .finished { return (i, true) } }
        }
        return (i, true)
    }

    private func startInLine(_ start: Int, _ big: Bool) -> Int {
        let c = kind(start, big)
        var i = start
        while !atColumnZero(i), kind(before(i), big) == c { i = before(i) }
        return i
    }
    /// `iw` e `aw`: o começo e o último caractere, que pode ficar antes do começo numa linha vazia.
    private func wholeWord(_ start: Int, _ big: Bool, _ around: Bool, _ count: Int) -> Span {
        func stepBack(_ i: inout Int) {
            if atColumnZero(i) { if backward(&i) == .otherLine, !atColumnZero(i) { _ = backward(&i) } } else { i = before(i) }
        }
        var a = startInLine(start, big), b = a, wantsBlank = false
        if (kind(a, big) == .blank) == around {
            let e = wordEnd(a, 1, big, staying: true, stopsAtEmpty: true)
            guard e.found else { return Span(start: a, stop: e.position, found: false) }
            b = e.position
        } else {
            b = nextWord(a, 1, big, stopsAtLine: true)
            stepBack(&b)
            wantsBlank = around
        }
        // A contagem pode parar no começo de uma linha, e aí a quebra antes dela fica de fora.
        var stopsAtLineStart = false
        for left in (1..<max(1, count)).reversed() {
            stopsAtLineStart = false
            var p = forward(&b)
            if p == .otherLine || p == .lineEnd, !atColumnZero(b) { p = forward(&b) }
            if p == .finished { return Span(start: a, stop: b, found: false) }
            // `aw` leva a palavra e o branco depois dela, ou o branco e a palavra depois dele.
            if around != (kind(b, big) == .blank) {
                b = nextWord(b, 1, big, stopsAtLine: true)
                if b >= end, left > 1 { return Span(start: a, stop: b, found: false) }
                stopsAtLineStart = atColumnZero(b)
                if !stopsAtLineStart { b = before(b) }
            } else {
                let e = wordEnd(b, 1, big, staying: true, stopsAtEmpty: true)
                guard e.found else { return Span(start: a, stop: e.position, found: false) }
                b = e.position
            }
        }
        // Sem espaço depois, leva o de antes, menos quando ele é o recuo da linha.
        if wantsBlank, stopsAtLineStart || kind(b, big) != .blank, !atColumnZero(a) {
            let j = startInLine(before(a), big)
            if kind(j, big) == .blank, !atColumnZero(j) { a = j }
        }
        let last = max(a, b)
        if stopsAtLineStart, b > a { return Span(start: a, stop: b - 1, last: b, stopsAtLineStart: true) }
        return Span(start: min(a, b), stop: atEdge(last) ? last : after(last), last: last)
    }

    // MARK: parágrafos

    /// Só brancos antes desta posição na linha dela.
    func inIndent(_ i: Int) -> Bool { var j = lineStart(i); while j < i, isBlank(j) { j += 1 }; return j == i }

    /// `{` e `}`: a linha vazia depois do parágrafo, ou a ponta do texto. `nil` quando o texto acaba
    /// antes da contagem.
    func paragraph(from i: Int, _ count: Int, forward: Bool) -> Int? {
        var j = lineStart(i)
        for remaining in (0..<count).reversed() {
            var inside = !isEmptyLine(j)
            repeat {
                guard let k = forward ? nextLine(j) : previousLine(j) else {
                    return remaining > 0 ? nil : forward ? end : 0
                }
                j = k
                if !isEmptyLine(j) { inside = true }
            } while !inside || !isEmptyLine(j)
        }
        return j
    }

    // MARK: pares

    private static let pairs: [(unichar, unichar)] = ["()", "[]", "{}", "<>"].map { let a = Array($0.utf16); return (a[0], a[1]) }

    private func match(_ i: Int, _ opening: unichar, _ closing: unichar, forward: Bool) -> Int? {
        var depth = 0, j = i
        while j >= 0, j < end {
            let c = s.character(at: j)
            if c == opening { depth += forward ? 1 : -1 } else if c == closing { depth += forward ? -1 : 1 }
            if depth == 0 { return j }
            j += forward ? 1 : -1
        }
        return nil
    }
    /// `%`: o primeiro par na linha, do cursor em diante, e quem casa com ele.
    func matchingPair(_ i: Int) -> Int? {
        let f = lineEnd(i)
        var j = i
        while j < f {
            let c = s.character(at: j)
            for (a, b) in Self.pairs.prefix(3) {
                if c == a { return match(j, a, b, forward: true) }
                if c == b { return match(j, a, b, forward: false) }
            }
            j += 1
        }
        return nil
    }

    // MARK: objetos de texto

    struct Span {
        var start: Int, stop: Int, linewise = false
        /// Onde o cursor do modo visual para; sem ele, no caractere antes de `stop`.
        var last: Int?
        /// O fim seria o começo de uma linha: com só branco antes do objeto, ele leva as linhas inteiras.
        var stopsAtLineStart = false
        /// Falso quando o texto acabou antes da contagem: `stop` é onde a procura parou.
        var found = true
    }

    func textObject(_ c: Character, around: Bool, at i: Int, count: Int) -> Span? {
        switch c {
        case "w", "W": wholeWord(i, c == "W", around, count)
        case "(", ")", "b": block(i, Self.pairs[0], around, count)
        case "[", "]": block(i, Self.pairs[1], around, count)
        case "{", "}", "B": block(i, Self.pairs[2], around, count)
        case "<", ">": block(i, Self.pairs[3], around, count)
        case "\"", "'", "`": quotes(i, c.utf16.first!, around)
        case "p": paragraph(i, around, count)
        default: nil
        }
    }

    private func block(_ i: Int, _ pair: (unichar, unichar), _ around: Bool, _ count: Int) -> Span? {
        guard end > 0 else { return nil }
        var opening = min(i, end - 1), climbs = true
        func climb(_ start: Int) -> Int? {
            var depth = 1, j = start
            while j >= 0 {
                let c = s.character(at: j)
                if c == pair.1 { depth += 1 } else if c == pair.0 { depth -= 1; if depth == 0 { return j } }
                j -= 1
            }
            return nil
        }
        if at(opening) != pair.0 {
            if let j = climb(opening - 1) { opening = j } else {
                // Fora de qualquer par, vale o próximo, como no vim 9.1, e a contagem entra nos de dentro dele.
                var depth = 0, left = max(1, count)
                while opening < end {
                    if at(opening) == pair.1 { depth += 1 } else if at(opening) == pair.0 {
                        if depth > 0 { depth -= 1 } else { left -= 1; if left == 0 { break } }
                    }
                    opening += 1
                }
                guard opening < end else { return nil }
                climbs = false
            }
        }
        if climbs { for _ in 1..<max(1, count) { guard let j = climb(opening - 1) else { return nil }; opening = j } }
        guard let closing = match(opening, pair.0, pair.1, forward: true), closing >= i || count > 1 else { return nil }
        if around { return Span(start: opening, stop: closing + 1) }
        // Um bloco aberto em várias linhas perde as linhas de dentro, e as chaves ficam onde estão.
        let a = lineStart(closing)
        let start = isBreak(opening + 1) ? opening + 2 : opening + 1
        if a > start, inIndent(closing) { return Span(start: start, stop: a - 1, linewise: inIndent(start)) }
        return Span(start: min(start, closing), stop: a == start && inIndent(closing) ? start : closing)
    }

    private func quotes(_ i: Int, _ quote: unichar, _ around: Bool) -> Span? {
        let a = lineStart(i), f = lineEnd(i)
        var hits: [Int] = [], j = a
        while j < f {
            if at(j) == 92 { j += 2; continue }
            if at(j) == quote { hits.append(j) }
            j += 1
        }
        for k in stride(from: 0, to: hits.count - 1, by: 2) where hits[k + 1] >= i {
            var start = hits[k], stop = hits[k + 1] + 1
            guard around else { return Span(start: start + 1, stop: stop - 1) }
            if isBlank(stop) { while stop < f, isBlank(stop) { stop += 1 } } else { while start > a, isBlank(start - 1) { start -= 1 } }
            return Span(start: start, stop: stop)
        }
        return nil
    }

    private func isBlankLine(_ i: Int) -> Bool { var j = lineStart(i); let f = lineEnd(i); while j < f, isBlank(j) { j += 1 }; return j == f }

    /// `ip` conta os parágrafos e os brancos entre eles um a um; `ap` leva cada parágrafo com os brancos depois dele.
    private func paragraph(_ i: Int, _ around: Bool, _ count: Int) -> Span? {
        let blank = isBlankLine(i)
        var start = lineStart(i)
        while let k = previousLine(start), isBlankLine(k) == blank { start = k }
        var stop = lineStart(i), left = max(1, count)
        func advance(_ blank: Bool) -> Bool {
            guard let k = nextLine(stop), isBlankLine(k) == blank else { return false }
            stop = k
            while let k = nextLine(stop), isBlankLine(k) == blank { stop = k }
            return true
        }
        _ = advance(blank)
        if around {
            // Do branco, o primeiro parágrafo é o de baixo; do texto, é ele mesmo.
            if !blank { _ = advance(true); left -= 1 }
            while left > 0 {
                guard advance(false) else { return nil }
                left -= 1
                if left > 0 || !blank { _ = advance(true) }
            }
            if !blank, !isBlankLine(stop) { while let k = previousLine(start), isBlankLine(k) { start = k } }
        } else {
            var next = !blank
            for _ in 1..<left { guard advance(next) else { return nil }; next.toggle() }
        }
        return Span(start: start, stop: lineEnd(stop), linewise: true)
    }
}
