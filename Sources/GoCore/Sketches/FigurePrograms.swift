/// The programs the figures show and the output they claim. The tests run them with `go`.
package struct FigureProgram: Sendable {
    /// What runs along with it and the figure doesn't show, such as the type already seen in the text.
    package let before: String
    package let code: String
    package let output: String
    /// The compiler error, when the program exists in order not to compile.
    package let error: String?

    init(before: String = "", code: String, output: String = "", error: String? = nil) {
        self.before = before
        self.code = code
        self.output = output
        self.error = error
    }

    package var whole: String { before.isEmpty ? code : before + "\n\n" + code }

    package static let mapShared = FigureProgram(code: """
        points := map[string]int{"Ana": 10}
        alias := points
        alias["Carla"] = 3
        other := maps.Clone(points)
        other["Ana"] = 0
        fmt.Println(points)
        fmt.Println(other)
        """, output: "map[Ana:10 Carla:3]\nmap[Ana:0 Carla:3]")

    package static let pointerSteps = FigureProgram(code: """
        x := 10
        p := &x
        fmt.Println(*p)
        *p = 20
        q := p
        fmt.Println(x, p == q)
        """, output: "10\n20 true")

    /// What the function does with the address of its variable.
    package enum Escape: CaseIterable, Sendable {
        /// Returns a copy.
        case copy
        /// Returns the address.
        case address
        /// Uses the address only inside it.
        case local

        /// What `-gcflags=-m` says about the variable; nil when it says nothing, and it stays on the stack.
        package var verdict: String? { self == .address ? "moved to heap: p" : nil }

        package var program: FigureProgram {
            let type = "type Point struct{ X, Y int }"
            return switch self {
            case .copy:
                .init(before: type, code: """
                    func New() Point {
                    \tp := Point{1, 2}
                    \treturn p
                    }

                    a := New()
                    fmt.Println(a.Y)
                    """, output: "2")
            case .address:
                .init(before: type, code: """
                    func New() *Point {
                    \tp := Point{1, 2}
                    \treturn &p
                    }

                    a := New()
                    fmt.Println(a.Y)
                    """, output: "2")
            case .local:
                .init(before: type, code: """
                    func Sum() int {
                    \tp := Point{1, 2}
                    \tq := &p
                    \treturn q.X + q.Y
                    }

                    a := Sum()
                    fmt.Println(a)
                    """, output: "3")
            }
        }
    }

    /// A type with one method, stored in an interface. Only the value with a pointer receiver is rejected.
    package static func methodSet(pointerReceiver: Bool, storesPointer: Bool) -> FigureProgram {
        let refused = pointerReceiver && !storesPointer
        return .init(before: """
            type Account struct{ Balance int }

            type Shower interface{ Show() }
            """, code: """
            func (a \(pointerReceiver ? "*" : "")Account) Show() {
            \tfmt.Println(a.Balance)
            }

            var m Shower = \(storesPointer ? "&" : "")Account{7}
            m.Show()
            """, output: refused ? "" : "7", error: refused ? "method Show has pointer receiver" : nil)
    }

    /// Where Go gets the missing type from.
    package enum Inference: CaseIterable, Sendable {
        case arguments, assignment, nothing

        package var program: FigureProgram {
            switch self {
            case .arguments:
                .init(before: """
                    func Group[T any, K comparable](list []T, key func(T) K) map[K][]T {
                    \tm := map[K][]T{}
                    \tfor _, v := range list {
                    \t\tm[key(v)] = append(m[key(v)], v)
                    \t}
                    \treturn m
                    }
                    """, code: """
                    names := []string{"ana", "alex", "bia"}
                    groups := Group(
                    \tnames,
                    \tfunc(s string) int { return len(s) },
                    )
                    fmt.Println(groups)
                    """, output: "map[3:[ana bia] 4:[alex]]")
            case .assignment:
                .init(before: """
                    func Max[T cmp.Ordered](a, b T) T {
                    \tif a > b {
                    \t\treturn a
                    \t}
                    \treturn b
                    }
                    """, code: """
                    var f func(int, int) int = Max
                    fmt.Println(f(3, 8))
                    """, output: "8")
            case .nothing:
                .init(before: """
                    func Zero[T any]() T {
                    \tvar z T
                    \treturn z
                    }
                    """, code: "fmt.Println(Zero())", error: "cannot infer T")
            }
        }

        /// The first line of the called function.
        package var signature: String {
            switch self {
            case .arguments: "func Group[T any, K comparable](\n\tlist []T,\n\tkey func(T) K,\n) map[K][]T"
            case .assignment: "func Max[T cmp.Ordered](a, b T) T"
            case .nothing: "func Zero[T any]() T"
            }
        }
    }

    /// The loop and the function that take turns. The stubborn function doesn't look at what `yield` returns.
    package static func yielding(stubborn: Bool) -> FigureProgram {
        let call = stubborn ? "\t\t\tyield(i)" : "\t\t\tif !yield(i) {\n\t\t\t\treturn\n\t\t\t}"
        return .init(code: """
            func Count(n int) iter.Seq[int] {
            \treturn func(yield func(int) bool) {
            \t\tfor i := range n {
            \(call)
            \t\t}
            \t}
            }

            for v := range Count(5) {
            \tif v == 2 {
            \t\tbreak
            \t}
            \tfmt.Println(v)
            }
            """, output: stubborn ? "" : "0\n1", error: stubborn ? "panic: runtime error: range function continued iteration after function for loop body returned false" : nil)
    }

    package static var all: [FigureProgram] {
        [mapShared, pointerSteps, yielding(stubborn: false), yielding(stubborn: true)]
            + Escape.allCases.map(\.program) + Inference.allCases.map(\.program)
            + [false, true].flatMap { receiver in [false, true].map { methodSet(pointerReceiver: receiver, storesPointer: $0) } }
    }
}
