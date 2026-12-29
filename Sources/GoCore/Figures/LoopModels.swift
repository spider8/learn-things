import LearnCore

/// O laço de três partes seguido peça por peça, com um `continue` e um `break` no caminho.
package struct LoopWalk: Sendable {
    package enum Piece: Sendable { case start, condition, body, post, exit }
    /// Por onde se chegou à peça.
    package enum Path: Sendable { case begin, yes, no, end, skip, leave, again }

    package struct Step: Sendable, Equatable {
        package let piece: Piece
        package let path: Path
        package let i: Int
        package let printed: String
    }

    package let steps: [Step]

    package init() {
        var steps: [Step] = [], printed = "", i = 1
        func arrive(_ piece: Piece, _ path: Path) { steps.append(Step(piece: piece, path: path, i: i, printed: printed)) }
        arrive(.start, .begin)
        var path = Path.end
        while true {
            arrive(.condition, i == 1 ? .begin : .again)
            guard i <= 5 else {
                arrive(.exit, .no)
                break
            }
            if i == 4 {
                arrive(.body, .yes)
                arrive(.exit, .leave)
                break
            }
            if i == 2 {
                path = .skip
            } else {
                printed += "\(i) "
                path = .end
            }
            arrive(.body, .yes)
            i += 1
            arrive(.post, path)
        }
        self.steps = steps
    }

    package static let program = CheckedProgram("""
        for i := 1; i <= 5; i++ {
        	if i == 2 {
        		continue
        	}
        	if i == 4 {
        		break
        	}
        	fmt.Print(i, " ")
        }
        """, output: "1 3 ")
}

/// Um texto visto pelas duas formas de percorrê-lo.
package struct TextWalk: Sendable {
    package struct Stop: Sendable, Equatable {
        package let offset: Int
        package let size: Int
        package let text: String
    }

    package let text: String
    package var bytes: [UInt8] { Array(text.utf8) }

    package init(_ text: String) { self.text = text }

    package var byRune: [Stop] {
        var offset = 0
        return text.unicodeScalars.map { scalar in
            let size = String(scalar).utf8.count
            defer { offset += size }
            return Stop(offset: offset, size: size, text: String(scalar))
        }
    }

    /// O `%c` de um byte sozinho: a runa que tem aquele número, e não a letra do texto.
    package var byByte: [Stop] {
        bytes.enumerated().map { Stop(offset: $0.offset, size: 1, text: String(Unicode.Scalar($0.element))) }
    }

    package func program(runes: Bool) -> CheckedProgram {
        let stops = runes ? byRune : byByte
        return CheckedProgram(runes ? """
            s := "\(text)"
            for i, r := range s {
            	fmt.Printf("%d:%c ", i, r)
            }
            """ : """
            s := "\(text)"
            for i := 0; i < len(s); i++ {
            	fmt.Printf("%d:%c ", i, s[i])
            }
            """, output: stops.map { "\($0.offset):\($0.text) " }.joined())
    }
}

/// A variável do laço, uma por volta ou uma para o laço inteiro.
package enum LoopVariable {
    package static func program(_ lang: AppLanguage) -> CheckedProgram { program(lang, output: "0 2") }

    /// O mesmo programa com a regra de antes, que a linha `//go:build go1.21` traz de volta.
    package static func old(_ lang: AppLanguage) -> CheckedProgram { program(lang, output: "3 3") }
    package static func oldSource(_ lang: AppLanguage) -> String {
        "//go:build go1.21\n\npackage main\n\nimport \"fmt\"\n\nfunc main() {\n\(old(lang).code)\n}\n"
    }

    private static func program(_ lang: AppLanguage, output: String) -> CheckedProgram {
        let first = lang.t("first", "primeira"), last = lang.t("last", "ultima")
        return CheckedProgram("""
            var \(first), \(last) func() int
            for i := 0; i < 3; i++ {
            	f := func() int { return i }
            	if i == 0 {
            		\(first) = f
            	}
            	\(last) = f
            }
            fmt.Println(\(first)(), \(last)())
            """, output: output)
    }
}
