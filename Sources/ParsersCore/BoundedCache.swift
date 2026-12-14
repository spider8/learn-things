/// Guarda os resultados mais recentes de uma função cara, até `capacity` entradas; a mais
/// antiga sai quando chega uma nova. Os diagramas do guia redesenham a cada passo do
/// reprodutor, e sem isso cada redesenho refazia o rastro inteiro.
///
/// Não é observável de propósito: guardado num `@State`, ler e gravar nele dentro do `body`
/// não pede outro redesenho.
public final class BoundedCache<Key: Hashable, Value> {
    public let capacity: Int
    private var values: [Key: Value] = [:]
    private var order: [Key] = []

    public init(capacity: Int) {
        precondition(capacity > 0)
        self.capacity = capacity
    }

    public var count: Int { values.count }

    public subscript(key: Key) -> Value? { values[key] }

    /// O valor guardado para `key`, ou o que `compute` devolver, guardado para a próxima vez.
    public func value(for key: Key, compute: () -> Value) -> Value {
        if let value = values[key] { return value }
        let value = compute()
        if order.count == capacity { values[order.removeFirst()] = nil }
        values[key] = value
        order.append(key)
        return value
    }
}
