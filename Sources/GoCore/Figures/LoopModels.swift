/// The three-part loop followed piece by piece, with a `continue` and a `break` on the way.
package struct LoopWalk: Sendable {
    package enum Piece: Sendable { case start, condition, body, post, exit }
    /// How the piece was reached.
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

/// A text seen through the two ways of going over it.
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

    /// The `%c` of a single byte: the rune that has that number, not the text's letter.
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

/// The loop variable, one per turn or one for the whole loop.
package enum LoopVariable {
    package static let program = closures(printing: "0 2")

    /// The same program with the old rule, which the `//go:build go1.21` line brings back.
    package static let old = closures(printing: "3 3")
    package static let oldSource = "//go:build go1.21\n\npackage main\n\nimport \"fmt\"\n\nfunc main() {\n\(old.code)\n}\n"

    private static func closures(printing output: String) -> CheckedProgram {
        CheckedProgram("""
            var first, last func() int
            for i := 0; i < 3; i++ {
            	f := func() int { return i }
            	if i == 0 {
            		first = f
            	}
            	last = f
            }
            fmt.Println(first(), last())
            """, output: output)
    }
}
