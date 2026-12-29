import Foundation

/// O tokenizador do curso escrito como a especificação o descreve: um estado, um caractere, o
/// próximo estado. Cada passo guarda o que a figura mostra. O teste compara os tokens com os do
/// motor de referência em todos os casos do html5lib que o curso usa.
nonisolated struct TokenizerSketch: Sendable {
    /// Vários estados da especificação dividem um destes; os nomes são os dela, em português na figura.
    enum State: Int, CaseIterable, Sendable {
        case data, tagOpen, tagName
        case reference, endTagOpen, beforeName
        case rawText, comment, attributeName
        case bareValue, quotedValue, beforeValue
    }

    struct Attribute: Equatable, Sendable { var name = "", value = "" }

    enum Token: Equatable, Sendable {
        case doctype(String)
        case start(String, [Attribute], selfClosing: Bool)
        case end(String)
        case text(String)
        case comment(String)

        /// Como os testes das peças escrevem um token.
        var shown: String {
            switch self {
            case .doctype(let name): "<!DOCTYPE \(name)>"
            case .start(let name, let attributes, let closes):
                "<\(name)\(attributes.map { " \($0.name)=\(quoted($0.value))" }.joined())\(closes ? "/" : "")>"
            case .end(let name): "</\(name)>"
            case .text(let data): quoted(data)
            case .comment(let data): "<!--\(data)-->"
            }
        }
    }

    /// O que o passo fez, para a nota da figura.
    enum Reason: Equatable, Sendable {
        case plain, mayOpen, mayRefer
        case opensStart, opensEnd, slash, markup, justText, emptyEnd, bogus
        case nameGoesOn, nameEnds, space, attributeStarts, equals, valueQuoted, valueBare, valueGoesOn, valueEnds, selfClosing
        case emitsTag(String, raw: Bool)
        case rawGoesOn, rawNotItsEnd(String), rawEnds(String)
        case commentGoesOn, commentEnds, doctypeEnds
        case referenceGoesOn, referenceEnds(String), notReference(leftAlone: Bool), unknownName(String)
        case end, endDropsTag
    }

    struct Step: Sendable {
        /// O caractere lido; o tamanho da entrada no fim da página.
        let at: Int
        let from: State
        let to: State
        let reason: Reason
        /// O próximo passo lê o mesmo caractere de novo.
        let reconsumes: Bool
        let text: String
        let tag: String?
        let emitted: [Token]
    }

    static let references: [String: (char: String, legacy: Bool)] = [
        "amp": ("&", true), "lt": ("<", true), "gt": (">", true), "quot": ("\"", true), "nbsp": ("\u{a0}", true), "copy": ("©", true),
        "apos": ("'", false), "mdash": ("—", false), "ndash": ("–", false), "hellip": ("…", false),
    ]

    let input: [Unicode.Scalar]
    private(set) var steps: [Step] = []
    private(set) var tokens: [Token] = []

    private var state = State.data
    private var text = ""
    /// Um comentário ou doctype em construção, sem o `<!` da frente, que fica em `opener`.
    private var markup = ""
    private var opener = "<!"
    private var bogus = false
    private var name = ""
    private var attributes: [Attribute] = []
    private var attribute: Attribute?
    private var isEnd = false
    private var slash = false
    private var afterName = false
    private var quote: Unicode.Scalar = "\""
    private var raw: String?
    private var pendingReference = ""
    private var returnTo = State.data

    init(_ html: String) {
        input = Array(html.replacing("\r\n", with: "\n").replacing("\r", with: "\n").unicodeScalars)
        var i = 0
        while i <= input.count {
            let from = state
            let (reason, reconsumes) = i < input.count ? read(input[i], at: i) : (finish(), false)
            steps.append(Step(at: i, from: from, to: state, reason: reason, reconsumes: reconsumes, text: text, tag: shownTag, emitted: tokens))
            if !reconsumes { i += 1 }
        }
    }

    // MARK: um passo

    private mutating func read(_ c: Unicode.Scalar, at i: Int) -> (Reason, Bool) {
        switch state {
        case .data:
            if c == "<" { return go(.tagOpen, .mayOpen) }
            if c == "&" { return refer() }
            text.unicodeScalars.append(c)
            return (.plain, false)

        case .tagOpen:
            if isLetter(c) { return openTag(c, end: false, .opensStart) }
            if c == "/" { return go(.endTagOpen, .slash) }
            if c == "!" || c == "?" {
                markup = c == "?" ? "?" : ""
                opener = c == "?" ? "<" : "<!"
                bogus = c == "?"
                return go(.comment, c == "?" ? .bogus : .markup)
            }
            text += "<"
            return go(.data, .justText, again: true)

        case .endTagOpen:
            if isLetter(c) { return openTag(c, end: true, .opensEnd) }
            if c == ">" { return go(.data, .emptyEnd) }
            markup = String(c)
            opener = "</"
            bogus = true
            return go(.comment, .bogus)

        case .tagName:
            if isSpace(c) || c == "/" {
                slash = c == "/"
                afterName = false
                return go(.beforeName, .nameEnds)
            }
            if c == ">" { return closeTag(selfClosing: false) }
            name.unicodeScalars.append(c)
            return (.nameGoesOn, false)

        case .beforeName:
            if isSpace(c) { slash = false; return (.space, false) }
            if c == ">" { return closeTag(selfClosing: slash) }
            if c == "/" { slash = true; afterName = false; return (.selfClosing, false) }
            slash = false
            if c == "=", afterName { return go(.beforeValue, .equals) }
            commit()
            attribute = Attribute(name: String(c))
            return go(.attributeName, .attributeStarts)

        case .attributeName:
            if c == "=" { return go(.beforeValue, .equals) }
            if c == ">" { return closeTag(selfClosing: false) }
            if isSpace(c) || c == "/" {
                slash = c == "/"
                afterName = c != "/"
                return go(.beforeName, .nameEnds)
            }
            attribute?.name.unicodeScalars.append(c)
            return (.nameGoesOn, false)

        case .beforeValue:
            if isSpace(c) { return (.space, false) }
            if c == ">" { return closeTag(selfClosing: false) }
            if c == "\"" || c == "'" { quote = c; return go(.quotedValue, .valueQuoted) }
            state = .bareValue
            if c == "&" { return refer() }
            attribute?.value.unicodeScalars.append(c)
            return (.valueBare, false)

        case .quotedValue, .bareValue:
            let bare = state == .bareValue
            if bare, c == ">" { return closeTag(selfClosing: false) }
            if bare ? isSpace(c) : c == quote {
                slash = false
                afterName = false
                return go(.beforeName, .valueEnds)
            }
            if c == "&" { return refer() }
            attribute?.value.unicodeScalars.append(c)
            return (.valueGoesOn, false)

        case .rawText:
            let element = raw ?? ""
            if c == "<" {
                if closes(element, at: i) {
                    raw = nil
                    return go(.tagOpen, .rawEnds(element))
                }
                text += "<"
                return (.rawNotItsEnd(element), false)
            }
            if c == "&", ["title", "textarea"].contains(element) { return refer() }
            text.unicodeScalars.append(c)
            return (.rawGoesOn, false)

        case .comment:
            return comment(c)

        case .reference:
            return reference(c)
        }
    }

    /// O fim da página, que também é um dado para a máquina.
    private mutating func finish() -> Reason {
        var reason = Reason.end
        switch state {
        case .tagOpen: text += "<"
        case .endTagOpen: text += "</"
        case .reference:
            decode(before: nil)
            if returnTo != .data, returnTo != .rawText { reason = .endDropsTag }
        case .comment:
            var data = markup
            if !bogus, data.hasPrefix("--") {
                data.removeFirst(2)
                for tail in ["--!", "--", "-"] where data.hasSuffix(tail) { data.removeLast(tail.count); break }
                emit(.comment(data))
            } else {
                emit(declaration())
            }
        case .data, .rawText: break
        default: reason = .endDropsTag
        }
        clearTag()
        state = .data
        flush()
        return reason
    }

    private mutating func go(_ next: State, _ reason: Reason, again: Bool = false) -> (Reason, Bool) {
        state = next
        return (reason, again)
    }

    // MARK: tags

    private mutating func openTag(_ c: Unicode.Scalar, end: Bool, _ reason: Reason) -> (Reason, Bool) {
        clearTag()
        name = String(c)
        isEnd = end
        return go(.tagName, reason)
    }

    private mutating func commit() {
        guard var done = attribute else { return }
        done.name = done.name.lowercased()
        if !attributes.contains(where: { $0.name == done.name }) { attributes.append(done) }
        attribute = nil
    }

    private mutating func closeTag(selfClosing: Bool) -> (Reason, Bool) {
        commit()
        let tag = name.lowercased()
        let token = isEnd ? Token.end(tag) : .start(tag, attributes, selfClosing: selfClosing)
        raw = !isEnd && ["style", "script", "title", "textarea"].contains(tag) ? tag : nil
        clearTag()
        emit(token)
        return go(raw == nil ? .data : .rawText, .emitsTag(token.shown, raw: raw != nil))
    }

    private mutating func clearTag() {
        name = ""
        attributes = []
        attribute = nil
        slash = false
        afterName = false
    }

    /// Se `</nome` e um espaço, `/` ou `>` começam em `i`.
    private func closes(_ element: String, at i: Int) -> Bool {
        let end = i + 2 + element.unicodeScalars.count
        guard end < input.count else { return false }
        let ahead = String(String.UnicodeScalarView(input[i..<end]))
        return ahead.lowercased() == "</" + element && (isSpace(input[end]) || input[end] == "/" || input[end] == ">")
    }

    // MARK: comentários e doctype

    private mutating func comment(_ c: Unicode.Scalar) -> (Reason, Bool) {
        markup.unicodeScalars.append(c)
        if !bogus, markup.hasPrefix("--") {
            let body = String(markup.dropFirst(2))
            let tail = body == ">" || body == "->" ? body : ["-->", "--!>"].first(where: body.hasSuffix)
            guard let tail else { return (.commentGoesOn, false) }
            emit(.comment(String(body.dropLast(tail.count))))
            return go(.data, .commentEnds)
        }
        guard c == ">" else { return (.commentGoesOn, false) }
        markup.removeLast()
        let token = declaration()
        emit(token)
        if case .doctype = token { return go(.data, .doctypeEnds) }
        return go(.data, .commentEnds)
    }

    /// O que `<!…>` ou `<?…>` é, lido inteiro: um doctype, ou um comentário falso.
    private func declaration() -> Token {
        guard !bogus, markup.lowercased().hasPrefix("doctype") else { return .comment(markup) }
        let words = String(markup.dropFirst(7)).unicodeScalars.split(whereSeparator: isSpace)
        return .doctype(words.first.map { String($0).lowercased() } ?? "")
    }

    // MARK: referências

    private mutating func refer() -> (Reason, Bool) {
        returnTo = state
        pendingReference = ""
        return go(.reference, .mayRefer)
    }

    private mutating func reference(_ c: Unicode.Scalar) -> (Reason, Bool) {
        let seen = pendingReference.lowercased()
        let more = if seen.isEmpty { c == "#" || isAlphanumeric(c) }
            else if seen == "#" { c == "x" || c == "X" || isDigit(c) }
            else if seen.hasPrefix("#x") { c.properties.isASCIIHexDigit }
            else if seen.hasPrefix("#") { isDigit(c) }
            else { isAlphanumeric(c) }
        if more {
            pendingReference.unicodeScalars.append(c)
            return (.referenceGoesOn, false)
        }
        let read = pendingReference
        let (char, consumed, leftAlone) = decode(before: c)
        state = returnTo
        if let char { return (.referenceEnds(char), !consumed) }
        let named = !leftAlone && !read.isEmpty && !read.hasPrefix("#")
        return (named ? .unknownName(read) : .notReference(leftAlone: leftAlone), !consumed)
    }

    /// Resolve a referência lida até aqui: o caractere, se era uma, se o `;` foi junto, e se era um
    /// nome antigo que o atributo deixa como está.
    @discardableResult
    private mutating func decode(before next: Unicode.Scalar?) -> (String?, consumed: Bool, leftAlone: Bool) {
        let seen = pendingReference
        let attribute = returnTo == .quotedValue || returnTo == .bareValue
        if seen.hasPrefix("#") {
            let hex = seen.lowercased().hasPrefix("#x")
            let digits = seen.dropFirst(hex ? 2 : 1)
            guard !digits.isEmpty else { put("&" + seen); return (nil, false, false) }
            // Um número grande demais para caber num inteiro também passa do último ponto de código.
            let char = UInt32(digits, radix: hex ? 16 : 10).flatMap { $0 == 0 ? nil : Unicode.Scalar($0) }.map(String.init) ?? "\u{fffd}"
            put(char)
            return (char, next == ";", false)
        }
        if next == ";", let whole = Self.references[seen] {
            put(whole.char)
            return (whole.char, true, false)
        }
        for length in stride(from: seen.count, to: 0, by: -1) {
            guard let known = Self.references[String(seen.prefix(length))], known.legacy else { continue }
            let follows = length < seen.count ? true : next.map { isAlphanumeric($0) || $0 == "=" } ?? false
            if attribute, follows {
                put("&" + seen)
                return (nil, false, true)
            }
            put(known.char + seen.dropFirst(length))
            return (known.char, false, false)
        }
        put("&" + seen)
        return (nil, false, false)
    }

    private mutating func put(_ characters: String) {
        if returnTo == .quotedValue || returnTo == .bareValue { attribute?.value += characters } else { text += characters }
        pendingReference = ""
    }

    // MARK: saída

    private mutating func flush() {
        if !text.isEmpty { tokens.append(.text(text)) }
        text = ""
    }

    private mutating func emit(_ token: Token) {
        flush()
        tokens.append(token)
        markup = ""
    }

    /// A tag, o comentário ou a referência em construção, como está escrita até aqui.
    private var shownTag: String? {
        let reading = state == .reference ? "&" + pendingReference : ""
        switch state == .reference ? returnTo : state {
        case .data, .rawText: return reading.isEmpty ? nil : reading
        case .tagOpen: return "<"
        case .endTagOpen: return "</"
        case .comment: return opener + markup
        case let current:
            var shown = (isEnd ? "</" : "<") + name.lowercased()
            for done in attributes { shown += " \(done.name)=\(quoted(done.value))" }
            if let open = attribute {
                shown += " " + open.name.lowercased()
                switch current {
                case .quotedValue, .bareValue: shown += "=\"" + open.value + reading
                case .beforeValue: shown += "="
                default: if !open.value.isEmpty || current == .beforeName && !afterName { shown += "=" + quoted(open.value) }
                }
            }
            return shown
        }
    }
}

nonisolated private func isSpace(_ c: Unicode.Scalar) -> Bool { [" ", "\t", "\n", "\u{c}"].contains(c) }
nonisolated private func isLetter(_ c: Unicode.Scalar) -> Bool { ("a"..."z").contains(c) || ("A"..."Z").contains(c) }
nonisolated private func isDigit(_ c: Unicode.Scalar) -> Bool { ("0"..."9").contains(c) }
nonisolated private func isAlphanumeric(_ c: Unicode.Scalar) -> Bool { isLetter(c) || isDigit(c) }

/// Um texto entre aspas, com os escapes do JSON, como os testes o mostram.
nonisolated func quoted(_ text: String) -> String {
    var out = "\""
    for c in text.unicodeScalars {
        switch c {
        case "\"": out += "\\\""
        case "\\": out += "\\\\"
        case "\n": out += "\\n"
        case "\t": out += "\\t"
        case "\r": out += "\\r"
        case "\u{8}": out += "\\b"
        case "\u{c}": out += "\\f"
        case _ where c.value < 32: out += String(format: "\\u%04x", c.value)
        default: out.unicodeScalars.append(c)
        }
    }
    return out + "\""
}
