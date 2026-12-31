import LearnCore

/// Em que ordem um programa prepara os pacotes antes da `main`. As linhas são código de verdade: o
/// teste monta os arquivos com elas e compara a ordem e os valores com o `go`.
package struct InitSketch: Sendable {
    package enum Program: CaseIterable, Sendable {
        /// Três pacotes, um importando o outro.
        case chain
        /// Um pacote só, com a variável calculada declarada antes das que ela usa.
        case dependent
        /// Dois pacotes que se importam.
        case cycle
    }

    package struct Row: Equatable, Sendable {
        package let code: String
        /// A variável que a linha muda, e quanto ela vale depois. A `main` só imprime.
        package let variable: String?
        package let value: String
        /// As linhas do mesmo pacote de que esta precisa.
        var needs: [Int] = []
    }

    package struct Package: Equatable, Sendable {
        package let name: String
        package let imports: String?
        package let rows: [Row]
    }

    package struct Place: Hashable, Sendable {
        package let package: Int
        package let row: Int

        package init(package: Int, row: Int) {
            self.package = package
            self.row = row
        }
    }

    package let packages: [Package]

    package init(_ program: Program, _ lang: AppLanguage) {
        let unit = lang.t("dollars", "reais")
        switch program {
        case .chain:
            packages = [
                Package(name: "main", imports: "shop", rows: [
                    Row(code: "var label = fmt.Sprint(shop.Total)", variable: "label", value: "230"),
                    Row(code: "func init() { label += \" \(unit)\" }", variable: "label", value: "230 \(unit)"),
                    Row(code: "func main() { fmt.Println(label) }", variable: nil, value: "230 \(unit)"),
                ]),
                Package(name: "shop", imports: "price", rows: [
                    Row(code: "var Total = 100 + price.Rate", variable: "Total", value: "115"),
                    Row(code: "func init() { Total *= 2 }", variable: "Total", value: "230"),
                ]),
                Package(name: "price", imports: nil, rows: [
                    Row(code: "var Rate = 10", variable: "Rate", value: "10"),
                    Row(code: "func init() { Rate += 5 }", variable: "Rate", value: "15"),
                ]),
            ]
        case .dependent:
            packages = [
                Package(name: "main", imports: nil, rows: [
                    Row(code: "var total = price * amount", variable: "total", value: "15", needs: [1, 2]),
                    Row(code: "var price = 5", variable: "price", value: "5"),
                    Row(code: "var amount = 3", variable: "amount", value: "3"),
                    Row(code: "func init() { total *= 2 }", variable: "total", value: "30"),
                    Row(code: "func main() { fmt.Println(total) }", variable: nil, value: "30"),
                ]),
            ]
        case .cycle:
            packages = [
                Package(name: "main", imports: "shop", rows: [Row(code: "func main() { fmt.Println(shop.Total) }", variable: nil, value: "")]),
                Package(name: "shop", imports: "price", rows: [Row(code: "var Total = 100 + price.Rate", variable: "Total", value: "")]),
                Package(name: "price", imports: "shop", rows: [Row(code: "var Rate = shop.Total / 10", variable: "Rate", value: "")]),
            ]
        }
    }

    /// A ordem em que as linhas rodam, ou `nil` se os pacotes se importam em círculo.
    package var order: [Place]? {
        var ready: Set<String> = [], order: [Place] = []
        while ready.count < packages.count {
            // Quem já tem o que importa pronto é preparado inteiro, antes de qualquer outro.
            guard let next = packages.indices.first(where: { !ready.contains(packages[$0].name) && (packages[$0].imports.map(ready.contains) ?? true) }) else { return nil }
            let rows = packages[next].rows
            var done: [Int] = []
            // Entre as variáveis que não esperam por ninguém, a que foi declarada primeiro.
            let variables = rows.indices.filter { rows[$0].code.hasPrefix("var ") }
            while done.count < variables.count {
                guard let row = variables.first(where: { !done.contains($0) && rows[$0].needs.allSatisfy(done.contains) }) else { return nil }
                done.append(row)
            }
            order += (done + rows.indices.filter { !variables.contains($0) }).map { Place(package: next, row: $0) }
            ready.insert(packages[next].name)
        }
        return order
    }
}
