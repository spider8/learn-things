import LearnCore

/// Quatro campos em qualquer ordem, e os bytes vazios que cada ordem custa.
package struct PaddingSketch: Sendable, Equatable {
    package enum Field: CaseIterable, Sendable {
        case active, balance, paused, level

        package func name(_ lang: AppLanguage) -> String {
            switch self {
            case .active: lang.t("Active", "Ativo")
            case .balance: lang.t("Balance", "Saldo")
            case .paused: lang.t("Paused", "Pausado")
            case .level: lang.t("Level", "Nivel")
            }
        }

        package var type: String {
            switch self {
            case .active, .paused: "bool"
            case .balance: "int64"
            case .level: "int32"
            }
        }

        package var size: Int {
            switch self {
            case .active, .paused: 1
            case .balance: 8
            case .level: 4
            }
        }
    }

    package struct Slot: Sendable, Equatable {
        package let field: Field
        package let offset: Int
    }

    package private(set) var order: [Field]
    package init(_ order: [Field] = Field.allCases) { self.order = order }

    package mutating func move(_ index: Int, by step: Int) {
        guard order.indices.contains(index + step) else { return }
        order.swapAt(index, index + step)
    }

    package var slots: [Slot] {
        var offset = 0
        return order.map { field in
            offset = Self.round(offset, to: field.size)
            defer { offset += field.size }
            return Slot(field: field, offset: offset)
        }
    }

    package var size: Int {
        let last = slots.last.map { $0.offset + $0.field.size } ?? 0
        return Self.round(last, to: order.map(\.size).max() ?? 1)
    }

    package var used: Int { order.map(\.size).reduce(0, +) }

    /// Os bytes vazios, em trechos que não passam de uma linha de oito.
    package var gaps: [Range<Int>] {
        var gaps: [Range<Int>] = [], at = 0
        for edge in slots.map({ ($0.offset, $0.offset + $0.field.size) }) + [(size, size)] {
            while at < edge.0 {
                let end = min(edge.0, (at / 8 + 1) * 8)
                gaps.append(at..<end)
                at = end
            }
            at = edge.1
        }
        return gaps
    }

    private static func round(_ n: Int, to multiple: Int) -> Int { (n + multiple - 1) / multiple * multiple }
}

/// Onde o Go acha um nome escrito depois do ponto: na struct de fora, depois nas embutidas.
package enum NameLookup: CaseIterable, Sendable {
    case own, promoted, repeated, method, ambiguous

    package func code(_ lang: AppLanguage) -> String {
        switch self {
        case .own: lang.t("e.Department", "f.Setor")
        case .promoted, .repeated: lang.t("e.Name", "f.Nome")
        case .method: lang.t("e.Signature()", "f.Assinatura()")
        case .ambiguous: lang.t("c.Name", "c.Nome")
        }
    }

    package func program(_ lang: AppLanguage) -> CheckedProgram {
        let person = lang.t("""
        type Person struct{ Name string }

        func (p Person) Signature() string { return "-- " + p.Name }

        """, """
        type Pessoa struct{ Nome string }

        func (p Pessoa) Assinatura() string { return "-- " + p.Nome }

        """)
        let types = switch self {
        case .ambiguous: lang.t("type Company struct{ Name string }\n\ntype Contract struct {\n\tPerson\n\tCompany\n}\n",
                                "type Empresa struct{ Nome string }\n\ntype Contrato struct {\n\tPessoa\n\tEmpresa\n}\n")
        case .repeated: lang.t("type Employee struct {\n\tPerson\n\tDepartment string\n\tName string\n}\n",
                               "type Funcionario struct {\n\tPessoa\n\tSetor string\n\tNome string\n}\n")
        default: lang.t("type Employee struct {\n\tPerson\n\tDepartment string\n}\n", "type Funcionario struct {\n\tPessoa\n\tSetor string\n}\n")
        }
        let create = switch self {
        case .ambiguous: lang.t("c := Contract{Person{\"Ana\"}, Company{\"Acme\"}}", "c := Contrato{Pessoa{\"Ana\"}, Empresa{\"Acme\"}}")
        case .repeated: lang.t("e := Employee{Person{\"Ana\"}, \"Finance\", \"Aninha\"}", "f := Funcionario{Pessoa{\"Ana\"}, \"Financeiro\", \"Aninha\"}")
        default: lang.t("e := Employee{Person{\"Ana\"}, \"Finance\"}", "f := Funcionario{Pessoa{\"Ana\"}, \"Financeiro\"}")
        }
        return CheckedProgram("\(create)\nfmt.Println(\(code(lang)))", setup: person + "\n" + types, output: output(lang) ?? "",
                             failure: output(lang) == nil ? "ambiguous selector \(code(lang))" : nil)
    }

    package func output(_ lang: AppLanguage) -> String? {
        switch self {
        case .own: lang.t("Finance", "Financeiro")
        case .promoted: "Ana"
        case .repeated: "Aninha"
        case .method: "-- Ana"
        case .ambiguous: nil
        }
    }
}

/// O método que muda a cópia.
package enum ReceiverCopy {
    package static func program(_ lang: AppLanguage) -> CheckedProgram {
        lang == .en ? CheckedProgram("""
            func (p Product) Raise(amount int) {
            	p.Price += amount
            	fmt.Println("inside:", p.Price)
            }

            func main() {
            	coffee := Product{Name: "coffee", Price: 5}
            	coffee.Raise(10)
            	fmt.Println("after:", coffee.Price)
            }
            """, setup: "type Product struct {\n\tName string\n\tPrice int\n}\n", output: "inside: 15\nafter: 5")
            : CheckedProgram("""
            func (p Produto) Reajusta(aumento int) {
            	p.Preco += aumento
            	fmt.Println("dentro:", p.Preco)
            }

            func main() {
            	cafe := Produto{Nome: "café", Preco: 5}
            	cafe.Reajusta(10)
            	fmt.Println("depois:", cafe.Preco)
            }
            """, setup: "type Produto struct {\n\tNome string\n\tPreco int\n}\n", output: "dentro: 15\ndepois: 5")
    }
}
