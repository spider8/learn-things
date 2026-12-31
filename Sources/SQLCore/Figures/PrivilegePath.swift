/// A statement on `fiscal_invoices` and the ACLs it consults, in order.
package struct PrivilegePath: Hashable, Sendable {
    package enum Who: String, CaseIterable, Sendable {
        case ana = "c27_ana", bruno = "c27_bruno", brunoReading = "c27_read", app = "c27_app", intruder = "c27_intruder", owner = "c27_owner", superuser = "postgres"

        /// The roles whose privileges apply to it: its own and those it inherits.
        package var identities: [String] {
            switch self {
            case .ana: [rawValue, "c27_read"]
            case .bruno: [rawValue, "c27_write"]
            default: [rawValue]
            }
        }
    }

    package enum Command: CaseIterable, Sendable {
        case number, cpf, insert
        package var letter: String { self == .insert ? "a" : "r" }
        package var column: String? { self == .number ? "number" : self == .cpf ? "cpf" : nil }
    }

    package enum Door: Sendable { case identity, schema, table, column }

    package struct Entry: Hashable, Sendable {
        package let grantee: String, letters: String
        package var text: String { "\(grantee)=\(letters)" }
    }

    package static let schemaACL = [Entry(grantee: "", letters: "U"), Entry(grantee: "c27_owner", letters: "C")]
    package static let tableACL = [Entry(grantee: "c27_write", letters: "a")]

    package var who: Who
    package var command: Command

    package init(_ who: Who, _ command: Command) {
        self.who = who
        self.command = command
    }

    package var columnACL: [Entry] { command == .number ? [Entry(grantee: "c27_read", letters: "r")] : [] }

    package func opens(_ entry: Entry, letter: String) -> Bool {
        (entry.grantee.isEmpty || who.identities.contains(entry.grantee)) && entry.letters.contains(letter)
    }

    package var tableOpens: Bool { Self.tableACL.contains { opens($0, letter: command.letter) } }
    package var allowed: Bool { who == .superuser || tableOpens || columnACL.contains { opens($0, letter: command.letter) } }

    /// Where the question goes through. The superuser consults no ACL at all, and the column is
    /// only looked at if the table wasn't enough.
    package var doors: [Door] { who == .superuser ? [.identity] : tableOpens ? [.identity, .schema, .table] : [.identity, .schema, .table, .column] }
}
