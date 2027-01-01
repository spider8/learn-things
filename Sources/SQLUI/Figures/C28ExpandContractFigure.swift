import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Four application servers and a table that changes columns under them.
struct ExpandContractFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var path = SchemaWalk.Path.expandContract
    @State private var rollback = false

    var body: some View {
        let walk = SchemaWalk(path, rollback: rollback), planned = SchemaWalk(path)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Route", "Caminho"), selection: $path, options: [
                    (.expandContract, lang.t("six steps", "seis passos")), (.rename, lang.t("direct RENAME", "RENAME direto")),
                    (.noTrigger, lang.t("without the trigger", "sem o trigger")), (.earlyDrop, lang.t("DROP too early", "DROP cedo demais")),
                ])
                FigurePicker(label: lang.t("The code", "O código"), selection: $rollback, options: [
                    (false, lang.t("the deploy goes on", "o deploy segue")), (true, lang.t("and if it went back one version?", "e se voltasse uma versão?")),
                ])
            }
            FigureSteps(notes: walk.moments.indices.map { note(walk.moments[$0], planned.moments[$0], $0) }, pace: .milliseconds(3000)) { step in
                let moment = walk.moments[step]
                VStack(spacing: 14) {
                    servers(moment)
                    command(moment, walk)
                    table(moment)
                    verdicts(moment)
                }
            }
            // Switching only the "what if" keeps the step: the comparison is what matters.
            .id(path)
        }
    }

    // MARK: The servers

    private func servers(_ moment: SchemaWalk.Moment) -> some View {
        HStack(spacing: 8) {
            ForEach(moment.servers.indices, id: \.self) { i in
                let version = moment.servers[i], reply = moment.replies[i], tint = color(version)
                VStack(spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: "server.rack").font(.system(size: 11 * scale.figureScale)).foregroundStyle(tint).accessibilityHidden(true)
                        Text(verbatim: "v\(version.rawValue)")
                            .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                            .foregroundStyle(tint)
                            .contentTransition(.numericText())
                    }
                    answer(lang.t("writes", "grava"), problem: reply.write)
                    answer(lang.t("reads", "lê"), problem: reply.read ?? (reply.missing.isEmpty ? nil : "NULL"))
                }
                .padding(.vertical, 7)
                .frame(maxWidth: 118 * scale.figureScale)
                .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(reply.works ? tint.opacity(0.5) : Theme.fail, lineWidth: reply.works ? 1 : 1.75))
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func answer(_ verb: String, problem: String?) -> some View {
        HStack(spacing: 3) {
            Text(verb).foregroundStyle(Theme.secondary)
            if let problem {
                Text(verbatim: problem).foregroundStyle(Theme.fail).fontWeight(.bold)
            } else {
                Image(systemName: "checkmark").accessibilityRemoveTraits(.isSelected).foregroundStyle(Theme.pass).accessibilityLabel(lang.t("works", "funciona"))
            }
        }
        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
        .lineLimit(1)
        .minimumScaleFactor(0.85)
    }

    private func color(_ version: SchemaWalk.Version) -> Color {
        switch version {
        case .v1: TokenPalette.identifier
        case .v2: TokenPalette.type
        case .v3: TokenPalette.keyword
        }
    }

    // MARK: The schema

    /// This step's command; with no schema change, says the step is just a deploy.
    private func command(_ moment: SchemaWalk.Moment, _ walk: SchemaWalk) -> some View {
        ZStack {
            ForEach(walk.moments.indices, id: \.self) { sql(walk.moments[$0]).hidden() }
            sql(moment)
        }
        .frame(maxWidth: 560)
    }

    private func sql(_ moment: SchemaWalk.Moment) -> some View {
        Text(verbatim: moment.change.map(short) ?? lang.t("no change to the schema", "nenhuma mudança no esquema"))
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .medium, design: moment.change == nil ? .default : .monospaced))
            .foregroundStyle(moment.change == nil ? Theme.tertiary : Theme.text)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(moment.change == nil ? .clear : Theme.warn.opacity(0.14), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
    }

    private func short(_ change: SchemaWalk.Change) -> String {
        switch change {
        case .add: "ADD COLUMN name text"
        case .trigger: "CREATE TRIGGER users_sync_name"
        case .backfill: lang.t("UPDATE … SET nome = full_name, in batches", "UPDATE … SET nome = full_name, em lotes")
        case .contract: "full_name DROP NOT NULL · name SET NOT NULL · DROP TRIGGER"
        case .drop: "DROP COLUMN full_name"
        case .rename: "RENAME COLUMN full_name TO name"
        }
    }

    // MARK: The table

    private func table(_ moment: SchemaWalk.Moment) -> some View {
        let columns = ["full_name", "name"].filter { moment.schema[$0] != .none }
        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                head("id", "", Theme.text, width: 64)
                ForEach(columns, id: \.self) { column in
                    head(column, moment.schema[column] == .required ? "NOT NULL" : lang.t("may be null", "pode ser nula"), column == "name" ? TokenPalette.keyword : TokenPalette.identifier)
                        .transition(.opacity.combined(with: .scale(scale: 0.8)))
                }
            }
            .padding(.bottom, 6)
            // The three rows have their place reserved: the one that didn't go in leaves it empty.
            ForEach([1, SchemaWalk.written.last, SchemaWalk.written.first], id: \.self) { id in
                let row = moment.rows.first { $0.id == id }
                HStack(spacing: 6) {
                    cell("\(id)", Theme.secondary).frame(width: 64 * scale.figureScale)
                    ForEach(columns, id: \.self) { column in
                        let value = row?[column], empty = row != nil && value == nil
                        let unread = empty && moment.servers.contains { $0.select == column }
                        cell(row == nil ? lang.t("not written", "não gravada") : value.map(words) ?? "NULL", row == nil ? Theme.tertiary : unread ? Theme.fail : empty ? Theme.tertiary : Theme.text, bold: unread)
                    }
                }
                .frame(height: 25 * scale.figureScale)
                .overlay(alignment: .top) { Rectangle().fill(Theme.hairline).frame(height: 1) }
            }
            HStack(spacing: 5) {
                Image(systemName: "arrow.left.arrow.right")
                Text(lang.t("trigger: whatever goes into one goes into the other", "trigger: o que entra numa entra na outra"))
            }
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .medium))
            .foregroundStyle(Theme.warn)
            .padding(.top, 6)
            .opacity(moment.schema.trigger ? 1 : 0)
            .accessibilityHidden(!moment.schema.trigger)
        }
        .frame(maxWidth: 440 * scale.figureScale)
        .accessibilityElement(children: .combine)
    }

    private func words(_ value: String) -> String { value.replacingOccurrences(of: "Escrito pela", with: lang.t("Written by", "Escrito pela")) }

    private func head(_ name: String, _ rule: String, _ tint: Color, width: CGFloat? = nil) -> some View {
        VStack(spacing: 0) {
            Text(verbatim: name).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced)).foregroundStyle(tint)
            Text(verbatim: rule.isEmpty ? " " : rule).font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
        }
        .lineLimit(1)
        .frame(maxWidth: width.map { $0 * scale.figureScale } ?? .infinity)
    }

    private func cell(_ text: String, _ color: Color, bold: Bool = false) -> some View {
        Text(verbatim: text)
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: bold ? .bold : .regular, design: .monospaced))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .frame(maxWidth: .infinity)
    }

    // MARK: The rule

    private func verdicts(_ moment: SchemaWalk.Moment) -> some View {
        FlowLayout(spacing: 8) {
            Text(lang.t("Works with this schema:", "Funciona com este esquema:"))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .padding(.vertical, 4)
            ForEach(SchemaWalk.Version.allCases, id: \.self) { version in
                let works = SchemaWalk.works(version, moment.schema)
                HStack(spacing: 4) {
                    Text(verbatim: "v\(version.rawValue)").fontWeight(.bold)
                    Image(systemName: works ? "checkmark" : "xmark").accessibilityRemoveTraits(.isSelected)
                }
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                .foregroundStyle(works ? Theme.pass : Theme.fail)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background((works ? Theme.pass : Theme.fail).opacity(0.12), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("v\(version.rawValue)")
                .accessibilityValue(works ? lang.t("works", "funciona") : lang.t("doesn't work", "não funciona"))
            }
        }
    }

    // MARK: As notas

    private func note(_ moment: SchemaWalk.Moment, _ planned: SchemaWalk.Moment, _ step: Int) -> String {
        guard rollback else { return forward(planned, step) }
        if planned.servers.allSatisfy({ $0 == .v1 }) {
            return lang.t("The code hasn't changed yet, so there is no version to go back to.", "O código ainda não mudou, e não há versão para a qual voltar.")
        }
        let from = Set(planned.servers).map(\.rawValue).sorted().map { "v\($0)" }.joined(separator: lang.t(" and ", " e "))
        if moment.replies.allSatisfy(\.works) {
            return lang.t("The deploy of \(from) went wrong and was undone. Nothing broke: this schema works with the version before too.",
                          "O deploy da \(from) deu errado e foi desfeito. Nada quebrou: este esquema serve também à versão anterior.")
        }
        return path == .expandContract || path == .earlyDrop
            ? lang.t("With the column gone, **there is no way back**. That's why the DROP comes days later, when nobody would think of going back.",
                     "Com a coluna apagada, **não há volta**. É por isso que o DROP vem dias depois, quando ninguém mais pensaria em voltar.")
            : lang.t("Going back one version breaks as well: this schema works with only one of them.", "Voltar uma versão também quebra: este esquema só serve a uma delas.")
    }

    private func forward(_ moment: SchemaWalk.Moment, _ step: Int) -> String {
        if step == 0 {
            return lang.t("Four servers run v1, which only knows `full_name`. At each step all of them write a row and read the table.",
                          "Quatro servidores rodam a v1, que só conhece `full_name`. Em cada passo todos gravam uma linha e leem a tabela.")
        }
        switch (path, step) {
        case (.expandContract, 1), (.earlyDrop, 1):
            return lang.t("**Step 1.** The new column is born null, and v1 doesn't even notice. v3 couldn't start yet: it doesn't fill `full_name`, which is required.",
                          "**Passo 1.** A coluna nova nasce nula, e a v1 nem percebe. A v3 ainda não poderia entrar: ela não preenche `full_name`, que é obrigatória.")
        case (.expandContract, 2), (.earlyDrop, 2):
            return lang.t("**Step 2.** With the trigger, what v1 writes reaches `name` too. All three versions can already write. The old row is still null.",
                          "**Passo 2.** Com o trigger, o que a v1 grava chega também a `name`. As três versões já podem gravar. A linha antiga continua nula.")
        case (.expandContract, 3), (.earlyDrop, 3):
            return lang.t("**Step 3.** The backfill fills in the old rows. From here on, any version reads and writes: the deploy can begin.",
                          "**Passo 3.** O backfill preenche as linhas antigas. Daqui em diante qualquer versão lê e grava: o deploy pode começar.")
        case (.expandContract, 4):
            return lang.t("**Step 4.** The deploy goes server by server, and for a few minutes v1 and v2 live together. Each one finds its column filled in.",
                          "**Passo 4.** O deploy vai servidor a servidor, e por alguns minutos a v1 e a v2 convivem. Cada uma acha a sua coluna preenchida.")
        case (.expandContract, 5): return lang.t("v2 everywhere. Nobody reads `full_name` anymore, but v2 still writes it.", "A v2 em todos. Ninguém mais lê `full_name`, mas a v2 ainda a grava.")
        case (.expandContract, 6): return lang.t("**Step 5.** Now v3 comes in, which no longer knows the old column. The trigger fills it in on its behalf.", "**Passo 5.** Agora entra a v3, que não conhece mais a coluna antiga. Quem a preenche por ela é o trigger.")
        case (.expandContract, 7): return lang.t("v3 everywhere. No code uses `full_name` anymore.", "A v3 em todos. Nenhum código usa mais `full_name`.")
        case (.expandContract, 8):
            return lang.t("The old column stops being required, the new one becomes so, and the trigger goes away. v1 can no longer come back; v2 still can.",
                          "A coluna antiga deixa de ser obrigatória, a nova passa a ser, e o trigger sai. A v1 já não pode voltar; a v2 ainda pode.")
        case (.expandContract, _):
            return lang.t("**Step 6.** The old column goes. In ten steps, no server received an error.", "**Passo 6.** A coluna antiga sai. Em dez passos, nenhum servidor recebeu um erro.")
        case (.rename, 1):
            return lang.t("The deploy started before the RENAME. The new servers look for `name`, which doesn't exist: `42703`.", "O deploy começou antes do RENAME. Os servidores novos procuram `name`, que não existe: `42703`.")
        case (.rename, 2):
            return lang.t("The RENAME takes milliseconds and fixes the new ones. In the same instant it breaks the old ones. No order works for both.",
                          "O RENAME leva milissegundos e conserta os novos. No mesmo instante, quebra os antigos. Não há ordem que sirva aos dois.")
        case (.rename, _):
            return lang.t("Everything works again when the last old server leaves. Until then, half of the requests failed.", "Tudo volta a funcionar quando o último servidor antigo sai. Até lá, metade dos pedidos falhou.")
        case (.noTrigger, 1): return lang.t("The new column is born null, as in the right route.", "A coluna nova nasce nula, como no caminho certo.")
        case (.noTrigger, 2):
            return lang.t("The backfill fills in what existed. But v1 keeps writing, and only to `full_name`: its next row is already null in `name`.",
                          "O backfill preenche o que existia. Mas a v1 continua gravando, e só em `full_name`: a próxima linha dela já fica nula em `name`.")
        case (.noTrigger, 3):
            return lang.t("v2 reads `name` and finds null in the row v1 has just written. No error appears in the log: the user simply loses their name.",
                          "A v2 lê `name` e acha nulo na linha que a v1 acabou de gravar. Nenhum erro aparece no log: o usuário simplesmente fica sem nome.")
        case (.noTrigger, _):
            return lang.t("With v1 gone, the rows are right again. The ones written during the deploy and never touched again stay null, until someone notices.",
                          "Sem a v1, as linhas voltam a sair certas. As que ela gravou durante o deploy e ninguém tocou de novo continuam nulas, até alguém perceber.")
        case (.earlyDrop, 4): return lang.t("v2 everywhere, reading `name`. The old column looks useless.", "A v2 em todos, lendo `name`. A coluna antiga parece não servir para nada.")
        case (.earlyDrop, 5):
            return lang.t("It wasn't: v2 still writes to it. Reads keep working, and every write fails with `42703`.", "Servia: a v2 ainda grava nela. As leituras continuam, e toda gravação falha com `42703`.")
        case (.earlyDrop, _):
            return lang.t("Only v3 works now, and it had to be deployed in a hurry. The version before is no longer a refuge.", "Só a v3 funciona agora, e o deploy dela teve de sair às pressas. A versão anterior já não é refúgio.")
        }
    }
}
