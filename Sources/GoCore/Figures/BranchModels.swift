import LearnCore

/// The block that declares another variable with the same name, or that changes the outer one.
package enum Shadowing {
    package static func program(declares: Bool, _ lang: AppLanguage) -> CheckedProgram {
        let inside = lang.t("inside", "dentro"), outside = lang.t("outside", "fora")
        return CheckedProgram("""
            total := 10
            if total > 5 {
            	total \(declares ? ":=" : "=") 0
            	total++
            	fmt.Println("\(inside):", total)
            }
            fmt.Println("\(outside):", total)
            """, output: "\(inside): 1\n\(outside): \(declares ? 10 : 1)")
    }
}

/// A `switch` with no value: the first true case wins, and the ones below aren't even tested.
package struct SwitchWalk: Sendable, Equatable {
    package enum Outcome: Sendable { case no, yes, untested }

    package struct Case: Sendable, Equatable, Identifiable {
        /// Nil for `default`.
        package let limit: Int?
        package let word: String
        package var id: Int { limit ?? .min }
        package var code: String { limit.map { "case t >= \($0):" } ?? "default:" }
    }

    package let temperature: Int
    package let cases: [Case]

    package init(temperature: Int, swapped: Bool, _ lang: AppLanguage) {
        self.temperature = temperature
        var cases = [
            Case(limit: 30, word: lang.t("hot", "calor")), Case(limit: 20, word: lang.t("pleasant", "agradável")),
            Case(limit: 10, word: lang.t("cool", "fresco")), Case(limit: nil, word: lang.t("cold", "frio")),
        ]
        if swapped { cases.swapAt(0, 1) }
        self.cases = cases
    }

    /// The winning case.
    package var winner: Int { cases.firstIndex { $0.limit.map { temperature >= $0 } ?? true }! }

    package func outcome(_ index: Int) -> Outcome { index < winner ? .no : index == winner ? .yes : .untested }

    package var program: CheckedProgram {
        CheckedProgram("t := \(temperature)\nswitch {\n" + cases.map { "\($0.code)\n\tfmt.Println(\"\($0.word)\")\n" }.joined() + "}", output: cases[winner].word)
    }

    package static func samples(_ lang: AppLanguage) -> [SwitchWalk] {
        [false, true].flatMap { swapped in [35, 30, 25, 12, 3].map { SwitchWalk(temperature: $0, swapped: swapped, lang) } }
    }
}
