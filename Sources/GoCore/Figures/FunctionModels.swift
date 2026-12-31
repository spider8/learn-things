import LearnCore

/// O fatorial que se chama, quadro por quadro: a pilha sobe até o caso base e desce multiplicando.
package struct FactorialWalk: Sendable {
    package struct Step: Sendable, Equatable {
        /// Os `n` vivos, do mais velho para o mais novo.
        package let depth: [Int]
        /// O que a chamada do topo devolve; nulo enquanto a pilha sobe.
        package let result: Int?
        package let finished: Bool
    }

    package let n: Int
    package let steps: [Step]

    package init(n: Int) {
        self.n = n
        let up = (1...n).reversed()
        var steps = [Step(depth: [], result: nil, finished: false)]
        for k in up where k > 1 { steps.append(Step(depth: Array(up.prefix(n - k + 1)), result: nil, finished: false)) }
        var product = 1
        for k in 1...n {
            product *= k
            steps.append(Step(depth: Array(up.prefix(n - k + 1)), result: product, finished: false))
        }
        steps.append(Step(depth: [], result: product, finished: true))
        self.steps = steps
    }

    package static func program(_ n: Int) -> CheckedProgram {
        CheckedProgram("""
            func Factorial(n int) int {
            	if n <= 1 {
            		return 1
            	}
            	return n * Factorial(n-1)
            }

            func main() {
            	fmt.Println(Factorial(\(n)))
            }
            """, output: "\((1...n).reduce(1, *))")
    }
}

/// Os dois programas da figura dos `defer`.
package enum DeferPrograms {
    package static func order(_ lang: AppLanguage) -> CheckedProgram {
        let end = lang.t("end of body", "fim do corpo")
        return CheckedProgram("""
            level := 1
            defer fmt.Println("A:", level)
            level = 2
            defer fmt.Println("B:", level)
            level = 3
            defer func() {
            	fmt.Println("C:", level)
            }()
            fmt.Println("\(end)")
            """, output: "\(end)\nC: 3\nB: 2\nA: 1")
    }

    package static let result = CheckedProgram("""
        func Named() (r int) {
        	defer func() { r *= 2 }()
        	return 21
        }

        func Unnamed() int {
        	r := 21
        	defer func() { r *= 2 }()
        	return r
        }

        func main() {
        	fmt.Println(Named(), Unnamed())
        }
        """, output: "42 21")
}

/// O contador do capítulo: o `n` que continua vivo.
package enum ClosureProgram {
    package static let counter = CheckedProgram("""
        func Counter() func() int {
        	n := 0
        	return func() int {
        		n++
        		return n
        	}
        }

        func main() {
        	next := Counter()
        	fmt.Println(next(), next(), next())
        	other := Counter()
        	fmt.Println(other(), next())
        }
        """, output: "1 2 3\n1 4")
}
