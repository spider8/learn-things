/// The statements the learner crosses in the conflict matrix, with the mode each one requests on the table.
public enum LockCommand: String, CaseIterable, Sendable {
    case select, selectForUpdate, update
    case vacuum, analyze, createIndexConcurrently, validate
    case createIndex, addForeignKey, refreshConcurrently
    case addColumn, truncate

    public var name: String {
        switch self {
        case .select: "SELECT"
        case .selectForUpdate: "SELECT … FOR UPDATE"
        case .update: "UPDATE"
        case .vacuum: "VACUUM"
        case .analyze: "ANALYZE"
        case .createIndexConcurrently: "CREATE INDEX CONCURRENTLY"
        case .validate: "VALIDATE CONSTRAINT"
        case .createIndex: "CREATE INDEX"
        case .addForeignKey: "ADD FOREIGN KEY"
        case .refreshConcurrently: "REFRESH … CONCURRENTLY"
        case .addColumn: "ADD COLUMN"
        case .truncate: "TRUNCATE"
        }
    }

    public var mode: TableLock {
        switch self {
        case .select: .accessShare
        case .selectForUpdate: .rowShare
        case .update: .rowExclusive
        case .vacuum, .analyze, .createIndexConcurrently, .validate: .shareUpdateExclusive
        case .createIndex: .share
        case .addForeignKey: .shareRowExclusive
        case .refreshConcurrently: .exclusive
        case .addColumn, .truncate: .accessExclusive
        }
    }

    /// The first statement of a mode, for when someone taps or clicks a cell.
    public init(_ mode: TableLock) { self = Self.allCases.first { $0.mode == mode } ?? .select }
}
