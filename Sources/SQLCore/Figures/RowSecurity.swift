/// The RLS of the `documents` table from chapter 27, with the three policies of the examples.
package struct RowSecurity: Hashable, Sendable {
    package enum Role: CaseIterable, Sendable { case app, owner, superuser }

    package struct Document: Hashable, Sendable, Identifiable {
        package let id: Int
        package let tenant: Int
        package let confidential: Bool
        package var title: String { "documento \(id)" }
    }

    /// The 30 documents of the setup.
    package static let documents = (1...30).map { Document(id: $0, tenant: 1 + $0 % 3, confidential: $0 % 4 == 0) }

    package var role = Role.app
    package var enabled = true
    package var forced = false
    /// `by_tenant`, permissive, for all commands.
    package var byTenant = true
    /// `public_models`, permissive, only for `SELECT`.
    package var publicModels = false
    /// `without_confidential`, restrictive, only for `SELECT`.
    package var noConfidential = false
    package var tenant: Int? = 2
    package var admin = false

    package init() {}

    /// Who bypasses it: everyone, with RLS off; the superuser, always; the owner, without `FORCE`.
    package var bypassed: Bool { !enabled || role == .superuser || (role == .owner && !forced) }

    package enum Sight: Hashable, Sendable {
        /// No RLS for this role.
        case open
        case tenant
        case publicModel
        /// A permissive one allowed it, and the restrictive one cut it.
        case cut
        case hidden
        package var visible: Bool { self == .open || self == .tenant || self == .publicModel }
    }

    /// Whether a `SELECT` sees the document, and why.
    package func sight(_ document: Document) -> Sight {
        if bypassed { return .open }
        let mine = byTenant && document.tenant == tenant
        guard mine || (publicModels && document.title.hasPrefix("documento 1")) else { return .hidden }
        if noConfidential, document.confidential, !admin { return .cut }
        return mine ? .tenant : .publicModel
    }

    package enum Command: CaseIterable, Sendable {
        case insertMine, insertNeighbour, updateNeighbour, updateConfidential, moveAway

        /// The document the statement looks for; nil on `INSERT`.
        package var target: Int? {
            switch self {
            case .insertMine, .insertNeighbour: nil
            case .updateNeighbour: 5
            case .updateConfidential: 4
            case .moveAway: 7
            }
        }

        /// The tenant where the row ends up, if it passes.
        package var landing: Int {
            switch self {
            case .insertMine, .updateConfidential: 2
            case .insertNeighbour, .updateNeighbour, .moveAway: 3
            }
        }

        package var sql: String {
            switch self {
            case .insertMine: "INSERT INTO documents (tenant_id, title) VALUES (2, 'novo')"
            case .insertNeighbour: "INSERT INTO documents (tenant_id, title) VALUES (3, 'novo')"
            case .updateNeighbour: "UPDATE documents SET title = title || '!' WHERE id = 5"
            case .updateConfidential: "UPDATE documents SET title = title || '!' WHERE id = 4"
            case .moveAway: "UPDATE documents SET tenant_id = 3 WHERE id = 7"
            }
        }
    }

    package enum Outcome: Sendable {
        case done
        /// The `USING` didn't find the row: zero rows, no error.
        case noRows
        /// The new row didn't pass the `WITH CHECK`: `42501`.
        case refused
    }

    package func outcome(_ command: Command) -> Outcome {
        if bypassed { return .done }
        let mayWrite = { (tenant: Int) in byTenant && tenant == self.tenant }
        guard let target = command.target else { return mayWrite(command.landing) ? .done : .refused }
        let document = Self.documents[target - 1]
        // The `WHERE` reads the row, and so the `UPDATE` also goes through the read policies.
        guard mayWrite(document.tenant), sight(document).visible else { return .noRows }
        let moved = Document(id: document.id, tenant: command.landing, confidential: document.confidential)
        return mayWrite(moved.tenant) && sight(moved).visible ? .done : .refused
    }
}
