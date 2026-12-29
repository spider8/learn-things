/// Os comandos que o aluno cruza na matriz de conflitos, com o modo que cada um pede na tabela.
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

    /// O primeiro comando de um modo, para quem toca numa célula.
    public init(_ mode: TableLock) { self = Self.allCases.first { $0.mode == mode } ?? .select }
}
