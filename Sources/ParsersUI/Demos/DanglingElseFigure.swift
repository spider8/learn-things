import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// `if (a) if (b) x; else y;`: the learner attaches the `else` to one of the two `if`s and sees the
/// tree and what runs in each case.
struct DanglingElseFigure: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @State var owner = DanglingElse.Owner.inner
    /// The pointer, while the `else` is being dragged.
    @State private var pull: CGPoint?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepMessage(html: message(owner), reserving: DanglingElse.Owner.allCases.map(message))
            sentence
            Columns(split: .fraction(0.5), stacked: room < 520) {
                DemoPanel {
                    PanelLabel(app.t("Tree", "Árvore"))
                    TreeView(
                        roots: [DanglingElse.tree(owner)], name: app.t("Tree of the command", "Árvore do comando"),
                        reserving: TreeView.size(of: DanglingElse.Owner.allCases.map { [DanglingElse.tree($0)] })
                    )
                }
                DemoPanel {
                    PanelLabel(app.t("What runs", "O que roda"), note: app.t("lit: the two readings disagree", "aceso: as duas leituras discordam"))
                    table
                }
            }
        }
    }

    private func message(_ owner: DanglingElse.Owner) -> String {
        owner == .inner
            ? app.t("The <code>else</code> belongs to the inner <code>if</code>: <code>y</code> runs when <code>a</code> is true and <code>b</code> is false. It’s what C, Java and JavaScript chose.", "O <code>else</code> é do <code>if</code> de dentro: <code>y</code> roda quando <code>a</code> vale e <code>b</code> não. É a escolha de C, Java e JavaScript.")
            : app.t("The <code>else</code> belongs to the outer <code>if</code>: <code>y</code> runs whenever <code>a</code> is false. The grammar accepts this reading too.", "O <code>else</code> é do <code>if</code> de fora: <code>y</code> roda sempre que <code>a</code> não vale. A gramática aceita esta leitura também.")
    }

    // MARK: The sentence, with the else wire

    private static let words: [(text: String, kind: String)] = [
        ("if", "kw"), ("(a)", "id"), ("if", "kw"), ("(b)", "id"), ("x;", "id"), ("else", "kw"), ("y;", "id"),
    ]

    private static let centers: [CGFloat] = {
        var x: CGFloat = 8
        return words.map { word in
            let width = CGFloat(word.text.count) * 9.7 + 14
            defer { x += width + 6 }
            return x + width / 2
        }
    }()

    private var sentence: some View {
        let y: CGFloat = 78, last = Self.words.count - 1
        return FitDiagram(natural: CGSize(width: Self.centers[last] + 28, height: 98), readable: 0.86, upTo: scale * 1.35) { zoom in
            ZStack(alignment: .topLeading) {
                ForEach([DanglingElse.Owner.outer, .inner], id: \.self) { side in
                    wire(to: CGPoint(x: Self.centers[side == .outer ? 0 : 2], y: y - 16), zoom: zoom)
                        .trim(from: 0, to: owner == side && pull == nil ? 1 : 0)
                        .stroke(TokenPalette.keyword, style: StrokeStyle(lineWidth: 2.4 * zoom, lineCap: .round))
                }
                if let pull {
                    wire(to: pull, zoom: zoom).stroke(TokenPalette.keyword.opacity(0.6), style: StrokeStyle(lineWidth: 2.4 * zoom, lineCap: .round, dash: [2, 6 * zoom]))
                }
                ForEach(Self.words.indices, id: \.self) { i in
                    let side: DanglingElse.Owner? = i == 0 ? .outer : i == 2 ? .inner : nil
                    let lit = i == 5 || side == owner
                    let chip = word(i, lit: lit, zoom: zoom)
                    Group {
                        if let side {
                            Button { choose(side) } label: { chip }
                                .buttonStyle(.plain)
                                .accessibilityLabel(side == .outer ? app.t("Give the else to the outer if", "Dar o else ao if de fora") : app.t("Give the else to the inner if", "Dar o else ao if de dentro"))
                                .accessibilityAddTraits(side == owner ? .isSelected : [])
                        } else if i == 5 {
                            chip.gesture(
                                DragGesture(coordinateSpace: .named("sentence"))
                                    .onChanged { pull = CGPoint(x: $0.location.x / zoom, y: min($0.location.y / zoom, y - 16)) }
                                    .onEnded { drop in
                                        let x = drop.location.x / zoom
                                        pull = nil
                                        choose(abs(x - Self.centers[0]) < abs(x - Self.centers[2]) ? .outer : .inner)
                                    }
                            )
                        } else {
                            chip
                        }
                    }
                    .position(x: Self.centers[i] * zoom, y: y * zoom)
                }
            }
            .coordinateSpace(.named("sentence"))
        }
    }

    private func word(_ i: Int, lit: Bool, zoom: CGFloat) -> some View {
        let (text, kind) = Self.words[i], color = KindColor.of(kind)
        return Text(text)
            .font(.system(size: 16 * zoom, weight: .semibold, design: .monospaced))
            .foregroundStyle(color)
            .fixedSize()
            .frame(width: (CGFloat(text.count) * 9.7 + 14) * zoom, height: 30 * zoom)
            .background(color.opacity(lit ? 0.26 : 0.08), in: RoundedRectangle(cornerRadius: 7 * zoom, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 7 * zoom, style: .continuous).strokeBorder(color.opacity(lit ? 1 : 0.35), lineWidth: (lit ? 1.8 : 1) * zoom))
            .contentShape(Rectangle())
    }

    private func wire(to end: CGPoint, zoom: CGFloat) -> Path {
        let start = CGPoint(x: Self.centers[5], y: 62), lift = min(CGFloat(56), abs(end.x - start.x) * 0.34 + 12)
        return Path { path in
            path.move(to: CGPoint(x: start.x * zoom, y: start.y * zoom))
            path.addCurve(
                to: CGPoint(x: end.x * zoom, y: end.y * zoom),
                control1: CGPoint(x: start.x * zoom, y: (start.y - lift) * zoom), control2: CGPoint(x: end.x * zoom, y: (end.y - lift) * zoom)
            )
        }
    }

    private func choose(_ side: DanglingElse.Owner) { withAnimation(.smooth(duration: 0.4)) { owner = side } }

    private var table: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ForEach(["a", "b", app.t("runs", "roda")], id: \.self) { ParseTableCellView(text: $0, tone: .header) }
            }
            ForEach(DanglingElse.cases.indices, id: \.self) { i in
                let (a, b) = DanglingElse.cases[i]
                let mine = DanglingElse.runs(owner, a: a, b: b)
                let differs = mine != DanglingElse.runs(owner == .inner ? .outer : .inner, a: a, b: b)
                GridRow {
                    ParseTableCellView(text: a ? app.t("true", "verdade") : app.t("false", "falso"))
                    ParseTableCellView(text: b ? app.t("true", "verdade") : app.t("false", "falso"))
                    ParseTableCellView(text: mine ?? app.t("nothing", "nada"), tone: differs ? .warm : .body, bold: differs)
                }
            }
        }
        .fixedSize()
        .scrollingTable()
        .padding(.top, 14)
    }
}
