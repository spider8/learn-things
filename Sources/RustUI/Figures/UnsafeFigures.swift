import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// A conta que o bloco `unsafe` de `dividir_mut` faz, e o que a torna segura.
enum UnsafeFigures: String, FigureGroup {
    case split = "split-at-mut"

    var body: some View {
        switch self {
        case .split: SplitFigure()
        }
    }
}

/// `dividir_mut` sobre quatro itens: o que acontece com cada `meio`, com e sem o `assert!`.
nonisolated struct SplitCut: Hashable, Sendable {
    enum Outcome: Equatable, Sendable {
        case halves(Int, Int)
        /// O `assert!` para antes do bloco `unsafe`.
        case refused
        /// Em Depuração, a subtração `len - meio` estoura.
        case overflow
        /// Em Release ela dá a volta, e as duas slices passam do fim.
        case undefined(Int, UInt)
    }

    static let items = [10, 20, 30, 40]
    var mid: Int
    var asserts = true
    var release = false

    var outcome: Outcome {
        let count = Self.items.count
        if mid <= count { return .halves(mid, count - mid) }
        if asserts { return .refused }
        return release ? .undefined(mid, UInt(count) &- UInt(mid)) : .overflow
    }
}

private struct SplitFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var cut = SplitCut(mid: 2)

    private var unit: CGFloat { 52 * scale.figureScale }

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                Toggle(isOn: $cut.asserts) { Mono("assert!(\(lang.t("mid", "meio")) <= len)") }.controlSize(.small)
                FigurePicker(label: lang.t("Profile", "Perfil"), selection: $cut.release, options: [(false, lang.t("Debug", "Depuração")), (true, "Release")])
                    .disabled(cut.asserts)
            }
            memory
            HStack(spacing: 8) {
                Mono("\(lang.t("mid", "meio")) = \(cut.mid)", color: accent, weight: .bold).frame(width: 72 * scale.figureScale, alignment: .trailing)
                Slider(value: Binding(get: { Double(cut.mid) }, set: { cut.mid = Int($0.rounded()) }), in: 0...5, step: 1)
                    .labelsHidden().controlSize(.small).frame(width: 200)
                    .accessibilityLabel(lang.t("Where to cut", "Onde cortar"))
            }
            FigureNote(note(cut), color: isBad ? Theme.fail : Theme.secondary, reserving: samples.map(note), lines: .center).frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.3), value: cut)
    }

    private var isBad: Bool { if case .undefined = cut.outcome { true } else { false } }
    private var lengths: (left: String, right: String)? {
        switch cut.outcome {
        case .halves(let left, let right): ("\(left)", "\(right)")
        case .undefined(let left, let right): ("\(left)", "\(right)")
        default: nil
        }
    }

    /// Os quatro itens, uma célula do vizinho e, embaixo, o trecho que cada slice cobre.
    private var memory: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 0) {
                ForEach(0..<6, id: \.self) { index in
                    let owned = index < SplitCut.items.count
                    VStack(spacing: 4) {
                        Mono(owned ? "\(SplitCut.items[index])" : "?", size: 15, color: owned ? Theme.text : Theme.tertiary, weight: .semibold)
                            .frame(width: unit, height: 36 * scale.figureScale)
                            .background(owned ? RoleInk.value.opacity(0.14) : .clear)
                            .overlay(Rectangle().strokeBorder(owned ? RoleInk.value.opacity(0.6) : Theme.tertiary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: owned ? [] : [4, 3])))
                        Caption(owned ? "\(index)" : " ", size: 10.5)
                    }
                }
            }
            .overlay(alignment: .topLeading) {
                Rectangle().fill(accent).frame(width: 2.5, height: 48 * scale.figureScale)
                    .offset(x: CGFloat(cut.mid) * unit - 1.25, y: -6 * scale.figureScale)
            }
            ZStack(alignment: .topLeading) {
                Color.clear
                if case .halves(let left, let right) = cut.outcome {
                    span(from: 0, to: left, row: 0, bad: false)
                    span(from: left, to: left + right, row: 0, bad: false)
                } else if case .undefined(let left, _) = cut.outcome {
                    span(from: 0, to: left, row: 0, bad: true)
                    span(from: left, to: 6, row: 0, bad: true)
                } else {
                    Caption(cut.outcome == .refused ? lang.t("no slice was created", "nenhuma slice foi criada") : lang.t("the block stopped halfway", "o bloco parou no meio"), size: 12)
                }
            }
            .frame(width: unit * 6, height: 14 * scale.figureScale)
            VStack(alignment: .leading, spacing: 3) {
                line(lang.t("left", "esq"), "ptr", lengths?.left)
                line(lang.t("right", "dir"), "ptr.add(\(cut.mid))", lengths?.right)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(note(cut))
    }

    private func line(_ name: String, _ pointer: String, _ length: String?) -> some View {
        HStack(spacing: 8) {
            Mono(name, color: RoleInk.exclusive, weight: .semibold).frame(width: 40 * scale.figureScale, alignment: .leading)
            Mono(length == nil ? "" : pointer).frame(width: 84 * scale.figureScale, alignment: .leading)
            if let length { Mono("len \(length)", color: isBad ? Theme.fail : Theme.text) }
        }
    }

    @ViewBuilder private func span(from: Int, to: Int, row: Int, bad: Bool) -> some View {
        if to > from {
            RoundedRectangle(cornerRadius: 3).fill((bad ? Theme.fail : RoleInk.exclusive).opacity(0.7))
                .frame(width: CGFloat(to - from) * unit - 6, height: 7 * scale.figureScale)
                .offset(x: CGFloat(from) * unit + 3)
        }
    }

    private var samples: [SplitCut] {
        [SplitCut(mid: 2), SplitCut(mid: 0), SplitCut(mid: 5), SplitCut(mid: 5, asserts: false), SplitCut(mid: 5, asserts: false, release: true)]
    }

    private func note(_ cut: SplitCut) -> String {
        switch cut.outcome {
        case .halves(let left, let right) where left == 0 || right == 0:
            lang.t("An empty half is still valid: a slice of length 0 reads nothing.", "Uma metade vazia continua válida: uma slice de comprimento 0 não lê nada.")
        case .halves(let left, let right):
            lang.t("\(left) + \(right) = 4: both slices are inside the list and share no item.", "\(left) + \(right) = 4: as duas slices estão dentro da lista e não têm nenhum item em comum.")
        case .refused:
            lang.t("5 is not `<= 4`, and the `assert!` panics before the `unsafe` block runs.", "5 não é `<= 4`, e o `assert!` entra em pânico antes de o bloco `unsafe` rodar.")
        case .overflow:
            lang.t("In Debug, `len - mid` is 4 - 5 and overflows: a panic, by luck. It is not the function that is protecting you.",
                   "Em Depuração, `len - meio` é 4 - 5 e estoura: um pânico, por sorte. Não é a função que está protegendo você.")
        case .undefined:
            lang.t("In Release the subtraction wraps around, and the right half has a length of 18 quintillion. Undefined behavior: nobody can say what happens when it is used.",
                   "Em Release a conta dá a volta, e a metade direita tem 18 quintilhões de comprimento. Comportamento indefinido: ninguém pode dizer o que acontece ao usá-la.")
        }
    }
}
