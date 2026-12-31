import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The same function with three promises: when it's called and how many pages the query reads.
struct VolatilityFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var kind = Volatility.volatile

    private var k: CGFloat { scale.figureScale }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Volatility", "Volatilidade"), selection: $kind, options: Volatility.allCases.map { ($0, $0.rawValue) })
            FigureSteps(notes: [ask, planning, running], pace: .milliseconds(3000)) { step in
                VStack(spacing: 12) {
                    Text(verbatim: "SELECT count(*) FROM events\nWHERE account = \(step >= 1 && kind == .immutable ? "7" : "f()")")
                        .font(.system(size: max(12.5 * k, 11), weight: .medium, design: .monospaced)).multilineTextAlignment(.center)
                        .contentTransition(.opacity)
                    pages(lit: step == 2)
                    FlowLayout(spacing: 8) {
                        ValueChip(name: lang.t("calls while planning", "chamadas no planejamento"), value: step >= 1 ? Numbers.integer(kind.callsPlanning, language: lang) : "–", tint: TokenPalette.keyword)
                        ValueChip(name: lang.t("while running", "na execução"), value: step >= 2 ? Numbers.integer(kind.callsRunning, language: lang) : "–", tint: kind == .volatile ? Theme.fail : TokenPalette.identifier)
                        ValueChip(name: lang.t("pages read", "páginas lidas"), value: step >= 2 ? "\(kind.pagesRead)" : "–", tint: kind == .volatile ? Theme.fail : Theme.pass)
                    }
                }
            }
            .id(kind)
        }
    }

    /// The 736 real pages; with the index, only the hundred that hold account 7 light up.
    private func pages(lit: Bool) -> some View {
        let columns = 46, rows = 16, fill = (kind == .volatile ? Theme.fail : Theme.pass).opacity(0.75), idle = Theme.secondary.opacity(0.22), index = kind.usesIndex
        return VStack(spacing: 5) {
            Text(lang.t("events: 736 pages, 100 thousand rows", "events: 736 páginas, 100 mil linhas")).font(.system(size: max(11 * k, Theme.minimumSize))).foregroundStyle(Theme.secondary)
            Canvas { context, size in
                let side = size.width / CGFloat(columns)
                for page in 0..<Volatility.pages {
                    let rect = CGRect(x: CGFloat(page % columns) * side, y: CGFloat(page / columns) * side, width: side, height: side).insetBy(dx: side * 0.1, dy: side * 0.1)
                    let on = lit && (!index || Volatility.hits.contains(page))
                    context.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(on ? fill : idle))
                }
            }
            .aspectRatio(CGFloat(columns) / CGFloat(rows), contentMode: .fit)
            .frame(maxWidth: 460 * k)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Pages of the table", "Páginas da tabela"))
        .accessibilityValue(lit ? "\(kind.pagesRead)" : "0")
    }

    private var ask: String {
        lang.t("The function always returns 7, and there is an index on `account`. Only the promise in its declaration changes: `\(kind.rawValue)`.",
               "A função devolve sempre 7, e existe um índice em `account`. Só muda a promessa na declaração: `\(kind.rawValue)`.")
    }
    private var planning: String {
        switch kind {
        case .volatile: lang.t("The planner doesn't call it: the value could be different at every row. Without a fixed value there is nothing to look up in the index.",
                               "O planner não a chama: o valor poderia ser outro a cada linha. Sem um valor fixo, não há o que procurar no índice.")
        case .stable: lang.t("The planner calls it once to estimate how many rows will come, but doesn't keep the value. The plan still says `account = f()`.",
                             "O planner a chama uma vez para estimar quantas linhas vêm, mas não guarda o valor. O plano continua dizendo `account = f()`.")
        case .immutable: lang.t("The planner calls it once and swaps the call for the result. The plan now says `account = 7`.", "O planner a chama uma vez e troca a chamada pelo resultado. O plano passa a dizer `account = 7`.")
        }
    }
    private var running: String {
        switch kind {
        case .volatile: lang.t("It reads the 736 pages and calls the function in **each of the 100 thousand rows**, to find 100.", "Lê as 736 páginas e chama a função em **cada uma das 100 mil linhas**, para achar 100.")
        case .stable: lang.t("One call at the start of the execution, and its value goes to the index: 2 pages of the index and 100 of the table.", "Uma chamada no começo da execução, e o valor vai para o índice: 2 páginas do índice e 100 da tabela.")
        case .immutable: lang.t("The same 102 pages, and no call. If the function lied, the 7 would stay in the plan and in the indexes all the same.", "As mesmas 102 páginas, e nenhuma chamada. Se a função mentisse, o 7 ficaria no plano e nos índices do mesmo jeito.")
        }
    }
}
