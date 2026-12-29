/// Um comando em `notas_fiscais` e as ACLs que ele consulta, na ordem.
package struct PrivilegePath: Hashable, Sendable {
    package enum Who: String, CaseIterable, Sendable {
        case ana = "c27_ana", bruno = "c27_bruno", brunoReading = "c27_leitura", app = "c27_app", intruder = "c27_intruso", owner = "c27_dono", superuser = "postgres"

        /// As roles cujos privilégios valem para ela: a própria e as que herda.
        package var identities: [String] {
            switch self {
            case .ana: [rawValue, "c27_leitura"]
            case .bruno: [rawValue, "c27_escrita"]
            default: [rawValue]
            }
        }
    }

    package enum Command: CaseIterable, Sendable {
        case number, cpf, insert
        package var letter: String { self == .insert ? "a" : "r" }
        package var column: String? { self == .number ? "numero" : self == .cpf ? "cpf" : nil }
    }

    package enum Door: Sendable { case identity, schema, table, column }

    package struct Entry: Hashable, Sendable {
        package let grantee: String, letters: String
        package var text: String { "\(grantee)=\(letters)" }
    }

    package static let schemaACL = [Entry(grantee: "", letters: "U"), Entry(grantee: "c27_dono", letters: "C")]
    package static let tableACL = [Entry(grantee: "c27_escrita", letters: "a")]

    package var who: Who
    package var command: Command

    package init(_ who: Who, _ command: Command) {
        self.who = who
        self.command = command
    }

    package var columnACL: [Entry] { command == .number ? [Entry(grantee: "c27_leitura", letters: "r")] : [] }

    package func opens(_ entry: Entry, letter: String) -> Bool {
        (entry.grantee.isEmpty || who.identities.contains(entry.grantee)) && entry.letters.contains(letter)
    }

    package var tableOpens: Bool { Self.tableACL.contains { opens($0, letter: command.letter) } }
    package var allowed: Bool { who == .superuser || tableOpens || columnACL.contains { opens($0, letter: command.letter) } }

    /// Onde a pergunta passa. O superusuário não consulta ACL nenhuma, e a coluna só é olhada se a tabela não bastou.
    package var doors: [Door] { who == .superuser ? [.identity] : tableOpens ? [.identity, .schema, .table] : [.identity, .schema, .table, .column] }
}
