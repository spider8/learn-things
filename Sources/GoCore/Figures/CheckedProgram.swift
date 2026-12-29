import LearnCore

/// Um programa mostrado numa figura e o que ele escreve. O `FigureProgramTests` roda cada um no `go`, nos
/// dois idiomas: a figura não promete o que o compilador não cumpre.
package struct CheckedProgram: Sendable, Equatable {
    package let code: String
    /// O que o programa precisa para rodar e a figura não mostra: as declarações de tipo, por exemplo.
    package let setup: String
    package let output: String
    /// O erro de compilação, ou o pânico, que a figura cita.
    package let failure: String?

    package init(_ code: String, setup: String = "", output: String = "", failure: String? = nil) {
        self.code = code
        self.setup = setup
        self.output = output
        self.failure = failure
    }

    package var source: String { setup.isEmpty ? code : setup + "\n" + code }

    package var lines: [String] { code.components(separatedBy: "\n") }

    /// A linha, a contar de 1, em que o trecho aparece pela primeira vez.
    package func line(_ text: String) -> Int {
        guard let index = lines.firstIndex(where: { $0.contains(text) }) else {
            assertionFailure("sem linha com \(text)")
            return 1
        }
        return index + 1
    }
}

/// Os programas de todas as figuras dos capítulos de linguagem.
package enum CheckedPrograms {
    package static func all(_ lang: AppLanguage) -> [CheckedProgram] {
        BuildPipeline.allCases.map { $0.program(lang) } + SemicolonSketch.allCases.flatMap { [$0.program(fixed: false, lang), $0.program(fixed: true, lang)] }
            + VerbSketch.samples.map(\.program) + [ConversionOrder.program(lang)] + [1, 4, 6].map { FactorialWalk.program($0, lang) }
            + NameLookup.allCases.map { $0.program(lang) } + [ReceiverCopy.program(lang)]
            + InterfacePair.allCases.map { $0.program(lang) } + [Dispatch.program(lang)] + TypeSwitch.allCases.map { $0.program(lang) }
            + [DeferPrograms.order(lang), DeferPrograms.result(lang), ClosureProgram.counter(lang)]
            + [true, false].map { Shadowing.program(declares: $0, lang) } + SwitchWalk.samples(lang).map(\.program)
            + [LoopWalk.program, LoopVariable.program(lang)] + [true, false].map { TextWalk(lang.t("décor", "pé de")).program(runes: $0) }
            + ErrorQuestion.allCases.flatMap { [$0.program(broken: false, lang), $0.program(broken: true, lang)] }
            + ReadWalk.samples(lang).map(\.program) + JSONField.samples(lang)
            + [PanicPrograms.recovered(lang), PanicPrograms.loose(lang)]
            + SharedAppend.allCases.map(\.program)
    }
}
