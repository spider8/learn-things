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
        let shop = lang.t("shop", "loja"), price = lang.t("price", "preco"), rate = lang.t("Rate", "Taxa")
        let total = lang.t("total", "total"), cost = lang.t("price", "preco"), amount = lang.t("amount", "quantidade")
        let label = lang.t("label", "aviso"), unit = lang.t("dollars", "reais")
        switch program {
        case .chain:
            packages = [
                Package(name: "main", imports: shop, rows: [
                    Row(code: "var \(label) = fmt.Sprint(\(shop).Total)", variable: label, value: "230"),
                    Row(code: "func init() { \(label) += \" \(unit)\" }", variable: label, value: "230 \(unit)"),
                    Row(code: "func main() { fmt.Println(\(label)) }", variable: nil, value: "230 \(unit)"),
                ]),
                Package(name: shop, imports: price, rows: [
                    Row(code: "var Total = 100 + \(price).\(rate)", variable: "Total", value: "115"),
                    Row(code: "func init() { Total *= 2 }", variable: "Total", value: "230"),
                ]),
                Package(name: price, imports: nil, rows: [
                    Row(code: "var \(rate) = 10", variable: rate, value: "10"),
                    Row(code: "func init() { \(rate) += 5 }", variable: rate, value: "15"),
                ]),
            ]
        case .dependent:
            packages = [
                Package(name: "main", imports: nil, rows: [
                    Row(code: "var \(total) = \(cost) * \(amount)", variable: total, value: "15", needs: [1, 2]),
                    Row(code: "var \(cost) = 5", variable: cost, value: "5"),
                    Row(code: "var \(amount) = 3", variable: amount, value: "3"),
                    Row(code: "func init() { \(total) *= 2 }", variable: total, value: "30"),
                    Row(code: "func main() { fmt.Println(\(total)) }", variable: nil, value: "30"),
                ]),
            ]
        case .cycle:
            packages = [
                Package(name: "main", imports: shop, rows: [Row(code: "func main() { fmt.Println(\(shop).Total) }", variable: nil, value: "")]),
                Package(name: shop, imports: price, rows: [Row(code: "var Total = 100 + \(price).\(rate)", variable: "Total", value: "")]),
                Package(name: price, imports: shop, rows: [Row(code: "var \(rate) = \(shop).Total / 10", variable: rate, value: "")]),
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
