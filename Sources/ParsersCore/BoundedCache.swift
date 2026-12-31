/// Keeps the most recent results of an expensive function, up to `capacity` entries; the oldest
/// leaves when a new one arrives. The guide's diagrams redraw on every step of the player, and
/// without this each redraw recomputed the whole trace.
///
/// Deliberately not observable: kept in a `@State`, reading and writing it inside `body` doesn't
/// ask for another redraw.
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

    /// The value stored for `key`, or what `compute` returns, stored for next time.
    public func value(for key: Key, compute: () -> Value) -> Value {
        if let value = values[key] { return value }
        let value = compute()
        if order.count == capacity { values[order.removeFirst()] = nil }
        values[key] = value
        order.append(key)
        return value
    }
}
