import Foundation
import Testing
@testable import LearnCore

struct SearchTextTests {
    @Test func splitsOnSecondLevelHeadingsOutsideCode() {
        let markdown = """
        Intro with `code`.

        ## First **one**
        Text of the first.

        ```rust
        ## not a heading
        let x = 1;
        ```

        ## Second
        - item
        """
        let sections = SearchText.sections(markdown)
        #expect(sections.map(\.heading) == [nil, "First **one**", "Second"])
        #expect(sections[0].text == "Intro with code.")
        #expect(sections[1].text.contains("## not a heading\nlet x = 1;"))
        #expect(sections[2].text == "item")
    }

    @Test func keepsAnEmptyIntro() {
        let sections = SearchText.sections("## Only\nText")
        #expect(sections.map(\.heading) == [nil, "Only"])
        #expect(sections[0].text.isEmpty)
    }

    @Test func plainDropsMarkup() {
        let markdown = """
        > A **note** with [a link](https://example.com) and *emphasis*.
        >
        | A | B |
        |---|:-:|
        | `x` | y |
        2 * 3 * 4
        """
        let plain = SearchText.plain(markdown)
        #expect(plain == "A note with a link and emphasis.\nA B\nx y\n2 * 3 * 4")
    }

    /// Searching for an operator reads the code as written.
    @Test func plainKeepsTheSymbolsOfCode() {
        let markdown = """
        Use `a || b` and **`2 ** 40`** or `__init__`.

        ```bash
        ps aux | grep x || exit 1
          n=$((2 ** 3)) # *not* emphasis
        ```
        | op | use |
        |---|---|
        | `:=` | declare |
        An open ` stays out.
        """
        #expect(SearchText.plain(markdown) == """
        Use a || b and 2 ** 40 or __init__.

        ps aux | grep x || exit 1
        n=$((2 ** 3)) # *not* emphasis
        op use
        := declare
        An open stays out.
        """)
    }
}
