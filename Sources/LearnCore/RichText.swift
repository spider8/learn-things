import Foundation

/// Running text with the little markup the statements use.
public enum RichInline: Hashable, Sendable {
    case text(String, bold: Bool, italic: Bool)
    case code(String)
    case link(String, url: String)
    /// Only the exponent or index that Unicode doesn't have (`e^(−kn/m)`, `σ_cond`):
    /// `10<sup>18</sup>` already arrives in the text as `10¹⁸`.
    indirect case script(RichScript, [RichInline])
}

/// Superscript and subscript.
public enum RichScript: Hashable, Sendable {
    case sup, sub

    /// The text raised or lowered, without markup. `18` never touches `10` as `1018`: it comes out
    /// as `¹⁸`, or with `^` and `_` when some character doesn't exist in Unicode.
    public func plain(_ text: String) -> String {
        if let converted = unicode(text) { return converted }
        let marks = marks(around: text)
        return marks.open + text + marks.close
    }

    /// What separates the passage from what comes before and after in plain text.
    public func marks(around text: String) -> (open: String, close: String) {
        let sign = self == .sup ? "^" : "_"
        return text.allSatisfy { $0.isLetter || $0.isNumber } ? (sign, "") : (sign + "(", ")")
    }

    /// Two letters or more are left out: `ₛₜₐₜᵤₛ` can't be read or found in a search.
    func unicode(_ text: String) -> String? {
        guard !text.isEmpty, text.filter(\.isLetter).count <= 1 else { return nil }
        let table = self == .sup ? Self.superscripts : Self.subscripts
        var out = ""
        for character in text {
            guard let converted = table[character] else { return nil }
            out.append(converted)
        }
        return out
    }

    private static let superscripts = table("0123456789+-−=()abcdefghijklmnoprstuvwxyz", "⁰¹²³⁴⁵⁶⁷⁸⁹⁺⁻⁻⁼⁽⁾ᵃᵇᶜᵈᵉᶠᵍʰⁱʲᵏˡᵐⁿᵒᵖʳˢᵗᵘᵛʷˣʸᶻ")
    private static let subscripts = table("0123456789+-−=()aehijklmnoprstuvx", "₀₁₂₃₄₅₆₇₈₉₊₋₋₌₍₎ₐₑₕᵢⱼₖₗₘₙₒₚᵣₛₜᵤᵥₓ")

    /// The characters `unicode` returns.
    public static let characters = Set(superscripts.values).union(subscripts.values)

    private static func table(_ from: String, _ to: String) -> [Character: Character] {
        Dictionary(uniqueKeysWithValues: zip(from, to))
    }
}

public enum RichBlock: Hashable, Sendable {
    case paragraph([RichInline])
    case code(String)
    case list([[RichInline]])
    case orderedList([[RichInline]])
    case heading([RichInline], level: Int)
}

/// Reads the artifacts' HTML (p, b, strong, i, em, code, sup, sub, pre, ul, ol, li, a, br, h2–h4)
/// and returns blocks. Any other tag is ignored and only its text stays (`unknownTags`).
public enum RichText {
    public static func parse(_ html: String) -> [RichBlock] {
        var parser = Parser(html)
        return parser.run()
    }

    /// The tags in the text that `parse` ignores. The content can't have any: that's how
    /// `10<sup>18</sup>` became `1018` on screen.
    public static func unknownTags(_ html: String) -> Set<String> {
        var parser = Parser(html)
        _ = parser.run()
        return parser.unknown
    }

    /// Just the text, without markup: for labels and searches.
    public static func plain(_ html: String) -> String {
        parse(html).map { block in
            switch block {
            case .paragraph(let runs), .heading(let runs, _): return plain(runs)
            case .code(let s): return s
            case .list(let items), .orderedList(let items): return items.map(plain).joined(separator: "\n")
            }
        }.joined(separator: "\n\n")
    }

    public static func plain(_ runs: [RichInline]) -> String {
        runs.map { run in
            switch run {
            case .text(let s, _, _), .code(let s), .link(let s, _): return s
            case .script(let script, let inner): return script.plain(plain(inner))
            }
        }.joined()
    }

    static func decodeEntities(_ s: String) -> String {
        guard s.contains("&") else { return s }
        var out = ""
        var i = s.startIndex
        while i < s.endIndex {
            if s[i] == "&", let semi = s[i...].firstIndex(of: ";"), s.distance(from: i, to: semi) <= 8 {
                let name = String(s[s.index(after: i)..<semi])
                if let ch = entity(name) {
                    out.append(ch)
                    i = s.index(after: semi)
                    continue
                }
            }
            out.append(s[i])
            i = s.index(after: i)
        }
        return out
    }

    private static func entity(_ name: String) -> Character? {
        switch name {
        case "lt": return "<"
        case "gt": return ">"
        case "amp": return "&"
        case "quot": return "\""
        case "apos", "#39": return "'"
        case "nbsp": return "\u{00A0}"
        case "rarr": return "→"
        case "larr": return "←"
        case "middot": return "·"
        case "hellip": return "…"
        case "mdash": return "—"
        case "ndash": return "–"
        case "times": return "×"
        default:
            if name.hasPrefix("#x"), let v = UInt32(name.dropFirst(2), radix: 16), let u = Unicode.Scalar(v) { return Character(u) }
            if name.hasPrefix("#"), let v = UInt32(name.dropFirst()), let u = Unicode.Scalar(v) { return Character(u) }
            return nil
        }
    }

    private struct Parser {
        let s: [Character]
        var i = 0
        var blocks: [RichBlock] = []
        var runs: [RichInline] = []
        var listItems: [[RichInline]]?
        var bold = 0, italic = 0, code = 0
        var linkHref: String?
        var pre: String?
        var heading: Int?
        /// The open `<sup>` and `<sub>`, each with what came before it.
        var scripts: [(script: RichScript, before: [RichInline])] = []
        var preScripts: [(script: RichScript, before: String)] = []
        var unknown: Set<String> = []

        init(_ html: String) { s = Array(html) }

        mutating func run() -> [RichBlock] {
            while i < s.count {
                if opensTag(i), let end = s[i...].firstIndex(of: ">") {
                    tag(String(s[(i + 1)..<end]))
                    i = end + 1
                } else {
                    var j = i + 1
                    while j < s.count, !opensTag(j) { j += 1 }
                    text(RichText.decodeEntities(String(s[i..<j])))
                    i = j
                }
            }
            flushParagraph()
            return blocks
        }

        /// As in the browser, a `<` only opens a tag before a letter, `/` or `!`: the “<” the
        /// learner typed, repeated in a message, is text.
        private func opensTag(_ i: Int) -> Bool {
            guard s[i] == "<", i + 1 < s.count else { return false }
            let next = s[i + 1]
            return next == "/" || next == "!" || next.isASCII && next.isLetter
        }

        mutating func text(_ t: String) {
            if pre != nil { pre! += t; return }
            if code > 0 { appendCode(t); return }
            // HTML whitespace collapses as in the browser.
            var collapsed = t.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            if runs.isEmpty || endsWithSpace { collapsed = String(collapsed.drop { $0 == " " }) }
            guard !collapsed.isEmpty else { return }
            if let href = linkHref {
                runs.append(.link(collapsed, url: href))
            } else {
                append(.text(collapsed, bold: bold > 0, italic: italic > 0))
            }
        }

        /// Joins what has the same style to the previous run.
        mutating func append(_ run: RichInline) {
            switch (runs.last, run) {
            case (.text(let prev, let b, let i), .text(let s, let bold, let italic)) where b == bold && i == italic:
                runs[runs.count - 1] = .text(prev + s, bold: b, italic: i)
            case (_, .code(let s)) where code > 0:
                appendCode(s)
            default:
                runs.append(run)
            }
        }

        mutating func openScript(_ script: RichScript) {
            scripts.append((script, runs))
            runs = []
        }

        mutating func closeScript() {
            guard let (script, before) = scripts.popLast() else { return }
            let inner = runs.filter { $0 != .code("") }
            runs = before
            guard !inner.isEmpty else { return }
            if script.unicode(RichText.plain(inner)) != nil {
                inner.forEach { append($0.converted(by: script)) }
            } else {
                if runs.last == .code("") { runs.removeLast() }
                runs.append(.script(script, inner))
            }
        }

        var endsWithSpace: Bool {
            if case .text(let prev, _, _)? = runs.last { return prev.hasSuffix(" ") || prev.hasSuffix("\n") }
            return false
        }

        mutating func appendCode(_ t: String) {
            if case .code(let prev)? = runs.last { runs[runs.count - 1] = .code(prev + t) }
            else { runs.append(.code(t)) }
        }

        mutating func tag(_ raw: String) {
            let closing = raw.hasPrefix("/")
            let body = closing ? String(raw.dropFirst()) : raw
            let name = body.prefix { $0.isLetter || $0.isNumber }.lowercased()
            if pre != nil, name != "pre" {
                if let script = RichScript(tag: name) { preScript(script, closing: closing) }
                return
            }
            switch name {
            case "p", "div":
                flushParagraph()
            case "br":
                if code > 0 { appendCode("\n") } else { runs.append(.text("\n", bold: false, italic: false)) }
            case "b", "strong":
                bold += closing ? -1 : 1
            case "i", "em":
                italic += closing ? -1 : 1
            case "code", "kbd":
                code += closing ? -1 : 1
                if !closing { runs.append(.code("")) }
            case "sup", "sub":
                guard let script = RichScript(tag: name) else { break }
                if !closing { openScript(script) } else if scripts.last?.script == script { closeScript() }
            case "a":
                linkHref = closing ? nil : attribute("href", in: body)
            case "pre":
                if closing {
                    while let (script, before) = preScripts.popLast() { pre = before + script.plain(pre ?? "") }
                    let text = (pre ?? "").trimmingCharacters(in: .newlines)
                    blocks.append(.code(text))
                    pre = nil
                } else {
                    flushParagraph()
                    pre = ""
                }
            case "ul", "ol":
                if closing {
                    flushListItem()
                    if let items = listItems, !items.isEmpty { blocks.append(name == "ol" ? .orderedList(items) : .list(items)) }
                    listItems = nil
                } else {
                    flushParagraph()
                    listItems = []
                }
            case "li":
                flushListItem()
            case "h1", "h2", "h3", "h4", "h5":
                if closing {
                    let runs = takeRuns()
                    if !runs.isEmpty { blocks.append(.heading(runs, level: heading ?? 3)) }
                    heading = nil
                } else {
                    flushParagraph()
                    heading = Int(String(name.dropFirst())) ?? 3
                }
            case "span":
                break // only gives color in the Parsers tables
            default:
                unknown.insert(name)
            }
            // An empty <code> left over from an opening with no text is worth nothing.
            if closing, name == "code", case .code("")? = runs.last { runs.removeLast() }
        }

        mutating func flushListItem() {
            guard listItems != nil else { return }
            let item = takeRuns()
            if !item.isEmpty { listItems!.append(item) }
        }

        mutating func flushParagraph() {
            if listItems != nil { return }
            let item = takeRuns()
            if !item.isEmpty { blocks.append(.paragraph(item)) }
        }

        /// In a code block everything is plain text.
        mutating func preScript(_ script: RichScript, closing: Bool) {
            if !closing {
                preScripts.append((script, pre ?? ""))
                pre = ""
            } else if preScripts.last?.script == script, let (_, before) = preScripts.popLast() {
                pre = before + script.plain(pre ?? "")
            }
        }

        mutating func takeRuns() -> [RichInline] {
            while !scripts.isEmpty { closeScript() }
            defer { runs = [] }
            return trimmed(runs)
        }

        func trimmed(_ runs: [RichInline]) -> [RichInline] {
            var r = runs
            if case .text(let t, let b, let i)? = r.last {
                let t2 = t.replacingOccurrences(of: #"\s+$"#, with: "", options: .regularExpression)
                if t2.isEmpty { r.removeLast() } else { r[r.count - 1] = .text(t2, bold: b, italic: i) }
            }
            return r
        }

        func attribute(_ name: String, in tag: String) -> String? {
            let pattern = name + #"\s*=\s*"([^"]*)""#
            guard let re = try? NSRegularExpression(pattern: pattern),
                  let m = re.firstMatch(in: tag, range: NSRange(tag.startIndex..., in: tag)),
                  let r = Range(m.range(at: 1), in: tag)
            else { return nil }
            return RichText.decodeEntities(String(tag[r]))
        }
    }
}

private extension RichScript {
    init?(tag: String) {
        switch tag {
        case "sup": self = .sup
        case "sub": self = .sub
        default: return nil
        }
    }
}

private extension RichInline {
    func converted(by script: RichScript) -> RichInline {
        switch self {
        case .text(let s, let bold, let italic): .text(script.unicode(s) ?? s, bold: bold, italic: italic)
        case .code(let s): .code(script.unicode(s) ?? s)
        case .link(let s, let url): .link(script.unicode(s) ?? s, url: url)
        case .script: self
        }
    }
}
