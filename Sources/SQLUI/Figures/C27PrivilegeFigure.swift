import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The question that goes through the ACLs, in the order the server consults them.
struct PrivilegeFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var path = PrivilegePath(.ana, .number)

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Who asks", "Quem pede"), selection: $path.who, options: PrivilegePath.Who.allCases.map {
                    ($0, $0 == .brunoReading ? lang.t("c27_bruno, after SET ROLE c27_read", "c27_bruno, depois de SET ROLE c27_read") : $0.rawValue)
                })
                FigurePicker(label: lang.t("What they ask", "O que pede"), selection: $path.command, options: [(.number, "SELECT number"), (.cpf, "SELECT cpf"), (.insert, "INSERT")])
            }
            FigureSteps(notes: path.doors.indices.map(note), pace: .milliseconds(2800)) { step in PrivilegeDoors(path: path, step: step) }
                .id(path)
        }
    }

    private func note(_ i: Int) -> String {
        let last = i == path.doors.count - 1
        switch path.doors[i] {
        case .identity:
            switch path.who {
            case .superuser: return lang.t("A superuser doesn't go through any ACL. That's why the application shouldn't connect as one.", "Um superusuário não passa por ACL nenhuma. É por isso que a aplicação não deve se conectar como um.")
            case .ana: return lang.t("Ana inherits from `c27_read`: what was granted to either of the two counts.", "Ana herda de `c27_read`: vale o que foi concedido a qualquer uma das duas.")
            case .bruno: return lang.t("Bruno inherits from `c27_write`. Bruno is also a member of `c27_read`, but **without inheriting**: it would have to be assumed.", "Bruno herda de `c27_write`. Também é membro de `c27_read`, mas **sem herdar**: teria de assumi-la.")
            case .brunoReading: return lang.t("After `SET ROLE`, Bruno **is** `c27_read`. What came from `c27_write` stayed behind.", "Depois do `SET ROLE`, Bruno **é** `c27_read`. O que vinha de `c27_write` ficou para trás.")
            case .owner: return lang.t("`c27_owner` owns other tables, but this one belongs to `postgres`. Here it's a role like any other.", "`c27_owner` é dona de outras tabelas, mas esta é de `postgres`. Aqui ela é uma role como as outras.")
            default: return lang.t("`\(path.who.rawValue)` doesn't inherit from anyone. Only what was granted to it, or to `PUBLIC`, counts.", "`\(path.who.rawValue)` não herda de ninguém. Só vale o que foi concedido a ela, ou a `PUBLIC`.")
            }
        case .schema:
            return lang.t("The entry with nothing before the `=` is `PUBLIC`, and `U` is `USAGE`. Everyone gets into the schema.", "A entrada sem nada antes do `=` é `PUBLIC`, e `U` é `USAGE`. Todos entram no schema.")
        case .table:
            return last ? lang.t("`a` is `INSERT`, and it was granted on the whole table. **Allowed**, without looking at any column.", "`a` é `INSERT`, e foi concedido na tabela inteira. **Permitido**, sem olhar coluna nenhuma.")
                : lang.t("The table's ACL has no `\(path.command.letter)` for them. It isn't a refusal yet: the privilege may be on the columns.", "A ACL da tabela não tem `\(path.command.letter)` para ela. Ainda não é uma recusa: o privilégio pode estar nas colunas.")
        case .column:
            if path.allowed { return lang.t("The column `number` has `r` for `c27_read`. **Allowed**.", "A coluna `number` tem `r` para `c27_read`. **Permitido**.") }
            return path.command == .cpf
                ? lang.t("Nobody received `r` on `cpf`. Error **42501**, and `SELECT *` fails for the same reason.", "Ninguém recebeu `r` em `cpf`. Erro **42501**, e o `SELECT *` falha pelo mesmo motivo.")
                : lang.t("No entry opens for them. Error **42501**: permission denied for table fiscal_invoices.", "Nenhuma entrada abre para ela. Erro **42501**: permission denied for table fiscal_invoices.")
        }
    }
}

private struct PrivilegeDoors: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let path: PrivilegePath
    let step: Int

    private var k: CGFloat { scale.figureScale }

    var body: some View {
        VStack(spacing: 6) {
            row(.identity, lang.t("counts as", "vale como"), path.who.identities.map { ($0, true) })
            row(.schema, lang.t("schema", "schema"), PrivilegePath.schemaACL.map { ($0.text, path.opens($0, letter: "U")) })
            row(.table, lang.t("table", "tabela"), PrivilegePath.tableACL.map { ($0.text, path.opens($0, letter: path.command.letter)) })
            row(.column, lang.t("column", "coluna") + (path.command.column.map { " \($0)" } ?? ""), path.columnACL.map { ($0.text, path.opens($0, letter: path.command.letter)) })
        }
        .frame(maxWidth: 520 * k)
    }

    private func row(_ door: PrivilegePath.Door, _ name: String, _ entries: [(String, Bool)]) -> some View {
        let i = path.doors.firstIndex(of: door), here = i == step, reached = i.map { $0 <= step } ?? false
        let opened = entries.contains { $0.1 }, last = i == path.doors.count - 1
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        let tint = !reached ? Theme.secondary : opened || path.who == .superuser ? Theme.pass : last ? Theme.fail : Theme.warn
        return HStack(spacing: 10) {
            Text(verbatim: name).font(.system(size: max(12 * k, 11), weight: .semibold)).foregroundStyle(reached ? Theme.text : Theme.tertiary)
                .frame(width: 96 * k, alignment: .leading).lineLimit(2)
            FlowLayout(spacing: 5) {
                if entries.isEmpty { chip(lang.t("no entry", "nenhuma entrada"), lit: false, reached: reached) }
                ForEach(entries, id: \.0) { chip($0.0, lit: $0.1 && reached, reached: reached) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: !reached ? "circle" : opened || path.who == .superuser ? "checkmark.circle.fill" : last ? "xmark.circle.fill" : "arrow.down.circle").accessibilityRemoveTraits(.isSelected)
                .font(.system(size: 15 * k)).foregroundStyle(reached ? tint : Theme.tertiary)
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(tint.opacity(here ? 0.14 : 0.04), in: shape)
        .overlay(shape.strokeBorder(here ? tint : Theme.hairline, lineWidth: here ? 1.5 : 1))
        .accessibilityElement(children: .combine)
    }

    private func chip(_ text: String, lit: Bool, reached: Bool) -> some View {
        Text(verbatim: text).font(.system(size: max(11.5 * k, Theme.minimumSize), weight: lit ? .bold : .regular, design: .monospaced))
            .foregroundStyle(lit ? Theme.text : reached ? Theme.secondary : Theme.tertiary)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Theme.pass.opacity(lit ? 0.28 : 0), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(lit ? Theme.pass : Theme.hairline))
    }
}
