import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 12: where keys land in the index, and the race between two state changes.
enum C12KeyFigures: String, FigureGroup {
    case uuidLocality = "uuid-btree-locality"
    case stateRace = "state-machine-race"

    var body: some View {
        switch self {
        case .uuidLocality: LeafGrowthFigure()
        case .stateRace: StateRaceFigure()
        }
    }
}

// MARK: The index leaves

private struct LeafGrowthFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var moment = Double(LeafGrowth.last / LeafGrowth.step)

    private static let all = LeafGrowth.Key.allCases.map { LeafGrowth($0) }

    private var index: Int { (photographed.map { [20, 4, 12][$0 % 3] } ?? Int(moment.rounded())) - 1 }

    var body: some View {
        // A leaf has the same width in all three indexes: the length is the size.
        let widest = Self.all.map { $0.moments.last!.fill.count }.max()!
        VStack(spacing: 14) {
            ForEach(Self.all, id: \.key) { strip($0, widest) }
            ValueSlider(label: lang.t("rows inserted", "linhas inseridas"), value: Binding { Double(index + 1) } set: { moment = $0 }, range: 1...Double(LeafGrowth.last / LeafGrowth.step), text: lang.number((index + 1) * LeafGrowth.step))
            FigureNote(lang.t("Each bar is a leaf, as tall as it is full; in orange, the ones that received the last 100 keys. The v7 is as wide as the v4 and behaves like the `bigint`: **what costs isn't the size, it's the place**.",
                              "Cada barra é uma folha, com a altura do quanto está cheia; em laranja, as que receberam as últimas 100 chaves. O v7 tem a largura do v4 e se comporta como o `bigint`: **o que custa não é o tamanho, é o lugar**."), lines: .center)
                .frame(maxWidth: 580 * scale.figureScale)
        }
        .frame(maxWidth: 680 * scale.figureScale)
    }

    private func strip(_ growth: LeafGrowth, _ widest: Int) -> some View {
        let now = growth.moments[index], font = Theme.scaled(11.5, scale: scale, maxFactor: 1.4), touched = now.touched.count
        return VStack(alignment: .leading, spacing: 5) {
            Text(growth.key.rawValue).font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            Canvas { context, size in
                let unit = size.width / CGFloat(widest)
                for (i, fill) in now.fill.enumerated() {
                    let hot = now.touched.contains(i), height = size.height * fill
                    let width = hot ? max(unit * 0.85, 2.5) : unit * 0.75
                    context.fill(Path(CGRect(x: CGFloat(i) * unit, y: 0, width: unit * 0.75, height: size.height)), with: .color(AccessInk.index.opacity(0.12)))
                    context.fill(Path(CGRect(x: CGFloat(i) * unit, y: size.height - height, width: width, height: height)), with: .color(hot ? AccessInk.now : AccessInk.index.opacity(0.6)))
                }
            }
            .frame(height: 46 * scale.figureScale)
            .accessibilityHidden(true)
            HStack(spacing: 14) {
                Text(lang.t("\(now.fill.count) leaves", "\(now.fill.count) folhas"))
                Text(lang.t("\(lang.percent(now.average * 100)) full", "\(lang.percent(now.average * 100)) cheias"))
                Text(touched == 1 ? lang.t("last 100 in 1 leaf", "últimas 100 em 1 folha") : lang.t("last 100 in \(touched) leaves", "últimas 100 em \(touched) folhas"))
                    .foregroundStyle(AccessInk.now).fontWeight(.semibold)
            }
            .font(font.monospacedDigit()).foregroundStyle(Theme.secondary).lineLimit(1).minimumScaleFactor(0.85)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: The race

private struct StateRaceFigure: View {
    private enum Guard: Hashable, CaseIterable { case none, trigger, condition }

    @Environment(\.appLanguage) private var lang
    @State private var chosen = Guard.none

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Protection", "Proteção"), selection: $chosen, options: [
                (.none, lang.t("none", "nenhuma")), (.trigger, lang.t("trigger", "gatilho")), (.condition, lang.t("condition in the UPDATE", "condição no UPDATE")),
            ])
            FigureSteps(notes: notes(chosen)) { step in
                VStack(spacing: 14) {
                    StateGraph(state: step < 3 ? "pago" : step == 4 && chosen == .none ? "cancelado" : "enviado", broken: step == 4 && chosen == .none)
                    LaneDiagram(lanes: [lang.t("session A", "sessão A"), lang.t("order 2", "pedido 2"), lang.t("session B", "sessão B")], events: events(chosen), reached: [1, 3, 3, 5, 7][step])
                }
            }
            .id(chosen)
        }
    }

    private func events(_ chosen: Guard) -> [LaneEvent] {
        let update = chosen == .condition ? lang.t("only if 'pago'", "só se 'pago'") : lang.t("no condition", "sem condição")
        let answer: (String, Color) = switch chosen {
        case .none: ("UPDATE 1", AccessInk.wasted)
        case .trigger: (lang.t("error 23514", "erro 23514"), AccessInk.kept)
        case .condition: ("UPDATE 0", AccessInk.kept)
        }
        return [
            .message(0, from: 0, to: 1, "SELECT status"),
            .message(1, from: 1, to: 0, "'pago'"),
            .message(2, from: 2, to: 1, "SELECT status"),
            .message(3, from: 1, to: 2, "'pago'"),
            .message(4, from: 0, to: 1, "→ 'enviado'", detail: update),
            .message(5, from: 1, to: 0, "UPDATE 1", tint: AccessInk.kept),
            .message(6, from: 2, to: 1, "→ 'cancelado'", detail: update),
            .message(7, from: 1, to: 2, answer.0, tint: answer.1),
        ]
    }

    private func notes(_ chosen: Guard) -> [String] {
        let ending = switch chosen {
        case .none:
            lang.t("**The order that had already left became canceled**, with no error. There is no arrow from `enviado` to `cancelado`, but nobody checked.",
                   "**O pedido que já tinha saído virou cancelado**, sem erro nenhum. Não há seta de `enviado` a `cancelado`, mas ninguém conferiu.")
        case .trigger:
            lang.t("The trigger compares with the row that the `UPDATE` locked, not with what B read: `enviado` → `cancelado` isn't in the graph. If it were, it would go through.",
                   "O gatilho compara com a linha que o `UPDATE` travou, não com a que B leu: `enviado` → `cancelado` não está no grafo. Se estivesse, passaria.")
        case .condition:
            lang.t("`WHERE id = 2 AND status = 'pago'` finds no row. **Zero rows is the answer**: someone changed the state first, and B reads it again.",
                   "`WHERE id = 2 AND status = 'pago'` não acha linha nenhuma. **Zero linhas é a resposta**: alguém mudou o estado antes, e B lê de novo.")
        }
        return [
            lang.t("Session A reads the order: it's paid, and can be shipped.", "A sessão A lê o pedido: está pago, e pode ser enviado."),
            lang.t("Session B reads the same thing before A writes.", "A sessão B lê a mesma coisa antes de A gravar."),
            lang.t("Both decided from the same reading. For B, canceling a paid order is a valid step in the graph.", "As duas decidiram com a mesma leitura. Para B, cancelar um pedido pago é um passo válido do grafo."),
            lang.t("A writes first. What B read is now old, and B doesn't know it.", "A grava primeiro. O que B leu ficou velho, e B não sabe."),
            ending,
        ]
    }
}

/// An order's states and the allowed transitions, with the current state highlighted.
private struct StateGraph: View {
    @Environment(\.textScale) private var scale
    let state: String
    /// It got here through a transition that doesn't exist.
    let broken: Bool

    private static let places: [(name: String, x: CGFloat, y: CGFloat)] = [("pendente", 0.12, 0.24), ("pago", 0.38, 0.24), ("enviado", 0.62, 0.24), ("entregue", 0.88, 0.24), ("cancelado", 0.25, 0.8)]
    private static let arrows = [(0, 1), (1, 2), (2, 3), (0, 4), (1, 4)]

    var body: some View {
        let s = scale.figureScale
        GeometryReader { proxy in
            let at = { (i: Int) in CGPoint(x: Self.places[i].x * proxy.size.width, y: Self.places[i].y * proxy.size.height) }
            ZStack {
                ForEach(Self.arrows.indices, id: \.self) { i in
                    let (from, to) = Self.arrows[i]
                    arrow(at(from), at(to), side: from < 4 && to < 4 ? 38 * s : 0).stroke(Theme.secondary, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                }
                if broken {
                    arrow(at(2), at(4), side: 0).stroke(AccessInk.wasted, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 4]))
                }
                ForEach(Self.places.indices, id: \.self) { i in
                    let on = Self.places[i].name == state
                    KeyChip(Self.places[i].name, tint: on ? (broken ? AccessInk.wasted : AccessInk.now) : AccessInk.table, look: on ? .lit : .plain, size: 11)
                        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.chipRadius))
                        .position(at(i))
                }
            }
        }
        .frame(height: 96 * s)
        .frame(maxWidth: 440 * s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state)
    }

    private func arrow(_ from: CGPoint, _ to: CGPoint, side: CGFloat) -> Path {
        let gap = 14 * scale.figureScale, flat = side > 0
        let angle = atan2(to.y - from.y, to.x - from.x)
        let start = flat ? CGPoint(x: from.x + side * 0.85, y: from.y) : CGPoint(x: from.x + cos(angle) * gap * 1.2, y: from.y + sin(angle) * gap * 1.2)
        let end = flat ? CGPoint(x: to.x - side * 0.92, y: to.y) : CGPoint(x: to.x - cos(angle) * gap * 1.6, y: to.y - sin(angle) * gap * 1.6)
        return Path { path in
            path.move(to: start)
            path.addLine(to: end)
            for turn in [0.5, -0.5] {
                path.move(to: end)
                path.addLine(to: CGPoint(x: end.x - cos(angle + turn) * 7, y: end.y - sin(angle + turn) * 7))
            }
        }
    }
}
