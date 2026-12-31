import AppKit
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// Uma tabela de resultado: cabeçalho, linhas em monoespaçada, NULL em cinza e números à direita.
/// Fica na largura dos dados; quando ela não cabe, os textos longos quebram, e só rola de lado
/// quando nem as maiores palavras cabem.
struct ResultGrid: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    let result: PGResult
    /// Total de linhas antes do corte para exibição (o executor guarda até 500).
    var total: Int?
    /// Quantas linhas mostrar antes de "mais N linhas".
    var maxRows = 200
    /// Cor de fundo por linha, para apontar diferenças contra o esperado.
    var rowTint: [Int: Color] = [:]
    /// Sem ela, a tabela rola quando passa de boa parte da altura da tela. Na escala 1: com o
    /// texto maior, o teto cresce junto e mostra as mesmas linhas.
    var maxHeight: CGFloat?
    @State private var available: CGFloat = 0

    var body: some View {
        if result.fields.isEmpty {
            Text(result.command.isEmpty ? lang.t("No result", "Sem resultado") : result.command)
                .font(Theme.scaled(12, scale: scale, design: .monospaced))
                .foregroundStyle(Theme.secondary)
        } else {
            let columns = GridColumns(result, maxRows: maxRows, scale: scale)
            let space = available > 0 ? available : pane.width(upTo: Theme.wideMaxWidth * scale, margins: 132)
            let widths = columns.widths(in: space)
            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: 0) {
                    // A largura ideal é a dos dados: é ela que um `wideBlock` usa para crescer.
                    Color.clear.frame(idealWidth: columns.natural, maxWidth: .infinity, minHeight: 0, maxHeight: 0)
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { available = $0 }
                    if widths.reduce(0, +) > space + 1 {
                        ScrollView(.horizontal) { table(columns, widths) }
                            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                            .horizontalScrollCue()
                    } else {
                        table(columns, widths)
                    }
                }
                // Na primeira medida `space` é um palpite: sem o mínimo zero, uma tabela mais larga
                // que o cartão o alargava, e a medida seguinte confirmava o erro.
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                if hidden > 0 {
                    Text(lang.t(
                        "\(Numbers.integer(hidden, language: lang)) more row\(hidden == 1 ? "" : "s") not shown",
                        "mais \(Numbers.integer(hidden, language: lang)) linha\(hidden == 1 ? "" : "s") não mostrada\(hidden == 1 ? "" : "s")"
                    ))
                        .font(Theme.scaled(11, scale: scale))
                        .foregroundStyle(Theme.secondary)
                }
            }
        }
    }

    /// A largura em que nenhuma linha quebra, para quem decide como dispor duas tabelas.
    static func naturalWidth(_ result: PGResult, maxRows: Int, scale: CGFloat) -> CGFloat {
        GridColumns(result, maxRows: maxRows, scale: scale).natural
    }

    private func table(_ columns: GridColumns, _ widths: [CGFloat]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(widths.indices, id: \.self) { i in
                    Text(result.fields[i].name)
                        .font(Theme.scaled(11, scale: scale, weight: .semibold))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, GridColumns.inset)
                        .padding(.vertical, 5)
                        .frame(width: widths[i], alignment: alignment(i))
                }
            }
            Theme.hairline.frame(height: 1)
            // Só as linhas rolam: o cabeçalho fica à vista.
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(result.rows.prefix(maxRows).enumerated()), id: \.offset) { r, row in
                        HStack(alignment: .top, spacing: 0) {
                            ForEach(widths.indices, id: \.self) { i in
                                cell(i < row.count ? row[i] : nil, wraps: widths[i] < columns.naturals[i])
                                    .padding(.horizontal, GridColumns.inset)
                                    .padding(.vertical, 3)
                                    .frame(width: widths[i], alignment: alignment(i))
                            }
                        }
                        .background(rowTint[r] ?? (r.isMultiple(of: 2) ? Color.clear : Theme.stripe))
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: maxHeight.map { $0 * scale } ?? pane.height(0.6, atLeast: 300 * scale))
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: widths.reduce(0, +))
        .textSelection(.enabled)
    }

    private var hidden: Int {
        max(0, (total ?? result.rows.count) - min(result.rows.count, maxRows))
    }

    private func alignment(_ column: Int) -> Alignment {
        GridColumns.isNumeric(result.fields[column]) ? .topTrailing : .topLeading
    }

    @ViewBuilder private func cell(_ value: String?, wraps: Bool) -> some View {
        if let value {
            let shown = GridColumns.shown(value, rows: result.rows.count)
            // Numa linha de plano que quebra, o recuo vira margem: a continuação fica sob o nó.
            let indent = wraps && !shown.contains("\n") ? shown.prefix { $0 == " " }.count : 0
            Text(indent > 0 ? String(shown.dropFirst(indent)) : shown)
                .font(Theme.scaled(GridColumns.size, scale: scale, design: .monospaced))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, CGFloat(min(indent, 24)) * GridColumns.advance(scale))
        } else {
            Text("NULL")
                .font(Theme.scaled(11, scale: scale, design: .monospaced))
                .italic()
                .foregroundStyle(Theme.secondary)
        }
    }
}

/// As larguras das colunas de um resultado. Na monoespaçada elas saem da contagem de caracteres,
/// sem medir célula por célula.
private struct GridColumns {
    static let size: CGFloat = 12
    static let inset: CGFloat = 10
    /// Uma palavra maior que isto (um hash, um JSON sem espaços) pode quebrar no meio.
    private static let longestWord = 40
    private static let numericTypes: Set<UInt32> = [20, 21, 23, 26, 700, 701, 790, 1700]

    /// A largura de cada coluna numa linha só, e a da maior palavra dela.
    let naturals: [CGFloat]
    private let minimums: [CGFloat]
    var natural: CGFloat { naturals.reduce(0, +) }

    init(_ result: PGResult, maxRows: Int, scale: CGFloat) {
        let advance = Self.advance(scale)
        let header = NSFont.systemFont(ofSize: max(11 * min(scale, 1.6), Theme.minimumSize), weight: .semibold)
        let rows = result.rows.prefix(maxRows)
        var naturals: [CGFloat] = [], minimums: [CGFloat] = []
        for (i, field) in result.fields.enumerated() {
            var line = 4, word = 4
            for case let value? in rows.lazy.map({ i < $0.count ? $0[i] : nil }) {
                let shown = Self.shown(value, rows: result.rows.count)
                for part in shown.split(separator: "\n") {
                    line = max(line, Self.cells(part))
                    for w in part.split(separator: " ") { word = max(word, Self.cells(w)) }
                }
            }
            let name = FlexColumns.longestWord(field.name, font: header)
            let padding = 2 * Self.inset + 1
            naturals.append(max((CGFloat(line) * advance).rounded(.up), name) + padding)
            minimums.append(max((CGFloat(min(word, Self.longestWord)) * advance).rounded(.up), name) + padding)
        }
        self.naturals = naturals
        self.minimums = minimums
    }

    func widths(in space: CGFloat) -> [CGFloat] {
        FlexColumns.widths(minimums: minimums, naturals: naturals, available: min(space, natural))
    }

    static func isNumeric(_ field: PGField) -> Bool { numericTypes.contains(field.type) }

    static func advance(_ scale: CGFloat) -> CGFloat {
        let font = NSFont.monospacedSystemFont(ofSize: max(size * min(scale, 1.6), Theme.minimumSize), weight: .regular)
        return ("0" as NSString).size(withAttributes: [.font: font]).width
    }

    /// Um valor enorme não trava a tabela. Com poucas linhas (uma definição de view, um JSON) há
    /// lugar para bem mais dele.
    static func shown(_ value: String, rows: Int) -> String {
        let limit = rows <= 20 ? 2000 : 300
        return value.count > limit ? String(value.prefix(limit)) + "…" : value
    }

    /// Quantos caracteres de largura: um ideograma ou emoji ocupa dois.
    private static func cells(_ text: Substring) -> Int {
        text.utf8.count == text.count ? text.count : text.reduce(0) { $0 + ($1.unicodeScalars.first!.value >= 0x2E80 ? 2 : 1) }
    }
}

/// A saída de um script: um bloco por comando com resultado, o erro com a posição, avisos e a
/// faixa de números (linhas, comando, tempo).
struct RunOutputView: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let run: ScriptRun
    /// Código do erro que o exemplo quer provocar: aparece como esperado, não como falha.
    var expectError: String?
    /// Todo erro do exemplo é proposital: ele continua depois de cada um, para mostrar vários.
    var expectsErrors = false
    /// O que o corretor rodou depois do script do aluno: é dele o último resultado.
    var tail: GuideVerdict.Tail?
    /// Os dados são os do caso extra que recusou a resposta, não os da loja.
    var inCase = false
    var caseChangesRows = false
    var inExercise = false
    /// O veredito logo acima já conta o erro.
    var errorShown = false
    var maxHeight: CGFloat?

    var body: some View {
        if run.statements.isEmpty, run.internalError == nil {
            Text(lang.t("There is no SQL to run: the text is empty or has only comments.",
                        "Não há SQL para executar: o texto está vazio ou só tem comentários."))
                .font(Theme.scaled(12, scale: scale))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .asksNoWidth()
        } else {
            blocks
        }
    }

    private var blocks: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let failure = run.internalError {
                ErrorBox(title: lang.t("Failed to prepare scenario", "Falha ao preparar o cenário"), message: failure)
                    .asksNoWidth()
            }
            // Os avisos (NOTICE) vêm antes dos resultados, como no psql; o texto do guia conta com isso.
            if !run.notices.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(run.notices.enumerated()), id: \.offset) { _, n in
                        Text(n.trimmingCharacters(in: .whitespacesAndNewlines))
                            .font(.system(size: 12 * scale, design: .monospaced))
                            .foregroundStyle(Theme.warn)
                            .textSelection(.enabled)
                    }
                }
                .asksNoWidth()
            }
            if inCase {
                Text(caseChangesRows
                     ? lang.t("This output comes from the test case, which changes the store's data.", "Esta saída é do caso de teste, que muda os dados da loja.")
                     : lang.t("This output comes from the test case.", "Esta saída é do caso de teste."))
                    .font(Theme.scaled(12, scale: scale))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .asksNoWidth()
            }
            ForEach(shown) { st in
                if let e = st.error {
                    ErrorBox(error: e, expected: expectsErrors || (expectError != nil && e.code == expectError), inExercise: inExercise, statement: st)
                        .asksNoWidth()
                } else if let r = st.result, r.hasRows {
                    VStack(alignment: .leading, spacing: 6) {
                        LabelText(label(for: st))
                        ResultGrid(result: r, total: st.total, maxHeight: maxHeight)
                    }
                    .well()
                }
            }
            RunStats(run: run)
                .asksNoWidth()
            if run.leftOpen {
                note(run.error == nil
                     ? lang.t("The script opened a transaction and never ran COMMIT, so what it changed was rolled back at the end. To keep it, end with COMMIT.",
                              "O script abriu uma transação e não fez COMMIT: o que ela mudou foi desfeito ao final. Para gravar, termine com COMMIT.")
                     : lang.t("The error stopped the script before the COMMIT, so what the open transaction had changed was rolled back.",
                              "O erro parou o script antes do COMMIT: o que a transação aberta tinha mudado foi desfeito."),
                     symbol: "arrow.uturn.backward")
            }
            if let modes = run.unmetModes.first {
                note(lang.t("Part of the script should have run at \(modes), and here it did not: the whole script runs inside one transaction that the app rolls back, and its isolation level can't change after the first write.",
                            "Uma parte do script devia rodar em \(modes), e aqui não rodou: ele roda inteiro numa transação que o app desfaz, e o nível dela não muda depois da primeira gravação."),
                     symbol: "exclamationmark.triangle")
            }
            if !run.inCopy, let gap = run.commitGaps.first {
                note(lang.t("The COMMIT here is simulated, inside one transaction that the app rolls back: \(gap.text(.en))",
                            "O COMMIT aqui é imitado, dentro de uma transação que o app desfaz: \(gap.text(.pt))"),
                     symbol: "exclamationmark.triangle")
            }
            if !run.inCopy { ServerChangeNote(kinds: run.serverChanges) }
            if run.wroteFile {
                note(lang.t("COPY … TO wrote outside the database. PostgreSQL doesn't undo that: the file stays on your Mac.",
                            "O COPY … TO gravou fora do banco. Isso o PostgreSQL não desfaz: o arquivo fica no seu Mac."),
                     symbol: "externaldrive")
            }
            if run.inCopy {
                Text(lang.t("It ran as you wrote it, on a fresh copy of the store database that has already been discarded: the original did not change.",
                            "Rodou como você escreveu, numa cópia nova do banco store, que já foi descartada: o original não mudou."))
                    .font(Theme.scaled(12, scale: scale))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .asksNoWidth()
            }
        }
    }

    private func note(_ text: String, symbol: String) -> some View { RunNote(text: text, symbol: symbol) }

    /// Com muitos comandos sem linhas (INSERTs de preparo), só os que devolveram colunas ou falharam.
    /// O plano em JSON que a correção leu já está desenhado no veredito.
    private var shown: [StatementRun] {
        let all = run.statements.filter { $0.result?.hasRows == true || ($0.error != nil && !errorShown) }
        return tail == .plan && run.error == nil ? all.dropLast() : all
    }

    /// O número conta só os resultados à vista: antes do primeiro pode haver um SET e um PREPARE, sem linhas.
    private func label(for st: StatementRun) -> String {
        let number = shown.count { $0.error == nil && $0.id <= st.id }
        let verifies = tail == .verification && run.error == nil && st.id == shown.last?.id
        let n = verifies ? lang.t("Verification query", "Consulta de verificação")
            : shown.count { $0.error == nil } > 1 ? lang.t("Result \(number)", "Resultado \(number)") : lang.t("Result", "Resultado")
        let count = Numbers.integer(st.total, language: lang)
        return st.total == 1 ? lang.t("\(n) · 1 row", "\(n) · 1 linha") : lang.t("\(n) · \(count) rows", "\(n) · \(count) linhas")
    }
}

/// O que o aluno precisa saber de uma execução e o resultado dela não diz.
private struct RunNote: View {
    @Environment(\.textScale) private var scale
    let text: String
    let symbol: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(Theme.warn).accessibilityHidden(true)
            Text(text).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
        }
        .font(Theme.scaled(12, scale: scale))
        .asksNoWidth()
    }
}

/// O que um script do Editor, ou um comando do modo livre da Concorrência, mudou no servidor inteiro. Vazio se nada.
struct ServerChangeNote: View {
    @Environment(\.appLanguage) private var lang
    let kinds: Set<ServerState.Kind>

    var body: some View {
        if let changes = ServerState.Kind.list(kinds, lang) {
            RunNote(text: lang.t("This script also changed the server, outside the store database (\(changes)). The change applies to every new connection, including the guide's examples, until you use Reset the store Database, in the Database menu.",
                                 "Este script também mudou o servidor, fora do banco store (\(changes)). A mudança vale para toda conexão nova, inclusive a dos exemplos do guia, até você usar Restaurar o banco store, no menu do banco."),
                    symbol: "externaldrive")
        }
    }
}

private extension CommitGap {
    func text(_ lang: AppLanguage) -> String {
        switch self {
        case .identity: lang.t("the transactions after it keep the same number and the same time.", "as transações seguintes ficam com o mesmo número e a mesma hora.")
        case .temporaryTable: lang.t("a temporary table with ON COMMIT stays as it was.", "a tabela temporária com ON COMMIT continua como estava.")
        case .cursor: lang.t("the cursor stays open.", "o cursor continua aberto.")
        case .locks: lang.t("the locks the transaction took are still held.", "os locks que a transação pegou continuam presos.")
        case .localSetting: lang.t("what set_config(…, true) changed is still in effect.", "o que o set_config(…, true) mudou continua valendo.")
        case .status: lang.t("the server still sees the transaction as in progress.", "o servidor ainda vê a transação em andamento.")
        }
    }
}

private extension ServerState.Kind {
    static func list(_ kinds: Set<Self>, _ lang: AppLanguage) -> String? {
        guard !kinds.isEmpty else { return nil }
        return allCases.filter(kinds.contains).map { kind in
            switch kind {
            case .role: lang.t("roles", "papéis")
            case .setting: lang.t("parameters", "parâmetros")
            case .privilege: lang.t("privileges", "privilégios")
            case .database: lang.t("databases", "bancos")
            case .tablespace: "tablespaces"
            case .slot: lang.t("replication slots", "slots de replicação")
            }
        }.joined(separator: ", ")
    }
}

/// Ao lado do indicador, enquanto outra consulta usa a conexão da loja.
struct WaitingTurn: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        Text(lang.t("waiting for another query", "aguardando outra consulta"))
            .font(Theme.scaled(12, scale: scale))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .help(lang.t("The store database runs one query at a time, and another one is running.",
                         "O banco store roda uma consulta de cada vez, e outra está rodando."))
    }
}

/// A faixa de baixo: comandos sem linhas ("UPDATE 1"), modo da transação e tempo total.
struct RunStats: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let run: ScriptRun

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            let tags = run.statements.filter { $0.result?.hasRows != true && $0.error == nil }.map(\.command).filter { !$0.isEmpty }
            if !tags.isEmpty {
                stat(lang.t("Commands", "Comandos"), tags.count > 4 ? "\(tags.prefix(3).joined(separator: " · ")) · +\(tags.count - 3)" : tags.joined(separator: " · "))
            }
            stat(lang.t("Transaction", "Transação"), modeText)
            stat(lang.t("Time", "Tempo"), Numbers.ms(run.ms, language: lang))
        }
    }

    private var modeText: String {
        switch run.mode {
        case .rollback: run.undidCommit ? lang.t("rolled back at end, COMMIT included", "desfeita ao final, com COMMIT e tudo") : lang.t("rolled back at end", "desfeita ao final")
        case .commit: run.error == nil ? lang.t("committed (COMMIT)", "gravada (COMMIT)") : lang.t("rolled back on error", "desfeita pelo erro")
        case .raw: run.inCopy ? lang.t("controlled by script, on a copy", "controlada pelo script, numa cópia") : lang.t("controlled by script", "controlada pelo script")
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            LabelText(title)
            Text(value).font(.system(size: 12 * scale, design: .monospaced)).foregroundStyle(Theme.text).lineLimit(1)
        }
    }
}

/// Erro do PostgreSQL: código SQLSTATE, mensagem, detalhe e dica.
struct ErrorBox: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    var title: String?
    var code: String?
    let message: String
    var detail: String?
    var hint: String?
    var expected = false
    var inExercise = false
    var timedOut = false
    var interrupted = false
    var statement: String?

    init(title: String, message: String) {
        self.title = title
        self.message = message
    }

    init(error: PGError, expected: Bool = false, inExercise: Bool = false, statement: StatementRun? = nil) {
        interrupted = error.interrupted && !expected
        code = interrupted ? nil : error.code
        message = error.message
        detail = error.detail
        hint = error.hint
        self.expected = expected
        self.inExercise = inExercise
        timedOut = error.timedOut && !expected
        self.statement = statement?.words
    }

    var body: some View {
        let color = interrupted ? Theme.secondary : expected ? Theme.warn : Theme.fail
        let symbol = interrupted ? "stop.circle" : expected ? "checkmark.circle" : "xmark.octagon.fill"
        let title = title ?? (interrupted ? lang.t("Query stopped", "Consulta interrompida")
                              : expected ? lang.t("Expected error", "Erro esperado") : lang.t("Error", "Erro"))
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
                Text(title).font(Theme.scaled(12, scale: scale, weight: .semibold)).foregroundStyle(color)
                if let code { Text(code).font(Theme.scaled(11, scale: scale, design: .monospaced)).foregroundStyle(Theme.secondary) }
                if let statement { Text(lang.t("in \(statement)", "em \(statement)")).font(Theme.scaled(11, scale: scale)).foregroundStyle(Theme.secondary).lineLimit(1) }
            }
            Text(message).font(Theme.scaled(12, scale: scale, design: .monospaced)).foregroundStyle(Theme.text)
            if timedOut {
                Text(lang.t("It ran past the time limit and was stopped. Look for a join without its condition, which pairs every row with every other, or a recursive query that never ends.",
                            "Passou do tempo limite e foi interrompido. Procure um join sem a condição, que combina cada linha com todas as outras, ou uma consulta recursiva que não termina."))
                    .font(Theme.scaled(12, scale: scale)).foregroundStyle(Theme.secondary)
            }
            if let detail { Text(detail).font(Theme.scaled(12, scale: scale)).foregroundStyle(Theme.secondary) }
            if let hint { Text(lang.t("Hint: ", "Dica: ") + hint).font(Theme.scaled(12, scale: scale)).foregroundStyle(Theme.secondary) }
            if expected {
                Text(inExercise
                     ? lang.t("This is the error the exercise asks for.", "É este o erro que o exercício pede.")
                     : lang.t("This example exists to demonstrate this exact failure.", "Este exemplo existe para mostrar exatamente esta falha.")).font(Theme.scaled(12, scale: scale)).foregroundStyle(Theme.secondary)
            }
        }
        .textSelection(.enabled)
        // Sem isto a mensagem comprida sai cortada numa linha, e o fim dela é o nome da constraint.
        .fixedSize(horizontal: false, vertical: true)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(color.opacity(0.3)))
    }
}

extension ScriptRun {
    /// Linha (contando de 1) do comando que falhou, para marcar no editor.
    func errorLine(in source: String) -> LineMark? {
        guard let st = errorStatement, let e = error, !e.interrupted else { return nil }
        let offset = st.start + max(0, (e.position ?? 1) - 1)
        let line = SQLText.lineColumn(source, offset: offset).line
        return LineMark(line: line, message: e.message)
    }
}
