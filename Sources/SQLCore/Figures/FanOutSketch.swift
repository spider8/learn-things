/// Um pai com dois filhos independentes, juntos na mesma consulta: cada linha do pai se repete uma vez
/// por linha do primeiro filho, e o valor do segundo vai junto.
package struct FanOutSketch: Sendable {
    package struct Parent: Identifiable, Sendable {
        package let id: Int
        /// As linhas do filho que são várias por pai.
        package let many: [String]
        /// O valor do filho que é um por pai, em centavos.
        package let value: Int

        package init(id: Int, many: [String], value: Int) {
            self.id = id
            self.many = many
            self.value = value
        }
    }

    package enum Way: String, CaseIterable, Sendable { case joinAll, aggregateFirst, distinct }

    package let parents: [Parent]

    package init(parents: [Parent]) { self.parents = parents }

    /// Os valores que chegam à função de agregação.
    package func values(_ way: Way) -> [Int] {
        switch way {
        case .joinAll: parents.flatMap { Array(repeating: $0.value, count: $0.many.count) }
        case .aggregateFirst: parents.map(\.value)
        case .distinct: Array(Set(parents.map(\.value))).sorted()
        }
    }

    package func sum(_ way: Way) -> Int { values(way).reduce(0, +) }
    package func average(_ way: Way) -> Double { Double(sum(way)) / Double(values(way).count) }

    // MARK: Três pedidos da Ana, com o nome dos produtos encurtado

    package static let ana = [
        Parent(id: 18, many: ["Notebook", "Smartphone A5", "Panelas"], value: 1_246_714),
        Parent(id: 57, many: ["Smartphone S10", "Air fryer 5L"], value: 496_516),
        Parent(id: 96, many: ["Fone com fio"], value: 8_810),
    ]
    /// Inventado: outro pedido, de um item, pago com o mesmo valor do 96.
    package static let twin = Parent(id: 241, many: ["Fone com fio"], value: 8_810)
}
