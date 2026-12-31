import LearnCore

/// The counts on screens, singular when the total is one: "0 of 1 test".
package extension AppLanguage {
    func tests(_ passed: Int, of total: Int) -> String {
        t("\(passed) of \(total) \(total == 1 ? "test" : "tests")", "\(passed) de \(total) \(total == 1 ? "teste" : "testes")")
    }

    func exercises(_ solved: Int, of total: Int) -> String {
        t("\(solved) of \(total) \(total == 1 ? "exercise" : "exercises")", "\(solved) de \(total) \(total == 1 ? "exercício" : "exercícios")")
    }

    func lines(_ count: Int) -> String {
        many(count, "line", "lines", "linha", "linhas")
    }
}
