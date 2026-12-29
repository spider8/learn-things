import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Os 30 documentos de três tenants, e quais deles uma consulta vê com cada conjunto de policies.
struct RowSecurityFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var rules = RowSecurity()
    @State private var command: RowSecurity.Command?

    var body: some View {
        VStack(spacing: 14) {
            controls
            HStack(alignment: .top, spacing: 10) {
                ForEach(1...3, id: \.self) { tenant in column(tenant) }
            }
            .frame(maxWidth: 620 * scale.figureScale)
            condition
            FigureNote(note, reserving: reserved, lines: .center)
                .frame(maxWidth: 560 * scale.figureScale)
        }
        .animation(.snappy(duration: 0.3), value: rules)
        .animation(.snappy(duration: 0.3), value: command)
    }

    // MARK: O que o aluno liga

    private var controls: some View {
        VStack(spacing: 8) {
            FigurePicker(label: lang.t("Who asks", "Quem pergunta"), selection: $rules.role, options: [
                (.app, lang.t("the application", "a aplicação")), (.owner, lang.t("the table's owner", "o dono da tabela")), (.superuser, lang.t("superuser", "superusuário")),
            ])
            FigurePicker(label: "app.tenant_id", selection: $rules.tenant, options: [
                (nil, lang.t("no tenant", "sem tenant")), (1, "tenant 1"), (2, "tenant 2"), (3, "tenant 3"),
            ])
            FlowLayout(spacing: 6) {
                FlagChip(name: "ENABLE", isOn: $rules.enabled, tint: TokenPalette.keyword)
                FlagChip(name: "FORCE", isOn: $rules.forced, tint: TokenPalette.keyword)
                FlagChip(name: "app.perfil = 'admin'", isOn: $rules.admin, tint: TokenPalette.keyword)
            }
            FlowLayout(spacing: 6) {
                FlagChip(name: "por_tenant", isOn: $rules.byTenant, tint: Self.mine)
                FlagChip(name: "modelos_publicos", isOn: $rules.publicModels, tint: Self.shared)
                FlagChip(name: "sem_confidencial", isOn: $rules.noConfidential, tint: Self.cut)
            }
            FigurePicker(label: lang.t("Command", "Comando"), selection: $command, options: [
                (nil, "SELECT"), (.insertMine, lang.t("INSERT into tenant 2", "INSERT no tenant 2")), (.insertNeighbour, lang.t("INSERT into tenant 3", "INSERT no tenant 3")),
                (.updateNeighbour, lang.t("UPDATE document 5", "UPDATE no documento 5")), (.updateConfidential, lang.t("UPDATE document 4", "UPDATE no documento 4")),
                (.moveAway, lang.t("move document 7 to tenant 3", "mudar o documento 7 para o tenant 3")),
            ])
        }
    }

    private static let mine = TokenPalette.identifier, shared = TokenPalette.type, cut = Theme.warn

    // MARK: As linhas

    private func column(_ tenant: Int) -> some View {
        let all = RowSecurity.documents.filter { $0.tenant == tenant }, seen = all.count { rules.sight($0).visible }
        return VStack(spacing: 5) {
            VStack(spacing: 0) {
                Text(verbatim: "tenant \(tenant)").font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                    .foregroundStyle(rules.tenant == tenant ? Self.mine : Theme.text)
                Text(lang.t("sees \(seen) of 10", "vê \(seen) de 10")).font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(seen == 0 ? Theme.tertiary : Theme.secondary)
                    .monospacedDigit().contentTransition(.numericText())
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 2), spacing: 4) {
                ForEach(all) { document in tile(document) }
            }
            landing(tenant)
        }
        .frame(maxWidth: .infinity)
    }

    private func tile(_ document: RowSecurity.Document) -> some View {
        let sight = rules.sight(document), tint = tint(sight), target = command?.target == document.id
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        return HStack(spacing: 2) {
            Text(verbatim: "\(document.id)")
            // O cadeado marca a coluna `confidencial`, esteja a linha à vista ou não.
            if document.confidential { Image(systemName: "lock.fill").font(.system(size: 10 * scale.figureScale)).accessibilityLabel(lang.t("confidential", "confidencial")) }
        }
        .font(.system(size: max(11.5 * scale.figureScale, Theme.minimumSize), weight: sight.visible ? .semibold : .regular, design: .monospaced))
        .foregroundStyle(sight.visible ? Theme.text : sight == .cut ? Self.cut : Theme.tertiary)
        .frame(maxWidth: .infinity)
        .frame(height: 22 * scale.figureScale)
        .background(tint.opacity(sight.visible ? 0.26 : 0), in: shape)
        .overlay(shape.strokeBorder(target ? TokenPalette.keyword : tint.opacity(sight == .hidden ? 0.45 : 0.8),
                                    style: StrokeStyle(lineWidth: target ? 2 : 1, dash: sight.visible || target ? [] : [3, 2.5])))
        .accessibilityElement(children: .combine)
        .accessibilityValue(sight.visible ? lang.t("visible", "visível") : lang.t("hidden", "escondido"))
    }

    private func tint(_ sight: RowSecurity.Sight) -> Color {
        switch sight {
        case .open: Theme.secondary
        case .tenant: Self.mine
        case .publicModel: Self.shared
        case .cut: Self.cut
        case .hidden: Theme.tertiary
        }
    }

    /// Onde a linha gravada pousaria.
    private func landing(_ tenant: Int) -> some View {
        let here = command.map { $0.landing == tenant } ?? false, outcome = command.map(rules.outcome) ?? .done
        let (text, color): (String, Color) = switch outcome {
        case .done: (lang.t("written", "gravou"), Theme.pass)
        case .noRows: ("UPDATE 0", Theme.warn)
        case .refused: ("42501", Theme.fail)
        }
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        return Text(verbatim: here ? text : " ")
            .font(.system(size: max(11.5 * scale.figureScale, Theme.minimumSize), weight: .bold, design: .monospaced))
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
            .frame(height: 22 * scale.figureScale)
            .background(color.opacity(here ? 0.14 : 0), in: shape)
            .overlay(shape.strokeBorder(color.opacity(here ? 0.8 : 0)))
            .accessibilityHidden(!here)
    }

    // MARK: A condição

    private struct Piece { let text: String, source: String, tint: Color }

    /// O que o PostgreSQL junta ao comando, com a policy de onde veio cada pedaço.
    private var pieces: [Piece] {
        if rules.bypassed { return [Piece(text: lang.t("(nothing added)", "(nada a mais)"), source: "", tint: Theme.secondary)] }
        let tenant = "tenant_id = \(rules.tenant.map(String.init) ?? "NULL")"
        let secret = Piece(text: "  AND (NOT confidencial OR \(rules.admin ? "true" : "false"))", source: "sem_confidencial", tint: Self.cut)
        if let command {
            let nobody = lang.t("no policy for writing", "nenhuma policy para gravar")
            let check = rules.byTenant ? Piece(text: "CHECK \(tenant)", source: "por_tenant", tint: Self.mine) : Piece(text: "CHECK false", source: nobody, tint: Theme.fail)
            if command.target == nil { return [check] }
            if !rules.byTenant { return [Piece(text: "WHERE false", source: nobody, tint: Theme.fail)] }
            return [Piece(text: "WHERE \(tenant)", source: "por_tenant", tint: Self.mine)] + (rules.noConfidential ? [secret] : []) + [check]
        }
        var pieces: [Piece] = []
        let both = rules.byTenant && rules.publicModels
        if rules.byTenant { pieces.append(Piece(text: "WHERE \(both ? "(" : "")\(tenant)", source: "por_tenant", tint: Self.mine)) }
        if rules.publicModels { pieces.append(Piece(text: "\(both ? "   OR " : "WHERE ")titulo LIKE 'documento 1%'\(both ? ")" : "")", source: "modelos_publicos", tint: Self.shared)) }
        if pieces.isEmpty { return [Piece(text: "WHERE false", source: lang.t("no permissive policy", "nenhuma permissiva"), tint: Theme.fail)] }
        return pieces + (rules.noConfidential ? [secret] : [])
    }

    private var statement: String {
        guard let command else { return "SELECT * FROM documentos" }
        if command == .moveAway { return "UPDATE … SET tenant_id = 3 WHERE id = 7" }
        return command.target.map { "UPDATE documentos SET … WHERE id = \($0)" } ?? "INSERT INTO documentos … VALUES (\(command.landing), …)"
    }

    private var condition: some View {
        ViewThatFits(in: .horizontal) {
            lines(sources: true)
            lines(sources: false)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
        .padding(10)
        .frame(maxWidth: 520 * scale.figureScale)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline))
        .accessibilityElement(children: .combine)
    }

    private func lines(sources: Bool) -> some View {
        let pieces = pieces
        return VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: statement).foregroundStyle(Theme.text)
            ForEach(0..<3, id: \.self) { i in
                let piece = pieces.indices.contains(i) ? pieces[i] : nil
                HStack(spacing: 14) {
                    Text(verbatim: piece?.text ?? " ").foregroundStyle(piece?.tint ?? .clear).fontWeight(.semibold).fixedSize()
                    Spacer(minLength: 0)
                    if sources { Text(verbatim: piece?.source ?? "").foregroundStyle(Theme.secondary).fixedSize() }
                }
            }
        }
        .lineLimit(1)
    }

    // MARK: A nota

    private var note: String {
        guard let command else { return reading }
        switch rules.outcome(command) {
        case .done where rules.bypassed: return Self.outside(lang)
        case .done: return Self.accepted(lang)
        case .noRows: return command == .updateConfidential && rules.byTenant && rules.tenant == 2 ? Self.unreadable(lang) : Self.missed(lang)
        case .refused: return Self.refused(lang)
        }
    }

    private var reading: String {
        if !rules.enabled { return lang.t("Without `ENABLE`, the policies are only written down. Whoever may read the table reads all of it.", "Sem `ENABLE`, as policies só estão anotadas. Quem pode ler a tabela lê tudo.") }
        if rules.role == .superuser { return lang.t("The superuser is never filtered, with `FORCE` or without. Neither is a role with `BYPASSRLS`.", "O superusuário nunca é filtrado, com `FORCE` ou sem. Uma role com `BYPASSRLS` também não.") }
        if rules.bypassed { return lang.t("The owner **walks around the policies** until the table has `FORCE`. That's why the application shouldn't own its tables.", "O dono **passa por fora das policies** até a tabela ter `FORCE`. É por isso que a aplicação não deve ser dona das tabelas.") }
        if !rules.byTenant, !rules.publicModels { return lang.t("RLS on and no permissive policy: **everything is denied**. The answer is zero rows, not an error.", "RLS ligada e nenhuma policy permissiva: **nega tudo**. A resposta são zero linhas, e não um erro.") }
        if rules.byTenant, rules.tenant == nil, !rules.publicModels { return lang.t("The application forgot to say who the tenant is. Comparing with `NULL` accepts nobody, and that's the safe side to fail on.", "A aplicação esqueceu de dizer quem é o tenant. A comparação com `NULL` não aceita ninguém, e esse é o lado seguro de errar.") }
        if rules.noConfidential, !rules.admin { return lang.t("The restrictive policy **cuts** what the others let through: the locked ones disappear, even your own.", "A restritiva **corta** o que as outras deixaram passar: os que têm cadeado somem, até os do próprio tenant.") }
        if rules.noConfidential { return lang.t("The restrictive policy is still there, and lets the administrator through. It adds no row: it only stops cutting.", "A restritiva continua lá, e deixa o administrador passar. Ela não acrescenta linha nenhuma: só para de cortar.") }
        if rules.byTenant, rules.publicModels { return lang.t("Two permissive policies **add up**, joined by `OR`: your tenant's documents and the public ones of the others.", "Duas permissivas **somam**, ligadas por `OR`: os documentos do seu tenant e os públicos dos outros.") }
        if rules.publicModels { return lang.t("Only the public ones, from any tenant: the title starts with \"documento 1\".", "Só os públicos, de qualquer tenant: o título começa por \"documento 1\".") }
        return lang.t("The application asked for everything, and got only its tenant's documents. The filter it forgot came from the database.", "A aplicação pediu tudo e recebeu só os documentos do seu tenant. O filtro que ela esqueceu veio do banco.")
    }

    private static func outside(_ lang: AppLanguage) -> String {
        lang.t("Whoever walks around the policies also writes wherever they like. No condition is checked.", "Quem passa por fora das policies também grava onde quiser. Nenhuma condição é conferida.")
    }
    private static func accepted(_ lang: AppLanguage) -> String {
        lang.t("The new row belongs to the tenant of the session, and passes the check. `por_tenant` has no `WITH CHECK`, so its `USING` serves for both.",
               "A linha nova é do tenant da sessão, e passa na conferência. `por_tenant` não tem `WITH CHECK`, e o `USING` dela serve para os dois.")
    }
    private static func missed(_ lang: AppLanguage) -> String {
        lang.t("The `USING` hides the row from the `UPDATE`, which finds nothing to change: **zero rows, no error**. The application has to look at the count.",
               "O `USING` esconde a linha do `UPDATE`, que não acha o que mudar: **zero linhas, sem erro**. Quem tem de olhar a contagem é a aplicação.")
    }
    private static func unreadable(_ lang: AppLanguage) -> String {
        lang.t("The document is from tenant 2, but it is confidential. To look for it by `id`, the `UPDATE` has to read it, and the reading policy cuts it: **zero rows**.",
               "O documento é do tenant 2, mas é confidencial. Para procurá-lo pelo `id`, o `UPDATE` tem de ler a linha, e a policy de leitura a corta: **zero linhas**.")
    }
    private static func refused(_ lang: AppLanguage) -> String {
        lang.t("The row that would be left doesn't pass the check, and the whole command fails: `42501`. Here there **is** an error, because the row is new and not hidden.",
               "A linha que ficaria não passa na conferência, e o comando inteiro falha: `42501`. Aqui **há** erro, porque a linha é nova, e não escondida.")
    }

    private var reserved: [String] { [Self.accepted(lang), Self.missed(lang), Self.unreadable(lang), Self.refused(lang)] }
}
