import Foundation

/// A shape in the drawing, as `draw.ts` describes it. It comes from JavaScript and only reaches the
/// screen and the SVG after `isValid`: no number that isn't a real coordinate gets past here.
package struct Mark: Decodable, Equatable, Sendable {
    package enum Kind: String, Decodable, Sendable { case line, area, dot, text }

    /// What a click selects: a vertex or a face of a part, or a place on the globe.
    package struct Pick: Decodable, Equatable, Sendable {
        package enum Kind: String, Decodable, Sendable { case vertex, face, site }
        package let kind: Kind
        package let part: Int
        package let index: Int
    }

    package let kind: Kind
    package let points: [[Double]]
    package let stroke: UInt32?
    package let fill: UInt32?
    package let width: Double?
    package let radius: Double?
    package let text: String?
    /// Where the text rests on the point: 0 starts at it, 1 is centered, 2 ends at it.
    package let anchor: Int?
    package let dashed: Bool?
    package let pick: Pick?

    package var isValid: Bool {
        let count: ClosedRange<Int> = switch kind {
        case .line: 2...512
        case .area: 3...512
        case .dot, .text: 1...1
        }
        return count.contains(points.count)
            && points.allSatisfy { $0.count == 2 && $0.allSatisfy { $0.isFinite && abs($0) < 100_000 } }
            && (0...500).contains(radius ?? 0) && (0...30).contains(width ?? 0)
            && (stroke ?? 0) <= 0xffffff && (fill ?? 0) <= 0xffffff && (0...2).contains(anchor ?? 0)
            && (kind != .text || text != nil) && Self.isPlain(text ?? "", limit: 120)
            && (pick.map { (0...40).contains($0.part) && (0...2000).contains($0.index) } ?? true)
    }

    /// The same stroke, apart from what's lost in rounding: `g * (π / 180)` and `(g * π) / 180`
    /// differ in the last digit, and the drawing is the same. A hundredth of a point can't be seen.
    func looksLike(_ other: Mark) -> Bool {
        func close(_ a: Double?, _ b: Double?) -> Bool { a == b || abs((a ?? .infinity) - (b ?? .infinity)) < 0.01 }
        func close(_ a: UInt32?, _ b: UInt32?) -> Bool {
            guard let a, let b else { return a == b }
            return [0, 8, 16].allSatisfy { abs(Int(a >> $0 & 0xff) - Int(b >> $0 & 0xff)) <= 1 }
        }
        return kind == other.kind && text == other.text && anchor == other.anchor && dashed == other.dashed && pick == other.pick
            && close(stroke, other.stroke) && close(fill, other.fill) && close(width, other.width) && close(radius, other.radius)
            && points.count == other.points.count
            && zip(points, other.points).allSatisfy { close($0[0], $1[0]) && close($0[1], $1[1]) }
    }

    static func isPlain(_ text: String, limit: Int) -> Bool {
        text.count <= limit && text.unicodeScalars.allSatisfy { $0.value >= 32 && $0.value < 0xfffe }
    }

    func svg(paper: UInt32) -> String {
        func hex(_ color: UInt32?) -> String { color.map { String(format: "#%06x", $0) } ?? "none" }
        func number(_ value: Double) -> String { String(format: "%.2f", value) }
        let list = points.map { number($0[0]) + "," + number($0[1]) }.joined(separator: " ")
        let stroked = "stroke=\"\(hex(stroke))\" stroke-width=\"\(number(width ?? 1))\"" + (dashed == true ? " stroke-dasharray=\"5 4\"" : "")
        switch kind {
        case .line:
            return "<polyline points=\"\(list)\" fill=\"none\" \(stroked)/>"
        case .area:
            return "<polygon points=\"\(list)\" fill=\"\(hex(fill))\" \(stroked)/>"
        case .dot:
            return "<circle cx=\"\(number(points[0][0]))\" cy=\"\(number(points[0][1]))\" r=\"\(number(radius ?? 3))\" fill=\"\(hex(fill))\" \(stroked)/>"
        case .text:
            let safe = (text ?? "")
                .replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
            let place = "x=\"\(number(points[0][0]))\" y=\"\(number(points[0][1] + 4.5))\" text-anchor=\"\(["start", "middle", "end"][anchor ?? 0])\""
            // Twice: the outline in the paper color underneath keeps the letter readable over the drawing.
            return "<text \(place) fill=\"none\" stroke=\"\(hex(paper))\" stroke-width=\"3\">\(safe)</text>\n"
                + "<text \(place) fill=\"\(hex(fill))\">\(safe)</text>"
        }
    }
}

/// A line of the calculations: what was computed and what it came to. `focus` marks the chosen point's.
package struct TraceRow: Decodable, Equatable, Sendable {
    package let label: String
    package let value: String
    package let focus: Bool?
}

/// A transformation along a point's path: Local, World, Camera, Projection, Screen, Panel.
package struct TraceSection: Decodable, Equatable, Sendable {
    package let title: String
    package let rows: [TraceRow]
}

/// The first calculation in which the learner's pieces and the reference ones gave different values.
package struct Divergence: Equatable, Sendable {
    package let section: String
    package let label: String
    package let mine: String
    package let expected: String
}

/// A frame: the shapes, in the order they're painted, and the calculations that go with it.
package struct Drawing: Decodable, Equatable, Sendable {
    package let paper: UInt32
    package let shapes: [Mark]
    package let trace: [TraceSection]

    package var isValid: Bool {
        paper <= 0xffffff && shapes.count <= 6000 && shapes.allSatisfy(\.isValid)
            && trace.count <= 40 && trace.allSatisfy { section in
                Mark.isPlain(section.title, limit: 120) && section.rows.count <= 80
                    && section.rows.allSatisfy { Mark.isPlain($0.label, limit: 200) && Mark.isPlain($0.value, limit: 600) }
            }
    }

    /// This frame's shapes that the other one lacks. With this one being the reference, it's what's
    /// missing in the learner's drawing: the overlay shows only that, and disappears when the two
    /// match.
    package func shapes(missingFrom other: Drawing) -> [Mark] {
        shapes.filter { mark in mark.kind != .text && !other.shapes.contains { $0.looksLike(mark) } }
    }

    /// The same shapes, in the same painting order.
    package func looksLike(_ other: Drawing) -> Bool {
        shapes.count == other.shapes.count && zip(shapes, other.shapes).allSatisfy { $0.looksLike($1) }
    }

    /// At which transformation this frame, made with the learner's pieces, departs from the
    /// reference one. The calculations come in the order of the point's path, so the first
    /// difference points to the piece.
    package func firstDivergence(from expected: Drawing) -> Divergence? {
        for (mine, reference) in zip(trace, expected.trace) {
            guard mine.title == reference.title else {
                return Divergence(section: reference.title, label: "", mine: mine.title, expected: reference.title)
            }
            for (row, other) in zip(mine.rows, reference.rows) where row.value != other.value || row.label != other.label {
                return Divergence(section: mine.title, label: other.label, mine: row.value, expected: other.value)
            }
            if mine.rows.count != reference.rows.count {
                let extra = (mine.rows.count > reference.rows.count ? mine.rows : reference.rows)[min(mine.rows.count, reference.rows.count)]
                return Divergence(section: mine.title, label: extra.label,
                                  mine: mine.rows.count > reference.rows.count ? extra.value : "—",
                                  expected: mine.rows.count > reference.rows.count ? "—" : extra.value)
            }
        }
        if trace.count != expected.trace.count {
            let index = min(trace.count, expected.trace.count)
            let mine = index < trace.count ? trace[index].title : nil
            let reference = index < expected.trace.count ? expected.trace[index].title : nil
            return Divergence(section: reference ?? mine ?? "", label: "", mine: mine ?? "—", expected: reference ?? "—")
        }
        return nil
    }

    /// The frame as an SVG file that opens on its own in any browser.
    package var svg: String {
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 640 400" width="1280" height="800" \
        font-family="-apple-system, Helvetica, Arial, sans-serif" font-size="13" stroke-linejoin="round" stroke-linecap="round">
        <rect width="640" height="400" fill="\(String(format: "#%06x", paper))"/>
        \(shapes.map { $0.svg(paper: paper) }.joined(separator: "\n"))
        </svg>

        """
    }
}
