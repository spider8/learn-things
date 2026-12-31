// Measures the guides' SVG figures with the real font and lists what doesn't fit: text that goes
// past the box or the figure, text cut by a line and two texts one over the other.
//   swiftc -O tools/figures/check.swift -o /tmp/figures && /tmp/figures Resources/sql/en/guide.json …
import AppKit

struct Label { let text: String; let box: CGRect; let anchor: CGPoint; let own: CGRect?; let behind: Int }

func numbers(_ s: String) -> [CGFloat] {
    s.matches(of: #/-?\d*\.?\d+(?:e-?\d+)?/#).compactMap { Double($0.output).map { CGFloat($0) } }
}

func mix(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
    CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
}

/// The points a path goes through: straight lines, H, V and the curves in twelve segments.
func trace(_ d: String) -> [[CGPoint]] {
    var strokes: [[CGPoint]] = [], at = CGPoint.zero
    for match in d.matches(of: #/([MLHVCQSTAZmlhvcqstaz])([^MLHVCQSTAZmlhvcqstaz]*)/#) {
        let n = numbers(String(match.output.2)), command = String(match.output.1)
        let relative = command == command.lowercased()
        func p(_ i: Int) -> CGPoint { CGPoint(x: n[i] + (relative ? at.x : 0), y: n[i + 1] + (relative ? at.y : 0)) }
        func add(_ point: CGPoint) { strokes[strokes.count - 1].append(point); at = point }
        switch command.uppercased() {
        case "M":
            at = p(0); strokes.append([at])
            for i in stride(from: 2, to: n.count - 1, by: 2) { add(p(i)) }
        case "L": for i in stride(from: 0, to: n.count - 1, by: 2) { add(p(i)) }
        case "H": for x in n { add(CGPoint(x: x + (relative ? at.x : 0), y: at.y)) }
        case "V": for y in n { add(CGPoint(x: at.x, y: y + (relative ? at.y : 0))) }
        case "C", "Q":
            let size = command.uppercased() == "C" ? 6 : 4
            for i in stride(from: 0, to: n.count - size + 1, by: size) {
                let from = at, points = stride(from: i, to: i + size, by: 2).map(p)
                for step in 1...12 {
                    let t = CGFloat(step) / 12
                    var level = [from] + points
                    while level.count > 1 { level = zip(level, level.dropFirst()).map { mix($0, $1, t) } }
                    add(level[0])
                }
            }
        case "Z": if let first = strokes.last?.first { add(first) }
        default: break
        }
    }
    return strokes
}

func crosses(_ a: CGPoint, _ b: CGPoint, _ box: CGRect) -> Bool {
    (0...100).contains(where: { box.contains(mix(a, b, CGFloat($0) / 100)) })
}

func check(_ svg: String) throws -> [String] {
    let root = try XMLDocument(xmlString: svg).rootElement()!
    func value(_ e: XMLElement, _ name: String) -> CGFloat { CGFloat(Double(e.attribute(forName: name)?.stringValue ?? "") ?? 0) }
    let view = numbers(root.attribute(forName: "viewBox")!.stringValue!)
    var rects: [CGRect] = [], labels: [Label] = [], strokes: [[CGPoint]] = [], painted: [(box: CGRect, strokes: Int)] = []
    func walk(_ e: XMLElement, _ inherited: [String: String]) {
        var style = inherited
        for key in ["font-family", "font-size", "font-weight", "text-anchor"] {
            if let own = e.attribute(forName: key)?.stringValue { style[key] = own }
        }
        switch e.name {
        case "rect":
            let box = CGRect(x: value(e, "x"), y: value(e, "y"), width: value(e, "width"), height: value(e, "height"))
            rects.append(box)
            painted.append((box, strokes.count))
        case "line": strokes.append([CGPoint(x: value(e, "x1"), y: value(e, "y1")), CGPoint(x: value(e, "x2"), y: value(e, "y2"))])
        case "path": if e.attribute(forName: "stroke") != nil { strokes += trace(e.attribute(forName: "d")!.stringValue!) }
        case "text":
            let size = CGFloat(Double(style["font-size"] ?? "") ?? 12), bold = ["bold", "600", "700"].contains(style["font-weight"] ?? "")
            let mono = (style["font-family"] ?? "").contains("Menlo")
            let font = mono ? NSFont(name: bold ? "Menlo-Bold" : "Menlo", size: size)! : NSFont(name: bold ? "Helvetica-Bold" : "Helvetica", size: size)!
            let text = e.stringValue ?? "", width = (text as NSString).size(withAttributes: [.font: font]).width
            let x = value(e, "x"), y = value(e, "y")
            let left = style["text-anchor"] == "middle" ? x - width / 2 : style["text-anchor"] == "end" ? x - width : x
            let anchor = CGPoint(x: x, y: y - size * 0.3)
            let own = painted.filter { $0.box.contains(anchor) }.min { $0.box.width * $0.box.height < $1.box.width * $1.box.height }
            labels.append(Label(text: text, box: CGRect(x: left, y: y - size * 0.74, width: width, height: size * 0.92), anchor: anchor, own: own?.box, behind: own?.strokes ?? 0))
        default: break
        }
        for child in e.children ?? [] { if let child = child as? XMLElement { walk(child, style) } }
    }
    walk(root, [:])

    var found: [String] = []
    let frame = CGRect(x: view[0], y: view[1], width: view[2], height: view[3])
    for (i, label) in labels.enumerated() {
        if !frame.insetBy(dx: 1, dy: 1).contains(label.box) { found.append("outside the figure: \(label.text) (up to \(Int(label.box.maxX)) of \(Int(frame.maxX)))") }
        if let own = label.own,
           label.box.minX < own.minX + 3 || label.box.maxX > own.maxX - 3 {
            found.append("past the box: \(label.text) (\(Int(label.box.width)) in \(Int(own.width)))")
        }
        let core = label.box.insetBy(dx: 0, dy: 1)
        // A stroke painted before the text's box passes behind it.
        for stroke in strokes[label.behind...] where zip(stroke, stroke.dropFirst()).contains(where: { crosses($0, $1, core) }) {
            found.append("line on top: \(label.text)")
            break
        }
        for rect in rects where !rect.contains(label.anchor) && rect.insetBy(dx: 1, dy: 1).intersects(core) { found.append("entra numa caixa vizinha: \(label.text)"); break }
        for other in labels[(i + 1)...] where other.box.insetBy(dx: 1, dy: 1).intersects(core) { found.append("one over the other: \(label.text) / \(other.text)") }
    }
    return found
}

var figures: [String] = []
func collect(_ value: Any) {
    if let text = value as? String, text.hasPrefix("<svg") { figures.append(text) }
    if let list = value as? [Any] { list.forEach(collect) }
    if let object = value as? [String: Any] { object.sorted { $0.key < $1.key }.forEach { collect($0.value) } }
}

var total = 0
for path in CommandLine.arguments.dropFirst() {
    figures = []
    collect(try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: path))))
    for (i, svg) in figures.enumerated() {
        let found = try check(svg)
        total += found.count
        if !found.isEmpty { print("\(path) · figure \(i + 1)\n  " + found.joined(separator: "\n  ")) }
    }
    print("\(path): \(figures.count) figuras")
}
exit(total == 0 ? 0 : 1)
