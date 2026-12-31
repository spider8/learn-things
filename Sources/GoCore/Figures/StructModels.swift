import LearnCore

/// Four fields in any order, and the empty bytes each order costs.
package struct PaddingSketch: Sendable, Equatable {
    package enum Field: CaseIterable, Sendable {
        case active, balance, paused, level

        package var name: String {
            switch self {
            case .active: "Active"
            case .balance: "Balance"
            case .paused: "Paused"
            case .level: "Level"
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

    /// The empty bytes, in stretches that don't go past one row of eight.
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

/// Where Go finds a name written after the dot: in the outer struct, then in the embedded ones.
package enum NameLookup: CaseIterable, Sendable {
    case own, promoted, repeated, method, ambiguous

    package var code: String {
        switch self {
        case .own: "e.Department"
        case .promoted, .repeated: "e.Name"
        case .method: "e.Signature()"
        case .ambiguous: "c.Name"
        }
    }

    package func program(_ lang: AppLanguage) -> CheckedProgram {
        let person = """
        type Person struct{ Name string }

        func (p Person) Signature() string { return "-- " + p.Name }

        """
        let types = switch self {
        case .ambiguous: "type Company struct{ Name string }\n\ntype Contract struct {\n\tPerson\n\tCompany\n}\n"
        case .repeated: "type Employee struct {\n\tPerson\n\tDepartment string\n\tName string\n}\n"
        default: "type Employee struct {\n\tPerson\n\tDepartment string\n}\n"
        }
        let department = Self.department(lang)
        let create = switch self {
        case .ambiguous: "c := Contract{Person{\"Ana\"}, Company{\"Acme\"}}"
        case .repeated: "e := Employee{Person{\"Ana\"}, \"\(department)\", \"Aninha\"}"
        default: "e := Employee{Person{\"Ana\"}, \"\(department)\"}"
        }
        return CheckedProgram("\(create)\nfmt.Println(\(code))", setup: person + "\n" + types, output: output(lang) ?? "",
                             failure: output(lang) == nil ? "ambiguous selector \(code)" : nil)
    }

    /// Ana's department.
    package static func department(_ lang: AppLanguage) -> String { lang.t("Finance", "Financeiro") }

    package func output(_ lang: AppLanguage) -> String? {
        switch self {
        case .own: Self.department(lang)
        case .promoted: "Ana"
        case .repeated: "Aninha"
        case .method: "-- Ana"
        case .ambiguous: nil
        }
    }
}

/// The method that changes the copy.
package enum ReceiverCopy {
    package static func product(_ lang: AppLanguage) -> String { lang.t("coffee", "café") }

    package static func program(_ lang: AppLanguage) -> CheckedProgram {
        let inside = lang.t("inside", "dentro"), after = lang.t("after", "depois")
        return CheckedProgram("""
            func (p Product) Raise(amount int) {
            	p.Price += amount
            	fmt.Println("\(inside):", p.Price)
            }

            func main() {
            	coffee := Product{Name: "\(product(lang))", Price: 5}
            	coffee.Raise(10)
            	fmt.Println("\(after):", coffee.Price)
            }
            """, setup: "type Product struct {\n\tName string\n\tPrice int\n}\n", output: "\(inside): 15\n\(after): 5")
    }
}
