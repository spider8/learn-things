import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The migration as lock bands over time, and who is left outside in each one.
struct WindowFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var window = MigrationWindow(.check, .direct)
    @State private var width: CGFloat = 600

    private var k: CGFloat { scale.figureScale }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Task", "Tarefa"), selection: Binding { window.task } set: { task in
                    window.task = task
                    if !MigrationWindow.ways(task).contains(window.way) { window.way = .direct }
                }, options: [
                    (.check, "CHECK"), (.notNull, "NOT NULL"), (.foreignKey, lang.t("foreign key", "chave estrangeira")), (.index, lang.t("index", "índice")),
                    (.uuid, lang.t("uuid default", "default uuid")), (.bigint, "int → bigint"), (.constant, lang.t("constant default", "default constante")),
                ])
                FigurePicker(label: lang.t("How", "Como"), selection: $window.way, options: MigrationWindow.ways(window.task).map {
                    ($0, $0 == .direct ? lang.t("directly", "direto") : $0 == .phases ? (window.task == .index ? "CONCURRENTLY" : lang.t("in two phases", "em duas fases")) : lang.t("two phases, one transaction", "duas fases, uma transação"))
                })
                FigurePicker(label: lang.t("Table size", "Tamanho da tabela"), selection: $window.hundredfold, options: [(false, lang.t("2 million rows, measured", "2 milhões de linhas, medido")), (true, lang.t("200 million, projected", "200 milhões, projetado"))])
            }
            chart
            FlowLayout(spacing: 8) {
                stopped(lang.t("reads stopped for", "leituras paradas por"), window.blocked(\.stopsReads))
                stopped(lang.t("writes stopped for", "escritas paradas por"), window.blocked(\.stopsWrites))
            }
            FigureNote(note, reserving: Self.notes(lang), lines: .center).frame(maxWidth: 560 * k)
        }
        .animation(.snappy(duration: 0.3), value: window)
    }

    private func stopped(_ name: String, _ milliseconds: Double) -> some View {
        ValueChip(name: name, value: duration(milliseconds), tint: milliseconds == 0 ? Theme.pass : milliseconds < 1 ? Theme.warn : Theme.fail)
    }

    private func duration(_ milliseconds: Double) -> String {
        let style = FloatingPointFormatStyle<Double>.number.locale(Locale(identifier: lang.t("en_US", "pt_BR")))
        if milliseconds >= 60_000 { return (milliseconds / 60_000).formatted(style.precision(.fractionLength(0...1))) + " min" }
        if milliseconds >= 1_000 { return (milliseconds / 1_000).formatted(style.precision(.fractionLength(0...1))) + " s" }
        return milliseconds.formatted(style.precision(.fractionLength(0...1))) + " ms"
    }

    // MARK: As faixas

    private func tint(_ lock: MigrationWindow.Lock) -> Color {
        switch lock {
        case .accessExclusive: Theme.fail
        case .shareRowExclusive, .share: Theme.warn
        case .shareUpdateExclusive: Theme.pass
        }
    }

    /// The phase that only touches the catalog wouldn't get even a point of width; it gets a
    /// minimum width, and the time is written out.
    private var spans: [(x: CGFloat, width: CGFloat)] {
        let least: CGFloat = 8, times = window.phases.map(window.time), total = max(window.total, 0.001)
        let widths = times.map { max(least, CGFloat($0 / total) * (width - (times.count > 1 ? least : 0))) }
        return widths.indices.map { i in (widths[..<i].reduce(0, +), min(widths[i], width - widths[..<i].reduce(0, +))) }
    }

    private var chart: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(window.phases.enumerated()), id: \.offset) { i, phase in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        RoundedRectangle(cornerRadius: 2).fill(tint(window.held(during: i))).frame(width: 9 * k, height: 9 * k)
                        let size = max(11.5 * k, Theme.minimumSize), held = window.held(during: i)
                        let detail = Text(verbatim: "  \(held.rawValue), \(duration(window.time(phase)))").font(.system(size: size, weight: .semibold)).foregroundStyle(tint(held))
                        Text("\(Text(verbatim: phase.sql).font(.system(size: size, design: .monospaced)))\(detail)")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            // Two long commands take up to four lines at the smallest width.
            .frame(minHeight: (width < 420 ? 74 : 36) * k, alignment: .bottomLeading)
            track(lang.t("migration", "migração"), height: 24) { i in
                RoundedRectangle(cornerRadius: 3).fill(tint(window.held(during: i)).opacity(0.65)).overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(tint(window.held(during: i))))
            }
            track(lang.t("reads", "leituras"), height: 16) { stripe(window.held(during: $0).stopsReads) }
            track(lang.t("writes", "escritas"), height: 16) { stripe(window.held(during: $0).stopsWrites) }
            track(lang.t("other DDL", "outro DDL"), height: 16) { _ in stripe(true) }
        }
        .frame(maxWidth: 620)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .accessibilityElement(children: .combine)
    }

    private func track(_ name: String, height: CGFloat, @ViewBuilder _ piece: @escaping (Int) -> some View) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.system(size: max(11 * k, Theme.minimumSize), weight: .medium)).foregroundStyle(Theme.secondary)
            ZStack(alignment: .topLeading) {
                ForEach(window.phases.indices, id: \.self) { i in piece(i).framed(CGRect(x: spans[i].x, y: 0, width: spans[i].width, height: height * k)) }
            }
            .frame(maxWidth: .infinity).frame(height: height * k)
        }
    }

    @ViewBuilder private func stripe(_ stopped: Bool) -> some View {
        RoundedRectangle(cornerRadius: 3).fill(stopped ? Theme.fail.opacity(0.35) : Theme.pass.opacity(0.2))
            .overlay { if stopped { Hatch().stroke(Theme.fail.opacity(0.7), lineWidth: 1).clipShape(RoundedRectangle(cornerRadius: 3)) } }
    }

    // MARK: As notas

    private var note: String {
        let all = Self.notes(lang)
        switch (window.task, window.way) {
        case (.constant, _): return all[5]
        case (.uuid, _), (.bigint, _): return all[4]
        case (.index, .phases): return all[3]
        case (.index, _): return all[6]
        case (_, .direct): return all[0]
        case (_, .phases): return all[1]
        case (_, .oneTransaction): return all[2]
        }
    }
    private static func notes(_ lang: AppLanguage) -> [String] {
        [lang.t("One command does the two things: it writes the rule down and reads the whole table. The strong lock covers **all of the reading**.",
                "Um comando faz as duas coisas: anota a regra e lê a tabela inteira. A trava forte cobre **a leitura toda**."),
         lang.t("The table is read in full all the same. What changed is the lock that covers it: the strong one lasts a fraction of a millisecond, and the reading runs under one that lets reads and writes through.",
                "A tabela é lida inteira do mesmo jeito. O que mudou foi a trava que cobre a leitura: a forte dura uma fração de milissegundo, e a varredura corre sob uma que deixa ler e gravar."),
         lang.t("The lock of the first command is only released at the `COMMIT`. In a single transaction it stretches over the second, and **the gain disappears**.",
                "A trava do primeiro comando só se solta no `COMMIT`. Numa transação só, ela se estica por cima do segundo, e **o ganho some**."),
         lang.t("It takes longer, because it reads the table twice and waits for old transactions. In exchange, reads and writes don't stop.",
                "Demora mais, porque lê a tabela duas vezes e espera as transações antigas. Em troca, leituras e escritas não param."),
         lang.t("It rewrites every row and every index, with everyone outside. No `NOT VALID` solves this one: the way out is a new column, a trigger and batches.",
                "Regrava todas as linhas e todos os índices, com todo mundo do lado de fora. Nenhum `NOT VALID` resolve este: a saída é coluna nova, trigger e lotes."),
         lang.t("The value goes only to the catalog, and the size of the table doesn't matter. Even so, the lock is the strongest one: waiting for it in the queue is what can hurt.",
                "O valor vai só para o catálogo, e o tamanho da tabela não importa. Mesmo assim a trava é a mais forte: o que pode doer é esperar por ela na fila."),
         lang.t("It reads the whole table and builds the index, with a lock that lets reads through and holds back **every write until the end**.",
                "Lê a tabela inteira e monta o índice, com uma trava que deixa ler e segura **toda escrita até o fim**.")]
    }
}

private struct Hatch: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            for x in stride(from: -rect.height, to: rect.width, by: 7) {
                path.move(to: CGPoint(x: x, y: rect.maxY))
                path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            }
        }
    }
}
