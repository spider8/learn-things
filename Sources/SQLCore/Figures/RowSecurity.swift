/// A RLS da tabela `documentos` do capítulo 27, com as três policies dos exemplos.
package struct RowSecurity: Hashable, Sendable {
    package enum Role: CaseIterable, Sendable { case app, owner, superuser }

    package struct Document: Hashable, Sendable, Identifiable {
        package let id: Int
        package let tenant: Int
        package let confidential: Bool
        package var title: String { "documento \(id)" }
    }

    /// Os 30 documentos do setup.
    package static let documents = (1...30).map { Document(id: $0, tenant: 1 + $0 % 3, confidential: $0 % 4 == 0) }

    package var role = Role.app
    package var enabled = true
    package var forced = false
    /// `por_tenant`, permissiva, para todos os comandos.
    package var byTenant = true
    /// `modelos_publicos`, permissiva, só para `SELECT`.
    package var publicModels = false
    /// `sem_confidencial`, restritiva, só para `SELECT`.
    package var noConfidential = false
    package var tenant: Int? = 2
    package var admin = false

    package init() {}

    /// Quem passa por fora: todos, com a RLS desligada; o superusuário, sempre; o dono, sem `FORCE`.
    package var bypassed: Bool { !enabled || role == .superuser || (role == .owner && !forced) }

    package enum Sight: Hashable, Sendable {
        /// Sem RLS para esta role.
        case open
        case tenant
        case publicModel
        /// Uma permissiva deixou, e a restritiva cortou.
        case cut
        case hidden
        package var visible: Bool { self == .open || self == .tenant || self == .publicModel }
    }

    /// Se um `SELECT` vê o documento, e por quê.
    package func sight(_ document: Document) -> Sight {
        if bypassed { return .open }
        let mine = byTenant && document.tenant == tenant
        guard mine || (publicModels && document.title.hasPrefix("documento 1")) else { return .hidden }
        if noConfidential, document.confidential, !admin { return .cut }
        return mine ? .tenant : .publicModel
    }

    package enum Command: CaseIterable, Sendable {
        case insertMine, insertNeighbour, updateNeighbour, updateConfidential, moveAway

        /// O documento que o comando procura; nulo no `INSERT`.
        package var target: Int? {
            switch self {
            case .insertMine, .insertNeighbour: nil
            case .updateNeighbour: 5
            case .updateConfidential: 4
            case .moveAway: 7
            }
        }

        /// O tenant em que a linha fica, se passar.
        package var landing: Int {
            switch self {
            case .insertMine, .updateConfidential: 2
            case .insertNeighbour, .updateNeighbour, .moveAway: 3
            }
        }

        package var sql: String {
            switch self {
            case .insertMine: "INSERT INTO documentos (tenant_id, titulo) VALUES (2, 'novo')"
            case .insertNeighbour: "INSERT INTO documentos (tenant_id, titulo) VALUES (3, 'novo')"
            case .updateNeighbour: "UPDATE documentos SET titulo = titulo || '!' WHERE id = 5"
            case .updateConfidential: "UPDATE documentos SET titulo = titulo || '!' WHERE id = 4"
            case .moveAway: "UPDATE documentos SET tenant_id = 3 WHERE id = 7"
            }
        }
    }

    package enum Outcome: Sendable {
        case done
        /// O `USING` não achou a linha: zero linhas, sem erro.
        case noRows
        /// A linha nova não passou no `WITH CHECK`: `42501`.
        case refused
    }

    package func outcome(_ command: Command) -> Outcome {
        if bypassed { return .done }
        let mayWrite = { (tenant: Int) in byTenant && tenant == self.tenant }
        guard let target = command.target else { return mayWrite(command.landing) ? .done : .refused }
        let document = Self.documents[target - 1]
        // O `WHERE` lê a linha, e por isso o `UPDATE` passa também pelas policies de leitura.
        guard mayWrite(document.tenant), sight(document).visible else { return .noRows }
        let moved = Document(id: document.id, tenant: command.landing, confidential: document.confidential)
        return mayWrite(moved.tenant) && sight(moved).visible ? .done : .refused
    }
}
