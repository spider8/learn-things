import LearnCore
import LearnUI
import SwiftUI

enum ArrayFigures: String, FigureGroup {
    case arrayCells = "array-cells"

    var body: some View {
        switch self {
        case .arrayCells: CellsFigure()
        }
    }
}

/// Um array do bash: casas numeradas, com buracos. O teste roda os sete comandos e compara os quatro valores.
nonisolated struct ArraySketch: Sendable {
    struct State: Equatable, Sendable {
        let command: String
        let cells: [Int: String]
        /// As casas em que o comando mexeu.
        let touched: Set<Int>

        var count: Int { cells.count }
        var indexes: String { cells.keys.sorted().map(String.init).joined(separator: " ") }
        /// O item na posição tamanho menos um: vazio se ali há um buraco.
        var byLength: String { cells[count - 1] ?? "" }
        var last: String { cells[cells.keys.max() ?? 0] ?? "" }
    }

    static let slots = 10
    let states: [State]

    init(_ name: String) {
        var cells: [Int: String] = [:], states: [State] = []
        func run(_ command: String, _ change: () -> Set<Int>) {
            let touched = change()
            states.append(State(command: command, cells: cells, touched: touched))
        }
        func append(_ items: [String]) -> Set<Int> {
            let start = (cells.keys.max() ?? -1) + 1
            for (offset, item) in items.enumerated() { cells[start + offset] = item }
            return Set(start..<start + items.count)
        }
        run("\(name)=(ana bruno)") { append(["ana", "bruno"]) }
        run("\(name)+=(carla davi)") { append(["carla", "davi"]) }
        run("\(name)[1]=BRUNO") { cells[1] = "BRUNO"; return [1] }
        run("unset '\(name)[0]'") { cells[0] = nil; return [0] }
        run("\(name)+=(eva)") { append(["eva"]) }
        run("\(name)[9]=zeca") { cells[9] = "zeca"; return [9] }
        run("\(name)=(\"${\(name)[@]}\")") {
            let items = cells.keys.sorted().map { cells[$0]! }
            cells = Dictionary(uniqueKeysWithValues: items.enumerated().map { ($0, $1) })
            return Set(items.indices)
        }
        self.states = states
    }
}

private struct CellsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    private var name: String { lang.t("queue", "fila") }

    var body: some View {
        let sketch = ArraySketch(name)
        FigureSteps(notes: notes, pace: .milliseconds(2400)) { step in
            let state = sketch.states[step]
            VStack(spacing: 16) {
                ScriptText(state.command, size: 14)
                WithWidth { width in cells(state, min(width, 640 * scale.figureScale)) }
                values(state)
            }
        }
    }

    private func cells(_ state: ArraySketch.State, _ wide: CGFloat) -> some View {
        let unit = scale.figureScale, perRow = wide < 480 * unit ? 5 : 10, cell = wide / CGFloat(perRow), tall = 54 * unit
        return PinBoard(wide, tall * CGFloat(ArraySketch.slots / perRow)) {
            ForEach(0..<ArraySketch.slots, id: \.self) { index in
                let item = state.cells[index], touched = state.touched.contains(index)
                VStack(spacing: 2) {
                    SmallText("\(index)", color: touched ? ShellInk.now : Theme.secondary, strong: touched)
                    ZStack {
                        if let item { Mono(item, size: 11.5, weight: .semibold).transition(.opacity.combined(with: .scale(scale: 0.7))) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .inkBox(touched ? ShellInk.now : item == nil ? Theme.tertiary : ShellInk.argument, lit: item != nil, dashed: item == nil)
                }
                .pin(CGRect(x: cell * CGFloat(index % perRow) + 2, y: tall * CGFloat(index / perRow), width: cell - 4, height: tall - 8 * unit))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.cells.keys.sorted().map { "\($0): \(state.cells[$0]!)" }.joined(separator: "; "))
    }

    private func values(_ state: ArraySketch.State) -> some View {
        let agree = state.byLength == state.last
        return VStack(alignment: .leading, spacing: 5) {
            value("${#\(name)[@]}", "\(state.count)", Theme.text)
            value("${!\(name)[*]}", state.indexes, Theme.text)
            value("${\(name)[${#\(name)[@]}-1]}", state.byLength.isEmpty ? lang.t("(empty)", "(vazio)") : state.byLength, agree ? Theme.text : Theme.fail)
            value("${\(name)[@]: -1}", state.last, Theme.text)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(width: 330 * scale.figureScale, alignment: .leading)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
    }

    private func value(_ expression: String, _ text: String, _ tint: Color) -> some View {
        HStack(spacing: 10) {
            Mono(expression, color: ShellInk.quoted, size: 12)
            Spacer(minLength: 0)
            Mono(text, color: tint, size: 12.5, weight: .semibold)
        }
        .accessibilityElement(children: .combine)
    }

    private var notes: [String] {
        [
            lang.t("Two items, in cells 0 and 1. The length is 2 and the last cell is 1: one less.", "Dois itens, nas casas 0 e 1. O tamanho é 2 e a última casa é a 1: um a menos."),
            lang.t("`+=` goes on from the last cell.", "O `+=` continua depois da última casa."),
            lang.t("Assigning to a cell replaces only that item.", "Atribuir a uma casa troca só aquele item."),
            lang.t("`unset` empties the cell and moves nobody. There are 3 items, and the sum with the length points at `carla`, which is not the last.", "O `unset` esvazia a casa e não muda ninguém de lugar. São 3 itens, e a conta com o tamanho aponta para `carla`, que não é a última."),
            lang.t("`+=` looks at the highest cell, not at the length: `eva` goes to 4.", "O `+=` olha a maior casa, e não o tamanho: `eva` vai para a 4."),
            lang.t("Any cell can be used, with a gap in between. Empty cells take no space.", "Qualquer casa serve, com um buraco no meio. As vazias não ocupam nada."),
            lang.t("Rebuilding the list from its items closes the gaps, and the length goes back to being trustworthy.", "Refazer a lista a partir dos itens fecha os buracos, e o tamanho volta a ser de confiança."),
        ]
    }
}
