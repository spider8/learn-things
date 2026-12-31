import LearnCore

/// As duas metades de uma variável de interface depois de cada atribuição.
package enum InterfacePair: CaseIterable, Sendable {
    case empty, rectangle, circle, nilPointer, cleared

    package var statement: String {
        switch self {
        case .empty: "var f Shape"
        case .rectangle: "f = Rectangle{2, 5}"
        case .circle: "f = Circle{1}"
        case .nilPointer: "var s *Square; f = s"
        case .cleared: "f = nil"
        }
    }

    /// O nome do tipo guardado, como o `%T` escreve; nulo quando não há nenhum.
    package var type: String? {
        switch self {
        case .empty, .cleared: nil
        case .rectangle: "main.Rectangle"
        case .circle: "main.Circle"
        case .nilPointer: "*main.Square"
        }
    }

    /// A cópia para a qual a segunda metade aponta.
    package var value: String? {
        switch self {
        case .rectangle: "{2 5}"
        case .circle: "{1}"
        case .empty, .nilPointer, .cleared: nil
        }
    }

    package var isNil: Bool { self == .empty || self == .cleared }

    package var area: String? {
        switch self {
        case .rectangle: "10"
        case .circle: "3.14"
        case .empty, .nilPointer, .cleared: nil
        }
    }

    package static let panic = "invalid memory address or nil pointer dereference"

    package var program: CheckedProgram {
        let start = self == .empty ? "" : Self.empty.statement + "\n"
        return CheckedProgram("""
            \(start)\(statement)
            fmt.Println(f == nil)
            fmt.Printf("%T\\n", f)
            fmt.Println(f.Area())
            """, setup: Self.types, output: "\(isNil)\n\(type ?? "<nil>")" + (area.map { "\n" + $0 } ?? ""), failure: area == nil ? Self.panic : nil)
    }

    static let types = """
        type Shape interface{ Area() float64 }

        type Rectangle struct{ Width, Height float64 }

        func (r Rectangle) Area() float64 { return r.Width * r.Height }

        type Circle struct{ Radius float64 }

        func (c Circle) Area() float64 { return 3.14 * c.Radius * c.Radius }

        type Square struct{ Side float64 }

        func (s *Square) Area() float64 { return s.Side * s.Side }

        """
}

/// O laço em que a mesma linha chama duas funções.
package enum Dispatch {
    package static let program = CheckedProgram("""
        shapes := []Shape{Rectangle{2, 5}, Circle{1}}
        total := 0.0
        for _, f := range shapes {
        	total += f.Area()
        }
        fmt.Println(total)
        """, setup: InterfacePair.types, output: "13.14")
}

/// O valor entregue a `Describe`, o caso que o pega e o tipo que `x` tem ali dentro.
package enum TypeSwitch: CaseIterable, Sendable {
    case int, string, float, bool, `nil`, function

    package func argument(_ lang: AppLanguage) -> String {
        switch self {
        case .int: "21"
        case .string: lang.t("\"café\"", "\"pão\"")
        case .float: "2.5"
        case .bool: "true"
        case .nil: "nil"
        case .function: "Describe"
        }
    }

    /// A linha do caso, em `code`.
    package var line: Int {
        switch self {
        case .int: 3
        case .string: 5
        case .float, .bool: 7
        case .nil, .function: 9
        }
    }

    package var staticType: String {
        switch self {
        case .int: "int"
        case .string: "string"
        case .float, .bool, .nil, .function: "any"
        }
    }

    package func result(_ lang: AppLanguage) -> String {
        switch self {
        case .int: lang.t("the double is 42", "o dobro é 42")
        case .string: lang.t("5 bytes", "4 bytes")
        case .float: lang.t("a float64", "um float64")
        case .bool: lang.t("a bool", "um bool")
        case .nil, .function: lang.t("no idea", "não conheço")
        }
    }

    package static func code(_ lang: AppLanguage) -> String {
        """
        func Describe(v any) string {
        	switch x := v.(type) {
        	case int:
        		return fmt.Sprint("\(lang.t("the double is ", "o dobro é "))", x*2)
        	case string:
        		return fmt.Sprint(len(x), " bytes")
        	case bool, float64:
        		return fmt.Sprintf("\(lang.t("a", "um")) %T", x)
        	default:
        		return "\(lang.t("no idea", "não conheço"))"
        	}
        }
        """
    }

    package func program(_ lang: AppLanguage) -> CheckedProgram {
        CheckedProgram("fmt.Println(Describe(\(argument(lang))))", setup: Self.code(lang) + "\n", output: result(lang))
    }
}
