import LearnCore

/// Um erro embrulhado duas vezes, da camada de fora para a de dentro. Com um `%v` no meio, a corrente acaba
/// na segunda camada.
package struct ErrorChain: Sendable, Equatable {
    package struct Layer: Sendable, Equatable {
        package let type: String
        /// O que esta camada acrescenta à mensagem.
        package let text: String
    }

    package let broken: Bool
    package let layers: [Layer]

    package init(broken: Bool, _ lang: AppLanguage) {
        self.broken = broken
        let outer = Layer(type: "*fmt.wrapError", text: lang.t("loading the profile: …", "carregando o cadastro: …"))
        let age = lang.t("reading the age: ", "lendo a idade: ")
        layers = broken
            ? [outer, Layer(type: "*errors.errorString", text: age + "strconv.Atoi: …")]
            : [outer, Layer(type: "*fmt.wrapError", text: age + "…"), Layer(type: "*strconv.NumError", text: "strconv.Atoi: parsing \"4x2\": …"),
               Layer(type: "strconv.ErrSyntax", text: "invalid syntax")]
    }

    package static func build(broken: Bool, _ lang: AppLanguage) -> String {
        """
        _, err := strconv.Atoi("4x2")
        err = fmt.Errorf("\(lang.t("reading the age", "lendo a idade")): \(broken ? "%v" : "%w")", err)
        err = fmt.Errorf("\(lang.t("loading the profile", "carregando o cadastro")): %w", err)
        """
    }
}

package enum ErrorQuestion: CaseIterable, Sendable {
    case isSyntax, asNumError, isEOF, equals

    package var code: String {
        switch self {
        case .isSyntax: "errors.Is(err, strconv.ErrSyntax)"
        case .asNumError: "errors.As(err, &num)"
        case .isEOF: "errors.Is(err, io.EOF)"
        case .equals: "err == strconv.ErrSyntax"
        }
    }

    /// A camada que responde sim, e quantas foram olhadas até a resposta.
    package func search(_ chain: ErrorChain) -> (found: Int?, looked: Int) {
        let wanted: Int? = switch self {
        case .isSyntax: 3
        case .asNumError: 2
        case .isEOF, .equals: nil
        }
        if self == .equals { return (nil, 1) }
        guard let wanted, wanted < chain.layers.count else { return (nil, chain.layers.count) }
        return (wanted, wanted + 1)
    }

    package func program(broken: Bool, _ lang: AppLanguage) -> CheckedProgram {
        let chain = ErrorChain(broken: broken, lang)
        // O programa também escreve o tipo de cada camada: é a coluna que a figura mostra.
        return CheckedProgram("""
            \(ErrorChain.build(broken: broken, lang))
            var num *strconv.NumError
            _ = num
            fmt.Println(\(code))
            for e := err; e != nil; e = errors.Unwrap(e) {
            	fmt.Printf("%T\\n", e)
            }
            """, output: ([search(chain).found == nil ? "false" : "true"] + chain.layers.map { $0.type == "strconv.ErrSyntax" ? "*errors.errorString" : $0.type }).joined(separator: "\n"))
    }
}

/// O pânico que desce a pilha, com e sem alguém para segurá-lo.
package enum PanicPrograms {
    package static func recovered(_ lang: AppLanguage) -> CheckedProgram {
        program(lang, deferred: """
            defer func() {
            		fmt.Println("\(lang.t("recovered", "recuperado")):", recover())
            	}()
            """, output: """
            \(lang.t("defer of c", "defer de c"))
            \(lang.t("recovered", "recuperado")): \(lang.t("broke", "quebrou"))
            \(lang.t("end of a", "fim de a"))
            \(lang.t("defer of a", "defer de a"))
            """)
    }

    package static func loose(_ lang: AppLanguage) -> CheckedProgram {
        program(lang, deferred: "defer fmt.Println(\"\(lang.t("defer of b", "defer de b"))\")", output: """
            \(lang.t("defer of c", "defer de c"))
            \(lang.t("defer of b", "defer de b"))
            \(lang.t("defer of a", "defer de a"))
            """, failure: lang.t("broke", "quebrou"))
    }

    private static func program(_ lang: AppLanguage, deferred: String, output: String, failure: String? = nil) -> CheckedProgram {
        CheckedProgram("""
            func c() {
            	defer fmt.Println("\(lang.t("defer of c", "defer de c"))")
            	panic("\(lang.t("broke", "quebrou"))")
            }

            func b() {
            	\(deferred)
            	c()
            	fmt.Println("\(lang.t("end of b", "fim de b"))")
            }

            func a() {
            	defer fmt.Println("\(lang.t("defer of a", "defer de a"))")
            	b()
            	fmt.Println("\(lang.t("end of a", "fim de a"))")
            }

            func main() {
            	a()
            }
            """, output: output, failure: failure)
    }
}
