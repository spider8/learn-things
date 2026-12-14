import CodeCore
import LearnCore
import ShellCore

extension CodeCourse {
    static let shell = CodeCourse(
        ShellLanguage(),
        fixLabel: ("Fix it", "Conserte"),
        glossary: { ErrorGlossary.all(in: $0).map(\.id) },
        englishStem: "[a-z][a-z0-9-]*",
        starterPrefixes: ["#!/bin/bash\n"]
    )
}
