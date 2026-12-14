import CodeCore
import GoCore
import LearnCore

extension CodeCourse {
    static let go = CodeCourse(
        GoLanguage(),
        fixLabel: ("Make it compile", "Faça compilar"),
        glossary: { ErrorGlossary.all(in: $0).map(\.id) },
        englishStem: "[a-z][a-z0-9_]*",
        // Um arquivo com sufixo de plataforma (`_test`, `_linux`, `_arm64`…) some da compilação.
        forbiddenStemSuffixes: ["test", "aix", "android", "darwin", "dragonfly", "freebsd", "illumos", "ios", "js", "linux",
                                "netbsd", "openbsd", "plan9", "solaris", "wasip1", "windows", "unix", "386", "amd64", "arm",
                                "arm64", "loong64", "mips", "mipsle", "mips64", "mips64le", "ppc64", "ppc64le", "riscv64",
                                "s390x", "wasm"],
        sameFileName: ["envelope", "slug"],
        starterPrefixes: ["package main", "//"],
        hasMemoryDiagrams: true,
        properNames: ["Command Line Tools"]
    )
}
