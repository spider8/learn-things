import Foundation

/// Uma forma do desenho, como `draw.ts` a descreve. Vem do JavaScript e só chega à tela e ao SVG
/// depois de `isValid`: nenhum número que não seja uma coordenada de verdade passa daqui.
package struct Mark: Decodable, Equatable, Sendable {
    package enum Kind: String, Decodable, Sendable { case line, area, dot, text }

    /// O que o clique escolhe: um vértice ou uma face de uma peça, ou um lugar do globo.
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
    /// Onde o texto se apoia no ponto: 0 começa nele, 1 fica centrado, 2 termina nele.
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

    /// O mesmo traço, a menos do que se perde no arredondamento: `g * (π / 180)` e `(g * π) / 180`
    /// diferem na última casa, e o desenho é o mesmo. Um centésimo de ponto não se vê.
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
            // Duas vezes: o contorno na cor do papel por baixo mantém a letra legível sobre o desenho.
            return "<text \(place) fill=\"none\" stroke=\"\(hex(paper))\" stroke-width=\"3\">\(safe)</text>\n"
                + "<text \(place) fill=\"\(hex(fill))\">\(safe)</text>"
        }
    }
}

/// Uma linha das contas: o que foi calculado e quanto deu. `focus` marca a do ponto escolhido.
package struct TraceRow: Decodable, Equatable, Sendable {
    package let label: String
    package let value: String
    package let focus: Bool?
}

/// Uma transformação do caminho de um ponto: Local, Mundo, Câmera, Projeção, Tela, Painel.
package struct TraceSection: Decodable, Equatable, Sendable {
    package let title: String
    package let rows: [TraceRow]
}

/// A primeira conta em que as peças do aluno e as de referência deram valores diferentes.
package struct Divergence: Equatable, Sendable {
    package let section: String
    package let label: String
    package let mine: String
    package let expected: String
}

/// Um quadro: as formas, na ordem em que são pintadas, e as contas que o acompanham.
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

    /// As formas deste quadro que o outro não tem. Com este sendo o de referência, é o que falta
    /// no desenho do aluno: a sobreposição mostra só isso, e some quando os dois batem.
    package func shapes(missingFrom other: Drawing) -> [Mark] {
        shapes.filter { mark in mark.kind != .text && !other.shapes.contains { $0.looksLike(mark) } }
    }

    /// As mesmas formas, na mesma ordem de pintura.
    package func looksLike(_ other: Drawing) -> Bool {
        shapes.count == other.shapes.count && zip(shapes, other.shapes).allSatisfy { $0.looksLike($1) }
    }

    /// Em que transformação este quadro, feito com as peças do aluno, se afasta do de referência.
    /// As contas vêm na ordem do caminho do ponto, então a primeira diferença aponta a peça.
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

    /// O quadro como um arquivo SVG que abre sozinho em qualquer navegador.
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
