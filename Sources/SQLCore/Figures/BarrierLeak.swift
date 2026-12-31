/// The view's filter and the reader's function over the `employees` table: which is evaluated
/// first, and what the function sees.
package struct BarrierLeak: Hashable, Sendable {
    package struct Employee: Hashable, Sendable {
        package let name: String, department: String, salary: Int
        package var visible: Bool { department == "Tecnologia" }
    }

    package static let employees: [Employee] = [
        ("Helena Prado", "Diretoria", 42_000), ("Marcos Tavares", "Tecnologia", 35_000), ("Renata Lopes", "Operações", 33_000), ("Paulo Siqueira", "Tecnologia", 24_000),
        ("Tânia Queiroz", "Tecnologia", 23_500), ("Igor Bastos", "Tecnologia", 18_500), ("Luana Reis", "Tecnologia", 19_000), ("Otávio Melo", "Tecnologia", 12_500),
        ("Bianca Torres", "Tecnologia", 12_800), ("Caio Dantas", "Tecnologia", 7_200), ("Débora Pires", "Tecnologia", 15_500), ("Eduardo Farias", "Tecnologia", 9_800),
        ("Fernanda Luz", "Operações", 21_000), ("Gustavo Brito", "Operações", 8_900), ("Heloísa Campos", "Operações", 8_700), ("Ivan Rezende", "Operações", 19_500),
        ("Júlia Sampaio", "Operações", 4_800), ("Kleber Nogueira", "Operações", 4_800), ("Laura Vasconcelos", "Operações", 5_100), ("Mateus Coelho", "Tecnologia", 2_500),
    ].map { Employee(name: $0.0, department: $0.1, salary: $0.2) }

    package var cheap = true
    package var barrier = false
    package var leakproof = false

    package init(cheap: Bool = true, barrier: Bool = false, leakproof: Bool = false) {
        (self.cheap, self.barrier, self.leakproof) = (cheap, barrier, leakproof)
    }

    package var spyFirst: Bool { cheap && (!barrier || leakproof) }
    package var noted: [Employee] { Self.employees.filter { spyFirst || $0.visible } }
    package var returned: Int { Self.employees.count(where: \.visible) }
}
