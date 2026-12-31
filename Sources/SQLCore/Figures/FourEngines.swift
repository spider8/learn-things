import Foundation

/// The same invalid value handed to four databases: reject, change the data, or store it as it
/// came. PostgreSQL and SQLite checked by test; MySQL and SQL Server come from the documentation.
package struct FourEngines: Hashable, Sendable {
    package enum Input: CaseIterable, Sendable {
        case longText, letterO, big, badDate, money
        package var literal: String {
            switch self {
            case .longText: "'Maximiliano Augusto'"
            case .letterO: "'3O'"
            case .big: "40000"
            case .badDate: "'2025-02-30'"
            case .money: "'R$ 10,00'"
            }
        }
        package var type: String {
            switch self {
            case .longText: "varchar(10)"
            case .letterO, .big: "smallint"
            case .badDate: "date"
            case .money: "numeric(10,2)"
            }
        }
    }

    package enum Engine: String, CaseIterable, Sendable { case postgres = "PostgreSQL", mysql = "MySQL", sqlite = "SQLite", sqlServer = "SQL Server" }

    package enum Outcome: Hashable, Sendable {
        /// The error code, when the chapter quotes it.
        case refused(String?)
        case changed(String)
        case kept(String)
    }

    package var input: Input
    package var looseMySQL = false
    package var strictSQLite = false

    package init(_ input: Input) { self.input = input }

    /// SQLite's `STRICT` tables only accept its own types.
    package var strictType: String {
        switch input {
        case .longText, .badDate: "TEXT"
        case .letterO, .big: "INT"
        case .money: "REAL"
        }
    }

    package func outcome(_ engine: Engine) -> Outcome {
        switch engine {
        case .postgres:
            switch input {
            case .longText: .refused("22001")
            case .letterO, .money: .refused("22P02")
            case .big: .refused("22003")
            case .badDate: .refused("22008")
            }
        case .mysql where looseMySQL:
            switch input {
            case .longText: .changed("Maximilian")
            case .letterO: .changed("3")
            case .big: .changed("32767")
            case .badDate: .changed("0000-00-00")
            case .money: .changed("0.00")
            }
        case .mysql:
            switch input {
            case .longText: .refused("1406")
            case .letterO: .refused("1265")
            case .big: .refused("1264")
            case .badDate, .money: .refused(nil)
            }
        case .sqlite where strictSQLite && (input == .letterO || input == .money): .refused(nil)
        case .sqlite:
            .kept(input.literal.replacingOccurrences(of: "'", with: "") + (input == .big ? " (integer)" : " (text)"))
        case .sqlServer:
            switch input {
            case .longText: .refused("2628")
            case .letterO: .refused("245")
            default: .refused(nil)
            }
        }
    }
}
