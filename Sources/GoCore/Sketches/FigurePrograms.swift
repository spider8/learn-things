import LearnCore

/// Os programas que as figuras mostram e a saída que elas afirmam. Os testes os rodam com o `go`.
package struct FigureProgram: Sendable {
    /// O que roda junto e a figura não mostra, como o tipo já visto no texto.
    package let before: String
    package let code: String
    package let output: String
    /// O erro do compilador, quando o programa existe para não compilar.
    package let error: String?

    init(before: String = "", code: String, output: String = "", error: String? = nil) {
        self.before = before
        self.code = code
        self.output = output
        self.error = error
    }

    package var whole: String { before.isEmpty ? code : before + "\n\n" + code }

    package static func mapShared(_ lang: AppLanguage) -> FigureProgram {
        lang == .pt
            ? .init(code: """
                pontos := map[string]int{"Ana": 10}
                copia := pontos
                copia["Carla"] = 3
                outra := maps.Clone(pontos)
                outra["Ana"] = 0
                fmt.Println(pontos)
                fmt.Println(outra)
                """, output: "map[Ana:10 Carla:3]\nmap[Ana:0 Carla:3]")
            : .init(code: """
                points := map[string]int{"Ana": 10}
                alias := points
                alias["Carla"] = 3
                other := maps.Clone(points)
                other["Ana"] = 0
                fmt.Println(points)
                fmt.Println(other)
                """, output: "map[Ana:10 Carla:3]\nmap[Ana:0 Carla:3]")
    }

    package static func pointerSteps(_ lang: AppLanguage) -> FigureProgram {
        .init(code: """
            x := 10
            p := &x
            fmt.Println(*p)
            *p = 20
            q := p
            fmt.Println(x, p == q)
            """, output: "10\n20 true")
    }

    /// O que a função faz com o endereço da variável dela.
    package enum Escape: CaseIterable, Sendable {
        /// Devolve uma cópia.
        case copy
        /// Devolve o endereço.
        case address
        /// Usa o endereço só ali dentro.
        case local

        /// O que o `-gcflags=-m` diz da variável; nulo quando não diz nada, e ela fica na pilha.
        package var verdict: String? { self == .address ? "moved to heap: p" : nil }

        package func program(_ lang: AppLanguage) -> FigureProgram {
            let point = lang.t("Point", "Ponto"), new = lang.t("New", "Novo"), sum = lang.t("Sum", "Soma")
            let type = "type \(point) struct{ X, Y int }"
            return switch self {
            case .copy:
                .init(before: type, code: """
                    func \(new)() \(point) {
                    \tp := \(point){1, 2}
                    \treturn p
                    }

                    a := \(new)()
                    fmt.Println(a.Y)
                    """, output: "2")
            case .address:
                .init(before: type, code: """
                    func \(new)() *\(point) {
                    \tp := \(point){1, 2}
                    \treturn &p
                    }

                    a := \(new)()
                    fmt.Println(a.Y)
                    """, output: "2")
            case .local:
                .init(before: type, code: """
                    func \(sum)() int {
                    \tp := \(point){1, 2}
                    \tq := &p
                    \treturn q.X + q.Y
                    }

                    a := \(sum)()
                    fmt.Println(a)
                    """, output: "3")
            }
        }
    }

    /// Um tipo com um método, guardado numa interface. Só o valor com receptor ponteiro é recusado.
    package static func methodSet(pointerReceiver: Bool, storesPointer: Bool, _ lang: AppLanguage) -> FigureProgram {
        let account = lang.t("Account", "Conta"), shower = lang.t("Shower", "Mostrador"), show = lang.t("Show", "Mostrar")
        let balance = lang.t("Balance", "Saldo"), letter = lang.t("a", "c")
        let refused = pointerReceiver && !storesPointer
        return .init(before: """
            type \(account) struct{ \(balance) int }

            type \(shower) interface{ \(show)() }
            """, code: """
            func (\(letter) \(pointerReceiver ? "*" : "")\(account)) \(show)() {
            \tfmt.Println(\(letter).\(balance))
            }

            var m \(shower) = \(storesPointer ? "&" : "")\(account){7}
            m.\(show)()
            """, output: refused ? "" : "7", error: refused ? "method \(show) has pointer receiver" : nil)
    }

    /// De onde o Go tira o tipo que falta.
    package enum Inference: CaseIterable, Sendable {
        case arguments, assignment, nothing

        package func program(_ lang: AppLanguage) -> FigureProgram {
            switch self {
            case .arguments:
                let group = lang.t("Group", "Agrupar"), list = lang.t("list", "lista"), key = lang.t("key", "chave")
                let names = lang.t("names", "nomes"), groups = lang.t("groups", "grupos")
                return .init(before: """
                    func \(group)[T any, K comparable](\(list) []T, \(key) func(T) K) map[K][]T {
                    \tm := map[K][]T{}
                    \tfor _, v := range \(list) {
                    \t\tm[\(key)(v)] = append(m[\(key)(v)], v)
                    \t}
                    \treturn m
                    }
                    """, code: """
                    \(names) := []string{"ana", "alex", "bia"}
                    \(groups) := \(group)(
                    \t\(names),
                    \tfunc(s string) int { return len(s) },
                    )
                    fmt.Println(\(groups))
                    """, output: "map[3:[ana bia] 4:[alex]]")
            case .assignment:
                let bigger = lang.t("Max", "Maior")
                return .init(before: """
                    func \(bigger)[T cmp.Ordered](a, b T) T {
                    \tif a > b {
                    \t\treturn a
                    \t}
                    \treturn b
                    }
                    """, code: """
                    var f func(int, int) int = \(bigger)
                    fmt.Println(f(3, 8))
                    """, output: "8")
            case .nothing:
                return .init(before: """
                    func Zero[T any]() T {
                    \tvar z T
                    \treturn z
                    }
                    """, code: "fmt.Println(Zero())", error: "cannot infer T")
            }
        }

        /// A primeira linha da função chamada.
        package func signature(_ lang: AppLanguage) -> String {
            switch self {
            case .arguments: lang.t("func Group[T any, K comparable](\n\tlist []T,\n\tkey func(T) K,\n) map[K][]T", "func Agrupar[T any, K comparable](\n\tlista []T,\n\tchave func(T) K,\n) map[K][]T")
            case .assignment: lang.t("func Max[T cmp.Ordered](a, b T) T", "func Maior[T cmp.Ordered](a, b T) T")
            case .nothing: "func Zero[T any]() T"
            }
        }
    }

    /// O laço e a função que se revezam. A função teimosa não olha o que o `yield` devolve.
    package static func yielding(stubborn: Bool, _ lang: AppLanguage) -> FigureProgram {
        let count = lang.t("Count", "Contar")
        let call = stubborn ? "\t\t\tyield(i)" : "\t\t\tif !yield(i) {\n\t\t\t\treturn\n\t\t\t}"
        return .init(code: """
            func \(count)(n int) iter.Seq[int] {
            \treturn func(yield func(int) bool) {
            \t\tfor i := range n {
            \(call)
            \t\t}
            \t}
            }

            for v := range \(count)(5) {
            \tif v == 2 {
            \t\tbreak
            \t}
            \tfmt.Println(v)
            }
            """, output: stubborn ? "" : "0\n1", error: stubborn ? "panic: runtime error: range function continued iteration after function for loop body returned false" : nil)
    }

    package static func all(_ lang: AppLanguage) -> [FigureProgram] {
        [mapShared(lang), pointerSteps(lang), yielding(stubborn: false, lang), yielding(stubborn: true, lang)]
            + Escape.allCases.map { $0.program(lang) } + Inference.allCases.map { $0.program(lang) }
            + [false, true].flatMap { receiver in [false, true].map { methodSet(pointerReceiver: receiver, storesPointer: $0, lang) } }
    }
}
