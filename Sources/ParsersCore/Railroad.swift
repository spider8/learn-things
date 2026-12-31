import CoreGraphics
import Foundation
import LearnCore

/// A drawing step. `turn` is a quarter circle to `to`, which starts in the direction the stroke was
/// coming (horizontal or vertical) and ends in the other one.
public enum RailroadStep: Hashable, Sendable {
    case move(CGPoint)
    case line(CGPoint)
    case turn(corner: CGPoint, to: CGPoint)
}

public struct RailroadBox: Hashable, Sendable {
    public enum Kind: Sendable { case terminal, nonterminal, special }
    public let kind: Kind
    public let label: String
    public let rect: CGRect
}

/// A syntax diagram ready to draw.
public struct RailroadDiagram: Sendable {
    public let size: CGSize
    public let strokes: [[RailroadStep]]
    public let boxes: [RailroadBox]
    /// Arrows showing the return direction of repetitions.
    public let arrows: [[CGPoint]]
}

/// Builds syntax diagrams with the same drawing as the playground: rounded boxes for terminals,
/// rectangles for nonterminals, rails with fixed-radius curves.
public enum Railroad {
    static let radius: CGFloat = 10
    static let boxHeight: CGFloat = 26
    static let lineHeight: CGFloat = 15
    static let verticalSpace: CGFloat = 10
    static let paddingX: CGFloat = 11
    static let gap: CGFloat = 12
    /// Width of a character in the 12 pt monospaced font.
    public static let charWidth: CGFloat = 7.3

    /// Breaks into lines what goes past `maxWidth`, also inside alternatives, optionals and
    /// repetitions. Only a name or terminal bigger than the space still comes out wider.
    public static func diagram(for expr: GrammarExpr, maxWidth: CGFloat = 640) -> RailroadDiagram {
        let ml: CGFloat = 20, mr: CGFloat = 20, mt: CGFloat = 10, mb: CGFloat = 12
        let limit = maxWidth - ml - mr
        // In the whole rule the last line may come out below, without going back to the entry height.
        let layout = if case .sequence(let items) = expr, node(expr).width > limit {
            wrap(items, limit: limit - 2 * radius)
        } else {
            node(expr, limit: limit)
        }
        var out = Canvas()
        let x = ml, y = mt + layout.up, ye = y + layout.exitY
        // Start: two bars and the entry rail.
        out.stroke([.move(CGPoint(x: x - 12, y: y - 7)), .line(CGPoint(x: x - 12, y: y + 7))])
        out.stroke([.move(CGPoint(x: x - 7, y: y - 7)), .line(CGPoint(x: x - 7, y: y + 7))])
        out.stroke([.move(CGPoint(x: x - 7, y: y)), .line(CGPoint(x: x, y: y))])
        layout.draw(&out, x, y)
        let xe = x + layout.width
        out.stroke([.move(CGPoint(x: xe, y: ye)), .line(CGPoint(x: xe + 7, y: ye))])
        out.stroke([.move(CGPoint(x: xe + 7, y: ye - 7)), .line(CGPoint(x: xe + 7, y: ye + 7))])
        out.stroke([.move(CGPoint(x: xe + 12, y: ye - 7)), .line(CGPoint(x: xe + 12, y: ye + 7))])
        return RailroadDiagram(
            size: CGSize(width: ml + layout.width + mr, height: mt + layout.up + layout.down + mb),
            strokes: out.strokes, boxes: out.boxes, arrows: out.arrows
        )
    }

    // MARK: Layout

    struct Canvas {
        var strokes: [[RailroadStep]] = []
        var boxes: [RailroadBox] = []
        var arrows: [[CGPoint]] = []
        mutating func stroke(_ s: [RailroadStep]) { strokes.append(s) }
    }

    /// A path with curves: each curve alternates between leaving horizontally and vertically.
    struct Pen {
        var steps: [RailroadStep] = []
        var at: CGPoint
        var horizontal = true

        init(_ p: CGPoint) { at = p; steps = [.move(p)] }

        mutating func h(_ x: CGFloat) { at = CGPoint(x: x, y: at.y); steps.append(.line(at)); horizontal = true }
        mutating func v(_ y: CGFloat) { at = CGPoint(x: at.x, y: y); steps.append(.line(at)); horizontal = false }
        mutating func arc(_ dx: CGFloat, _ dy: CGFloat) {
            let to = CGPoint(x: at.x + dx, y: at.y + dy)
            let corner = horizontal ? CGPoint(x: to.x, y: at.y) : CGPoint(x: at.x, y: to.y)
            steps.append(.turn(corner: corner, to: to))
            at = to
            horizontal.toggle()
        }
    }

    struct Node {
        var width: CGFloat
        var up: CGFloat
        var down: CGFloat
        var exitY: CGFloat = 0
        var draw: (inout Canvas, CGFloat, CGFloat) -> Void
    }

    static func node(_ e: GrammarExpr, limit: CGFloat = .infinity) -> Node {
        let whole: Node = switch e {
        case .terminal(let t): box(.terminal, t == " " ? "␣" : t)
        case .range(let a, let b): box(.terminal, a + "–" + b)
        case .nonterminal(let n): box(.nonterminal, n)
        case .special(let t): box(.special, t)
        case .sequence(let items): sequence(pieces(items).map { node($0) })
        case .choice(let items): choice(items.map { node($0) })
        case .optional(let item): optional(node(item))
        case .repetition(let item): optional(more(node(item)))
        }
        guard whole.width > limit else { return whole }
        return switch e {
        case .terminal, .range, .nonterminal: whole
        case .special(let t): box(.special, lines(of: t, limit: limit))
        case .sequence(let items): rising(wrap(items, limit: limit - 5 * radius))
        case .choice(let items): choice(items.map { node($0, limit: limit - 4 * radius) })
        case .optional(let item): optional(node(item, limit: limit - 4 * radius))
        case .repetition(let item): optional(more(node(item, limit: limit - 6 * radius)))
        }
    }

    /// A sequence item, or the list `x { "," x }`: a single loop, with the separator on the way
    /// back. Drawing `x` twice would double the width.
    enum Piece {
        case one(GrammarExpr)
        case list(GrammarExpr, separator: GrammarExpr)
    }

    static func pieces(_ items: [GrammarExpr]) -> [Piece] {
        var out: [Piece] = []
        for item in items {
            if case .one(let before)? = out.last, case .repetition(.sequence(let again)) = item,
               again.count == 2, again[1] == before {
                out[out.count - 1] = .list(before, separator: again[0])
            } else {
                out.append(.one(item))
            }
        }
        return out
    }

    static func node(_ piece: Piece, limit: CGFloat = .infinity) -> Node {
        switch piece {
        case .one(let expr): node(expr, limit: limit)
        case .list(let expr, let separator): more(node(expr, limit: limit - 2 * radius), back: node(separator))
        }
    }

    /// A sequence in lines of up to `limit`, one below the other.
    static func wrap(_ items: [GrammarExpr], limit: CGFloat) -> Node {
        var rows: [[Node]] = [[]]
        var width: CGFloat = 0
        for part in pieces(items).map({ node($0, limit: limit) }) {
            if let row = rows.last, !row.isEmpty, width + gap + part.width <= limit {
                rows[rows.count - 1].append(part)
                width += gap + part.width
            } else {
                if rows[rows.count - 1].isEmpty { rows.removeLast() }
                rows.append([part])
                width = part.width
            }
        }
        return rows.count > 1 ? stack(rows.map(sequence)) : sequence(rows[0])
    }

    /// Inside another piece the rail leaves at the height it entered: one that leaves below goes up
    /// on the right.
    static func rising(_ item: Node) -> Node {
        guard item.exitY > 0 else { return item }
        let r = radius
        return Node(width: item.width + 3 * r, up: item.up, down: item.down) { c, x, y in
            item.draw(&c, x, y)
            var p = Pen(CGPoint(x: x + item.width, y: y + item.exitY))
            p.h(x + item.width + r); p.arc(r, -r); p.v(y + r); p.arc(r, -r)
            c.stroke(p.steps)
        }
    }

    static func lines(of text: String, limit: CGFloat) -> String {
        let columns = Int((limit - 2 * paddingX) / charWidth)
        var lines = [""]
        for word in text.split(separator: " ") {
            if lines[lines.count - 1].isEmpty {
                lines[lines.count - 1] = String(word)
            } else if lines[lines.count - 1].count + 1 + word.count <= columns {
                lines[lines.count - 1] += " " + word
            } else {
                lines.append(String(word))
            }
        }
        return lines.joined(separator: "\n")
    }

    static func box(_ kind: RailroadBox.Kind, _ label: String) -> Node {
        let lines = label.split(separator: "\n", omittingEmptySubsequences: false)
        let w = max((CGFloat(lines.map(\.count).max() ?? 0) * charWidth + 2 * paddingX).rounded(), 28)
        let h = boxHeight + lineHeight * CGFloat(lines.count - 1)
        return Node(width: w, up: h / 2, down: h / 2) { c, x, y in
            c.boxes.append(RailroadBox(kind: kind, label: label, rect: CGRect(x: x, y: y - h / 2, width: w, height: h)))
        }
    }

    static func sequence(_ items: [Node]) -> Node {
        guard !items.isEmpty else { return Node(width: 0, up: 0, down: 0) { _, _, _ in } }
        let w = items.reduce(0) { $0 + $1.width } + gap * CGFloat(items.count - 1)
        return Node(width: w, up: items.map(\.up).max()!, down: items.map(\.down).max()!) { c, x, y in
            var cx = x
            for (k, item) in items.enumerated() {
                if k > 0 {
                    c.stroke([.move(CGPoint(x: cx, y: y)), .line(CGPoint(x: cx + gap, y: y))])
                    cx += gap
                }
                item.draw(&c, cx, y)
                cx += item.width
            }
        }
    }

    static func choice(_ items: [Node]) -> Node {
        let r = radius
        let inner = items.map(\.width).max() ?? 0
        let w = inner + 4 * r
        var ys: [CGFloat] = [0]
        for k in items.indices.dropFirst() {
            ys.append(ys[k - 1] + max(2 * r, items[k - 1].down + verticalSpace + items[k].up))
        }
        return Node(width: w, up: items[0].up, down: ys.last! + items.last!.down) { c, x, y in
            for (k, item) in items.enumerated() {
                let yk = y + ys[k]
                if k == 0 {
                    c.stroke([.move(CGPoint(x: x, y: y)), .line(CGPoint(x: x + 2 * r, y: y))])
                    item.draw(&c, x + 2 * r, y)
                    c.stroke([.move(CGPoint(x: x + 2 * r + item.width, y: y)), .line(CGPoint(x: x + w, y: y))])
                } else {
                    var left = Pen(CGPoint(x: x, y: y))
                    left.arc(r, r); left.v(yk - r); left.arc(r, r)
                    c.stroke(left.steps)
                    item.draw(&c, x + 2 * r, yk)
                    var right = Pen(CGPoint(x: x + 2 * r + item.width, y: yk))
                    right.h(x + w - 2 * r); right.arc(r, -r); right.v(y + r); right.arc(r, -r)
                    c.stroke(right.steps)
                }
            }
        }
    }

    static func optional(_ item: Node) -> Node {
        let r = radius
        let w = item.width + 4 * r
        let d = max(2 * r, item.up + verticalSpace)
        return Node(width: w, up: d, down: item.down) { c, x, y in
            let yb = y - d
            var p = Pen(CGPoint(x: x, y: y))
            p.arc(r, -r); p.v(yb + r); p.arc(r, -r); p.h(x + w - 2 * r); p.arc(r, r); p.v(y - r); p.arc(r, r)
            c.stroke(p.steps)
            c.stroke([.move(CGPoint(x: x, y: y)), .line(CGPoint(x: x + 2 * r, y: y))])
            item.draw(&c, x + 2 * r, y)
            c.stroke([.move(CGPoint(x: x + 2 * r + item.width, y: y)), .line(CGPoint(x: x + w, y: y))])
        }
    }

    /// `back` is what is read on the way back, to the right of the arrow.
    static func more(_ item: Node, back: Node? = nil) -> Node {
        let r = radius
        let arrowSpace: CGFloat = 20
        let inner = max(item.width, (back?.width ?? 0) + (back == nil ? 0 : arrowSpace))
        let w = inner + 2 * r
        let d = max(2 * r, item.down + verticalSpace + (back?.up ?? 0))
        return Node(width: w, up: item.up, down: d + (back?.down ?? 0)) { c, x, y in
            let yl = y + d, xe = x + r + inner
            let xb = x + r + (inner + arrowSpace - (back?.width ?? 0)) / 2
            let ax = back == nil ? x + r + inner / 2 : (x + r + xb) / 2
            c.stroke([.move(CGPoint(x: x, y: y)), .line(CGPoint(x: x + r, y: y))])
            item.draw(&c, x + r, y)
            c.stroke([.move(CGPoint(x: x + r + item.width, y: y)), .line(CGPoint(x: x + w, y: y))])
            var p = Pen(CGPoint(x: xe, y: y))
            p.arc(r, r); p.v(yl - r); p.arc(-r, r)
            if let back {
                p.h(xb + back.width)
                c.stroke(p.steps)
                back.draw(&c, xb, yl)
                p = Pen(CGPoint(x: xb, y: yl))
            }
            p.h(x + r); p.arc(-r, -r); p.v(y + r); p.arc(r, -r)
            c.stroke(p.steps)
            c.arrows.append([CGPoint(x: ax + 3, y: yl - 4), CGPoint(x: ax - 2, y: yl), CGPoint(x: ax + 3, y: yl + 4)])
        }
    }

    static func stack(_ rows: [Node]) -> Node {
        let r = radius
        let inner = rows.map(\.width).max() ?? 0
        let w = inner + 2 * r
        var ys: [CGFloat] = [0], ms: [CGFloat] = []
        for k in rows.indices.dropFirst() {
            ms.append(ys[k - 1] + max(2 * r, rows[k - 1].down + verticalSpace))
            ys.append(ms[k - 1] + max(2 * r, rows[k].up + verticalSpace))
        }
        return Node(width: w, up: rows[0].up, down: ys.last! + rows.last!.down, exitY: ys.last!) { c, x, y in
            c.stroke([.move(CGPoint(x: x, y: y)), .line(CGPoint(x: x + r, y: y))])
            for (k, row) in rows.enumerated() {
                let yk = y + ys[k]
                row.draw(&c, x + r, yk)
                if k < rows.count - 1 {
                    let ym = y + ms[k], yn = y + ys[k + 1]
                    var p = Pen(CGPoint(x: x + r + row.width, y: yk))
                    p.h(x + r + inner); p.arc(r, r); p.v(ym - r); p.arc(-r, r); p.h(x + r); p.arc(-r, r); p.v(yn - r); p.arc(r, r)
                    c.stroke(p.steps)
                } else {
                    c.stroke([.move(CGPoint(x: x + r + row.width, y: yk)), .line(CGPoint(x: x + w, y: yk))])
                }
            }
        }
    }
}
