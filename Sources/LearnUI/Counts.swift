import LearnCore

/// The counts on screens, singular when the total is one: "0 of 1 test".
package extension AppLanguage {
    func tests(_ passed: Int, of total: Int) -> String {
        t("\(passed) of \(total) \(total == 1 ? "test" : "tests")", "\(passed) de \(total) \(total == 1 ? "teste" : "testes")")
    }

    /// The result of a run in one sentence.
    func testsResult(_ passed: Int, of total: Int) -> String {
        if passed == total {
            return total == 1 ? t("The test passed.", "O teste passou.")
                : total == 2 ? t("Both tests passed.", "Os dois testes passaram.") : t("All \(total) tests passed.", "Os \(total) testes passaram.")
        }
        if total == 1 { return t("The test failed.", "O teste falhou.") }
        return tests(passed, of: total) + t(" passed.", " passaram.")
    }

    /// What pressing a test's row does, for VoiceOver.
    func testRowHint(expanded: Bool) -> String {
        expanded ? t("Hides the details", "Esconde os detalhes") : t("Shows the details", "Mostra os detalhes")
    }

    func exercises(_ solved: Int, of total: Int) -> String {
        t("\(solved) of \(total) \(total == 1 ? "exercise" : "exercises")", "\(solved) de \(total) \(total == 1 ? "exercício" : "exercícios")")
    }

    func lines(_ count: Int) -> String {
        many(count, "line", "lines", "linha", "linhas")
    }
}
