import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

/// `A → A α | β` turning into `A → β A'` and `A' → α A' | ε`: the same cards change places, and
/// below the tree switches sides.
struct LeftRecursionRewriteFigure: View {
    enum Example: String, CaseIterable {
        case sum = "E → E + T | T", product = "T → T * F | F", both = "E → E + T | E - T | T"
    }

    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @State var example = Example.sum

    var body: some View {
        let study = Study.all[example]!
        VStack(alignment: .leading, spacing: 16) {
            FigureChoice(label: app.t("Rule", "Regra"), selection: $example, options: Example.allCases.map { ($0, $0.rawValue) })
            DemoSteps(messages(study)) { step in
                VStack(spacing: 18) {
                    RewriteBoard(study: study, step: step)
                    DuoPanels {
                        PanelLabel(app.t("Before", "Antes"), note: app.t("grows down the left", "desce pela esquerda"))
                        TreeView(roots: [study.before], name: app.t("Tree before", "Árvore de antes"))
                    } trailing: {
                        PanelLabel(app.t("After", "Depois"), note: app.t("grows down the right", "desce pela direita"))
                        TreeView(roots: [study.after], name: app.t("Tree after", "Árvore de depois"))
                            .opacity(step >= 3 ? 1 : 0)
                            .accessibilityHidden(step < 3)
                    }
                }
            }
            .id(example)
        }
    }

    private func messages(_ study: Study) -> [StepText] {
        let a = study.name, rest = a + "'"
        let betas = "<code>\(study.beta)</code>", alphas = study.alphas.map { "<code>\($0.joined(separator: " "))</code>" }.joined(separator: app.t(" and ", " e "))
        return [
            StepText(app.t("The first thing <code>\(a)</code> asks for is <code>\(a)</code>. A function written like this calls itself before reading anything.", "A primeira coisa que <code>\(a)</code> pede é <code>\(a)</code>. Uma função escrita assim chama a si mesma antes de ler qualquer coisa.")),
            StepText(app.t("Name the parts: β is the way out, \(betas), and α is what repeats, \(alphas). The rule generates one β followed by zero or more α.", "Dê nome às partes: β é a saída, \(betas), e α é o que se repete, \(alphas). A regra gera um β seguido de zero ou mais α.")),
            StepText(app.t("So β comes first, and a new nonterminal, <code>\(rest)</code>, takes care of what follows.", "Então β vem primeiro, e um não-terminal novo, <code>\(rest)</code>, cuida do que vem depois.")),
            StepText(app.t("<code>\(rest)</code> reads one α and calls itself at the end, or stops with ε. Before each call, at least one token has been read.", "<code>\(rest)</code> lê um α e chama a si mesmo no fim, ou para com ε. Antes de cada chamada, pelo menos um token já foi lido.")),
            StepText(app.t("Same texts, another tree: \(study.text) used to lean left and now leans right. Each ε is a nonterminal that vanished.", "Os mesmos textos, outra árvore: \(study.text) descia pela esquerda e agora desce pela direita. Cada ε é um não-terminal que sumiu."), .accept),
        ]
    }
}

/// One of the rules, split into α and β, and the trees of both sides.
private struct Study {
    let name: String
    let beta: String
    let alphas: [[String]]
    let text: String
    let before: GuideTree
    let after: GuideTree

    init(_ grammar: ContextFreeGrammar, _ name: String, _ source: String) {
        let own = grammar.alternatives(of: name).map { grammar.rules[$0].rhs }
        self.name = name
        beta = own.first { $0.first != name }!.joined(separator: " ")
        alphas = own.filter { $0.first == name }.map { Array($0.dropFirst()) }
        text = "<code>\(source)</code>"
        let tokens = arithmeticTokens(source)
        before = LRTable(grammar, method: .slr).tree(of: tokens)!
        after = LL1Analysis(grammar.removingLeftRecursion()).parse(tokens)!
    }

    static let all: [LeftRecursionRewriteFigure.Example: Study] = [
        .sum: Study(.expression, "E", "1 + 2 + 3"),
        .product: Study(.expression, "T", "1 * 2 * 3"),
        .both: Study(ContextFreeGrammar("E : E + T | E - T | T\nT : num"), "E", "1 + 2 - 3"),
    ]
}

/// The rule's cards. Each has a place before and another after; the step only picks which.
private struct RewriteBoard: View {
    @Environment(\.textScale) private var scale
    let study: Study
    let step: Int

    private enum Role { case head, plain, alpha, beta, recursion }

    private struct Piece: Identifiable {
        let id: String
        let text: String
        /// What the card says after changing places.
        var later: String?
        let role: Role
        var before: CGPoint?
        var after: CGPoint?
        /// The step at which it goes to the new place, or appears there.
        var moves = 2
    }

    private static func width(_ text: String) -> CGFloat { CGFloat(text.count) * 9.7 + (["→", "|"].contains(text) ? 2 : 14) }

    /// Places a line's cards in sequence and returns the center of each.
    private static func line(_ texts: [String], y: CGFloat) -> [CGPoint] {
        var x: CGFloat = 0
        return texts.map { text in
            defer { x += width(text) + 5 }
            return CGPoint(x: x + width(text) / 2, y: y)
        }
    }

    private var pieces: [Piece] {
        let name = study.name, rest = name + "'"
        let old = Self.line([name, "→"] + study.alphas.flatMap { [name] + $0 + ["|"] } + [study.beta], y: 26)
        let top = Self.line([name, "→", study.beta, rest], y: 26)
        let low = Self.line([rest, "→"] + study.alphas.flatMap { $0 + [rest, "|"] } + ["ε"], y: 82)
        var pieces = [
            Piece(id: "head", text: name, role: .head, before: old[0], after: top[0]),
            Piece(id: "arrow", text: "→", role: .plain, before: old[1], after: top[1]),
            Piece(id: "rest", text: rest, role: .recursion, after: top[3]),
            Piece(id: "head2", text: rest, role: .head, after: low[0], moves: 3),
            Piece(id: "arrow2", text: "→", role: .plain, after: low[1], moves: 3),
        ]
        var from = 2, to = 2
        for (i, alpha) in study.alphas.enumerated() {
            pieces.append(Piece(id: "call\(i)", text: name, later: rest, role: .recursion, before: old[from], after: low[to + alpha.count], moves: 3))
            for (j, symbol) in alpha.enumerated() {
                pieces.append(Piece(id: "alpha\(i)\(j)", text: symbol, role: .alpha, before: old[from + 1 + j], after: low[to + j], moves: 3))
            }
            pieces.append(Piece(id: "bar\(i)", text: "|", role: .plain, before: old[from + 1 + alpha.count], after: low[to + alpha.count + 1], moves: 3))
            from += alpha.count + 2
            to += alpha.count + 2
        }
        pieces.append(Piece(id: "beta", text: study.beta, role: .beta, before: old[from], after: top[2]))
        pieces.append(Piece(id: "empty", text: "ε", role: .plain, after: low[to], moves: 3))
        return pieces
    }

    var body: some View {
        let pieces = pieces
        // At the step where only β has left, the rest of the old rule drops to the line below, waiting.
        let width = pieces.flatMap { [$0.before, $0.after].compactMap { $0?.x } }.max()! + 26
        FitDiagram(natural: CGSize(width: width, height: 108), readable: 0.8, upTo: scale * 1.3) { zoom in
            ZStack(alignment: .topLeading) {
                ForEach(pieces) { piece in
                    let moved = step >= piece.moves
                    let waiting = step == 2 && piece.moves == 3 && piece.before != nil
                    let spot = moved ? piece.after! : waiting ? CGPoint(x: piece.before!.x, y: 82) : piece.before ?? piece.after!
                    chip(piece, moved: moved, zoom: zoom)
                        .opacity(piece.before == nil && !moved ? 0 : 1)
                        .position(x: spot.x * zoom, y: spot.y * zoom)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(step < 2
            ? "\(study.name) → " + (study.alphas.map { ([study.name] + $0).joined(separator: " ") } + [study.beta]).joined(separator: " | ")
            : "\(study.name) → \(study.beta) \(study.name)'; \(study.name)' → " + (study.alphas.map { ($0 + [study.name + "'"]).joined(separator: " ") } + ["ε"]).joined(separator: " | "))
    }

    private func chip(_ piece: Piece, moved: Bool, zoom: CGFloat) -> some View {
        let text = moved ? piece.later ?? piece.text : piece.text
        let color: Color = switch piece.role {
        case .alpha where step >= 1: TokenPalette.number
        case .beta where step >= 1: TokenPalette.identifier
        case .plain: Theme.secondary
        case .head, .recursion: TokenPalette.nonterminal
        case .alpha, .beta: Theme.text
        }
        let named = step >= 1 && (piece.role == .beta || piece.id.hasPrefix("alpha") && piece.id.hasSuffix("0"))
        return Text(text)
            .font(.system(size: 16 * zoom, weight: .semibold, design: .monospaced))
            .foregroundStyle(color)
            .frame(width: Self.width(text) * zoom, height: 28 * zoom)
            .background {
                if piece.role != .plain {
                    RoundedRectangle(cornerRadius: 7 * zoom, style: .continuous).fill(color.opacity(piece.role == .head ? 0 : 0.14))
                    if piece.role == .recursion {
                        RoundedRectangle(cornerRadius: 7 * zoom, style: .continuous).strokeBorder(color, style: StrokeStyle(lineWidth: 1.4 * zoom, dash: [4 * zoom, 3 * zoom]))
                    }
                }
            }
            .overlay(alignment: .top) {
                Text(piece.role == .beta ? "β" : "α")
                    .font(.system(size: 12.5 * zoom, weight: .bold))
                    .foregroundStyle(color)
                    .offset(y: -15 * zoom)
                    .opacity(named ? 1 : 0)
            }
            .fixedSize()
    }
}
