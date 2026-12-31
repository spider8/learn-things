import LearnCore

/// A program shown in a figure and what it prints. `FigureProgramTests` runs each one with `go`, in
/// both languages: the figure promises nothing the compiler doesn't deliver.
package struct CheckedProgram: Sendable, Equatable {
    package let code: String
    /// What the program needs to run and the figure doesn't show: the type declarations, for example.
    package let setup: String
    package let output: String
    /// The compile error, or the panic, that the figure quotes.
    package let failure: String?

    package init(_ code: String, setup: String = "", output: String = "", failure: String? = nil) {
        self.code = code
        self.setup = setup
        self.output = output
        self.failure = failure
    }

    package var source: String { setup.isEmpty ? code : setup + "\n" + code }

    package var lines: [String] { code.components(separatedBy: "\n") }

    /// The line, counting from 1, on which the snippet first appears.
    package func line(_ text: String) -> Int {
        guard let index = lines.firstIndex(where: { $0.contains(text) }) else {
            assertionFailure("sem linha com \(text)")
            return 1
        }
        return index + 1
    }
}

/// The programs of all the figures of the language chapters.
package enum CheckedPrograms {
    package static func all(_ lang: AppLanguage) -> [CheckedProgram] {
        BuildPipeline.allCases.map { $0.program(lang) } + SemicolonSketch.allCases.flatMap { [$0.program(fixed: false, lang), $0.program(fixed: true, lang)] }
            + VerbSketch.samples.map(\.program) + [ConversionOrder.program] + [1, 4, 6].map(FactorialWalk.program)
            + NameLookup.allCases.map { $0.program(lang) } + [ReceiverCopy.program(lang)]
            + InterfacePair.allCases.map(\.program) + [Dispatch.program] + TypeSwitch.allCases.map { $0.program(lang) }
            + [DeferPrograms.order(lang), DeferPrograms.result, ClosureProgram.counter]
            + [true, false].map { Shadowing.program(declares: $0, lang) } + SwitchWalk.samples(lang).map(\.program)
            + [LoopWalk.program, LoopVariable.program] + [true, false].map { TextWalk(lang.t("décor", "pé de")).program(runes: $0) }
            + ErrorQuestion.allCases.flatMap { [$0.program(broken: false, lang), $0.program(broken: true, lang)] }
            + ReadWalk.samples(lang).map(\.program) + JSONField.samples(lang)
            + [PanicPrograms.recovered(lang), PanicPrograms.loose(lang)]
            + SharedAppend.allCases.map(\.program)
    }
}
