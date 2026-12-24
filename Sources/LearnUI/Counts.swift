import LearnCore

/// As contagens das telas, no singular quando o total é um: "0 de 1 teste".
package extension AppLanguage {
    func tests(_ passed: Int, of total: Int) -> String {
        t("\(passed) of \(total) \(total == 1 ? "test" : "tests")", "\(passed) de \(total) \(total == 1 ? "teste" : "testes")")
    }

    func exercises(_ solved: Int, of total: Int) -> String {
        t("\(solved) of \(total) \(total == 1 ? "exercise" : "exercises")", "\(solved) de \(total) \(total == 1 ? "exercício" : "exercícios")")
    }

    func lines(_ count: Int) -> String {
        t("\(count) \(count == 1 ? "line" : "lines")", "\(count) \(count == 1 ? "linha" : "linhas")")
    }
}
