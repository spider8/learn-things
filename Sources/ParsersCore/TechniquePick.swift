/// The comparison table's "my situation" filter, from `demos.json`.
public struct TechniquePicks: Decodable, Sendable {
    /// The note shown while no chip is selected.
    public let unfiltered: String
    /// Keyed by chip id (`data-pick`).
    public let picks: [String: TechniquePick]
}

/// A scenario of the filter: the table rows it highlights (by `data-k` keys) and the note
/// displayed in place of the unfiltered caption.
public struct TechniquePick: Decodable, Sendable, Hashable {
    public let rows: Set<String>
    public let note: String
}
