/// As 13 páginas de `accounts` e o que cada mudança delas põe no WAL. A primeira depois de um checkpoint leva a
/// página inteira, e é ela que conserta uma gravação interrompida.
public struct PageImages: Sendable, Equatable {
    public enum Entry: Sendable, Equatable { case checkpoint, image(Int), record(Int) }
    public enum Accident: Sendable, Equatable { case torn(Int), repaired(Int), refused(Int) }

    public static let count = 13
    /// Medidos em `accounts`: uma página sem o buraco do meio, e o registro de um `HOT_UPDATE`.
    public static let imageBytes = 8_028
    public static let recordBytes = 72

    public let enabled: Bool
    public private(set) var log: [Entry] = [.checkpoint]
    /// Páginas com imagem no WAL desde o último checkpoint.
    public private(set) var covered: Set<Int> = []
    /// Páginas mudadas na memória e ainda não gravadas.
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

    /// A energia acaba no meio da gravação de uma página: metade nova, metade velha.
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
