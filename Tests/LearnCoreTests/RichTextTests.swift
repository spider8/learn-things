import Testing
@testable import LearnCore

struct RichTextTests {
    @Test func scriptsNeverBecomeAnotherNumber() {
        #expect(RichText.plain("até 9,2 × 10<sup>18</sup>)") == "até 9,2 × 10¹⁸)")
        #expect(RichText.plain("2<sup>n</sup> conjuntos") == "2ⁿ conjuntos")
        #expect(RichText.plain("uma B<sup>+</sup>-tree") == "uma B⁺-tree")
        #expect(RichText.plain("H<sub>2</sub>O e x<sub>i</sub><sup>2</sup>") == "H₂O e xᵢ²")
        #expect(RichText.plain("2<sup>1,5</sup>") == "2^(1,5)")
        #expect(RichText.plain("R ⋈<sub>θ</sub> S = σ<sub>θ</sub>(R)") == "R ⋈_θ S = σ_θ(R)")
        #expect(RichText.plain("σ<sub>preco &gt; 2000 ∧ ativo</sub>(R)") == "σ_(preco > 2000 ∧ ativo)(R)")
        #expect(RichText.plain("<pre>2<sup>10</sup> e e<sup>−kn/m</sup></pre>") == "2¹⁰ e e^(−kn/m)")
    }

    @Test func scriptsKeepTheStyleAround() {
        #expect(RichText.parse("a 10<sup>18</sup> b") == [.paragraph([.text("a 10¹⁸ b", bold: false, italic: false)])])
        #expect(RichText.parse("<code>⌈log<sub>2</sub>(k)⌉</code>") == [.paragraph([.code("⌈log₂(k)⌉")])])
        #expect(RichText.parse("<strong>2<sup>31</sup></strong>") == [.paragraph([.text("2³¹", bold: true, italic: false)])])
        #expect(RichText.parse("<em>x</em><sup><em>n</em></sup>") == [.paragraph([.text("xⁿ", bold: false, italic: true)])])
        #expect(RichText.parse("<code>(1 − e<sup>−kn/m</sup>)<sup>k</sup></code>")
                == [.paragraph([.code("(1 − e"), .script(.sup, [.code("−kn/m")]), .code(")ᵏ")])])
        #expect(RichText.parse("e<sup>a <strong>b</strong></sup>")
                == [.paragraph([.text("e", bold: false, italic: false),
                                .script(.sup, [.text("a ", bold: false, italic: false), .text("b", bold: true, italic: false)])])])
    }

    /// The text says "passo 3": with a bullet in place of the number, nobody finds the step.
    @Test func anOrderedListKeepsItsOrder() {
        let one: [RichInline] = [.text("um", bold: false, italic: false)], two: [RichInline] = [.text("dois", bold: false, italic: false)]
        #expect(RichText.parse("<ol><li>um</li><li>dois</li></ol>") == [.orderedList([one, two])])
        #expect(RichText.parse("<ul><li>um</li></ul><ol><li>dois</li></ol>") == [.list([one]), .orderedList([two])])
    }

    @Test func anUnclosedScriptStopsAtItsBlock() {
        #expect(RichText.plain("<p>a<sup>2</p><p>b</p>") == "a²\n\nb")
        #expect(RichText.plain("<ul><li>10<sup>3</li><li>x</li></ul>") == "10³\nx")
        #expect(RichText.plain("a</sup> b<sup></sup>") == "a b")
    }

    /// A `<` with no `>` after it trapped the parser in an endless loop, with the whole app frozen.
    @Test func aLessThanThatOpensNoTagIsText() {
        #expect(RichText.plain("caractere inesperado “<”") == "caractere inesperado “<”")
        #expect(RichText.plain("“<” e “>” não encadeiam") == "“<” e “>” não encadeiam")
        #expect(RichText.plain("o próximo é <code><</code>.") == "o próximo é <.")
        #expect(RichText.plain("a <= b << c <") == "a <= b << c <")
        #expect(RichText.plain("a <b") == "a <b")
        #expect(RichText.parse("a < <b>c</b>") == [.paragraph([.text("a < ", bold: false, italic: false),
                                                                .text("c", bold: true, italic: false)])])
    }

    @Test func tagsNothingDrawsAreReported() {
        #expect(RichText.unknownTags("<p>a<sup>2</sup> <code>b</code></p>").isEmpty)
        #expect(RichText.unknownTags("<p>a <mark>b</mark></p>") == ["mark"])
    }

    @Test func theExplainPromptKeepsTheExponent() {
        #expect(ExplainPrompt.plain("<p>até 10<sup>18</sup>, π<sub>nome, preco</sub>(R) e <code>log<sub>2</sub>(k)</code></p>")
                == "até 10¹⁸, π_(nome, preco)(R) e `log₂(k)`")
    }
}
