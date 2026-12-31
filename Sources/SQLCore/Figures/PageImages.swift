/// The 13 pages of `accounts` and what each change to them puts in the WAL. The first one after a
/// checkpoint carries the whole page, and that is what repairs an interrupted write.
public struct PageImages: Sendable, Equatable {
    public enum Entry: Sendable, Equatable { case checkpoint, image(Int), record(Int) }
    public enum Accident: Sendable, Equatable { case torn(Int), repaired(Int), refused(Int) }

    public static let count = 13
    /// Measured on `accounts`: a page without the hole in the middle, and the record of a `HOT_UPDATE`.
    public static let imageBytes = 8_028
    public static let recordBytes = 72

    public let enabled: Bool
    public private(set) var log: [Entry] = [.checkpoint]
    /// Pages with an image in the WAL since the last checkpoint.
    public private(set) var covered: Set<Int> = []
    /// Pages changed in memory and not yet written.
    public private(set) var dirty: Set<Int> = []
    public private(set) var accident: Accident?

    public init(enabled: Bool) { self.enabled = enabled }

    public mutating func update(_ page: Int) {
        guard accident == nil else { return }
        if enabled, covered.insert(page).inserted { log.append(.image(page)) } else { log.append(.record(page)) }
        dirty.insert(page)
    }

    public mutating func checkpoint() {
        guard accident == nil else { return }
        log.append(.checkpoint)
        covered = []
        dirty = []
    }

    /// The power goes out in the middle of writing a page: half new, half old.
    public mutating func cutPower() {
        guard accident == nil, let page = dirty.min() else { return }
        accident = .torn(page)
    }

    public mutating func recover() {
        guard case .torn(let page) = accident else { return }
        accident = covered.contains(page) ? .repaired(page) : .refused(page)
    }

    public var images: Int { log.count { if case .image = $0 { true } else { false } } }
    public var records: Int { log.count { $0 != .checkpoint } }
    public var bytes: Int { images * Self.imageBytes + records * Self.recordBytes }
}
