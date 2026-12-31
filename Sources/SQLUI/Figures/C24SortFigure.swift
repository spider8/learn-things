import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Sorting with little memory: runs in order, and one or more passes to merge them.
struct SortRunsFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var memory = SortRuns.Memory.little

    var body: some View {
        let sort = SortRuns(memory)
        VStack(spacing: 14) {
            NamedPicker(label: lang.t("Fit in memory", "Cabem na memória"), selection: $memory, options: [
                (.all, lang.t("all 24", "os 24")), (.some, "8"), (.little, "3"), (.topN, lang.t("3, with DESC LIMIT 3", "3, com DESC LIMIT 3")),
            ])
            FigureSteps(notes: sort.stages.indices.map { note(sort, $0) }, pace: .milliseconds(2600)) { step in
                VStack(spacing: 14) {
                    RunBars(runs: bars(sort, step), kept: memory == .topN && step > 0 ? Set(sort.stages[step][0]) : nil, read: memory == .topN ? step * 8 : 24)
                    FlowLayout(spacing: 8) {
                        ValueChip(name: memory == .topN ? lang.t("in memory", "na memória") : lang.t("runs", "trechos"), value: "\(step == 0 ? 0 : memory == .topN ? sort.room : sort.stages[step].count)", tint: TokenPalette.keyword)
                        ValueChip(name: lang.t("times each value went to disk", "vezes que cada valor foi ao disco"), value: "\(sort.writes(through: step))", tint: Theme.warn)
                    }
                }
            }
            .id(memory)
            FigureNote(measured(sort.measure), color: Theme.text, reserving: SortRuns.Memory.allCases.map { measured(SortRuns($0).measure) }, lines: .center).frame(maxWidth: 560)
        }
    }

    private func bars(_ sort: SortRuns, _ step: Int) -> [[Int]] { memory == .topN ? sort.stages[0] : sort.stages[step] }

    private func note(_ sort: SortRuns, _ step: Int) -> String {
        let last = step == sort.stages.count - 1
        guard step > 0 else {
            let start = lang.t("24 values in file order. The height of each bar is the value.", "24 valores na ordem do arquivo. A altura de cada barra é o valor.")
            return memory == .topN ? start + lang.t(" The query wants the **three largest**: `ORDER BY value DESC LIMIT 3`.", " A consulta quer os **três maiores**: `ORDER BY value DESC LIMIT 3`.") : start
        }
        if memory == .topN {
            return last ? lang.t("All 24 were read and only three were ever kept. **Nothing to put in order at the end but them**, and nothing on disk.",
                                 "Os 24 foram lidos, e nunca se guardaram mais que três. **No fim só há eles para pôr em ordem**, e nada foi ao disco.")
                : lang.t("Eight more values go by. Each one is compared with the smallest of the three kept: it takes its place or is dropped at the door.",
                         "Passam mais oito valores. Cada um se compara com o menor dos três guardados: toma o lugar dele ou é descartado na porta.")
        }
        if memory == .all { return lang.t("Everything fits: one quicksort in memory, and no file.", "Cabe tudo: um quicksort na memória, e nenhum arquivo.") }
        let runs = sort.stages[step].count, before = sort.stages[step - 1].count
        if step == 1 {
            return lang.t("Memory fills up with \(sort.room), sorts them, writes a **run** to disk and starts over: \(runs) runs. Inside each one, everything is in order.",
                          "A memória enche com \(sort.room), ordena, grava um **trecho** no disco e recomeça: \(runs) trechos. Dentro de cada um, tudo em ordem.")
        }
        return last ? lang.t("The \(before) runs left fit at once: the smallest head goes out each time, **straight to whoever asked**. This pass writes nothing.",
                             "Os \(before) trechos que restam cabem de uma vez: sai sempre a menor cabeça, **direto para quem pediu**. Esta passada não grava nada.")
            : lang.t("A merge needs the head of each run in memory, and only \(sort.room) fit. So it joins \(sort.room) by \(sort.room), and **writes everything again**: \(runs) runs.",
                     "Juntar exige a cabeça de cada trecho na memória, e só cabem \(sort.room). Então junta de \(sort.room) em \(sort.room), e **grava tudo de novo**: \(runs) trechos.")
    }

    private func measured(_ m: SortRuns.Measure) -> String {
        let pages = lang.number(m.written)
        if m.runs.isEmpty { return lang.t("On `ord`, `LIMIT 10` sorts 200 thousand rows with 26 kB, even with `work_mem` at 64 kB.", "Na `ord`, o `LIMIT 10` ordena as 200 mil linhas com 26 kB, mesmo com `work_mem` de 64 kB.") }
        switch m.runs.count {
        case 1 where m.written == 0: return lang.t("On `ord`, 200 thousand rows need 14 MB. With `work_mem = '16MB'`, no page goes to disk.", "Na `ord`, as 200 mil linhas pedem 14 MB. Com `work_mem = '16MB'`, nenhuma página vai ao disco.")
        case 1: return lang.t("On `ord`, with 4 MB: \(m.runs[0]) runs, a single merge, \(pages) pages written.", "Na `ord`, com 4 MB: \(m.runs[0]) trechos, uma junção só, \(pages) páginas gravadas.")
        default: return lang.t("On `ord`, with 64 kB: \(m.runs[0]) runs become \(m.runs[1]), then \(m.runs[2]), then the result. \(pages) pages written.", "Na `ord`, com 64 kB: \(m.runs[0]) trechos viram \(m.runs[1]), depois \(m.runs[2]), depois o resultado. \(pages) páginas gravadas.")
        }
    }
}

/// The 24 values standing, with a gap between one run and the next. Each bar moves to its place in
/// the next step.
private struct RunBars: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    let runs: [[Int]]
    /// With `LIMIT`, only these remain.
    let kept: Set<Int>?
    let read: Int

    var body: some View {
        let height = 104 * scale.figureScale, line = runs.flatMap { $0 }
        GeometryReader { box in
            let gaps = CGFloat(runs.count - 1) * 7, unit = (box.size.width - gaps) / 24
            ZStack(alignment: .topLeading) {
                ForEach(1...24, id: \.self) { value in
                    let i = line.firstIndex(of: value)!, run = runs.firstIndex { $0.contains(value) }!
                    let tall = (0.12 + 0.88 * CGFloat(value) / 24) * height, there = i < read
                    let on = kept?.contains(value) ?? true
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(kept != nil && on && there ? Theme.pass : TokenPalette.identifier.opacity(kept != nil && there ? 0.18 : 0.62))
                        .framed(CGRect(x: CGFloat(i) * unit + CGFloat(run) * 7 + 1, y: height - tall, width: max(unit - 2, 2), height: tall))
                }
                ForEach(runs.indices, id: \.self) { run in
                    let start = runs.prefix(run).reduce(0) { $0 + $1.count }
                    Rectangle().fill(Theme.tertiary)
                        .framed(CGRect(x: CGFloat(start) * unit + CGFloat(run) * 7, y: height + 4, width: CGFloat(runs[run].count) * unit, height: 1.5))
                }
            }
        }
        .frame(height: height + 7)
        .frame(maxWidth: 520 * scale.figureScale)
        .animation(still ? nil : .smooth(duration: 0.6), value: runs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Values: ", "Valores: ") + runs.map { $0.map(String.init).joined(separator: ", ") }.joined(separator: "; "))
        .accessibilityValue(kept.map { lang.t("kept: ", "guardados: ") + $0.sorted().map(String.init).joined(separator: ", ") } ?? "")
    }
}
