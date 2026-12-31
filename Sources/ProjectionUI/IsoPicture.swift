import LearnCore
import LearnUI
import SwiftUI

/// The colors of the three world axes, the same as in the lab.
enum AxisPalette {
    static let x = Color.adaptive(dark: 0x7f97ff, light: 0x3d5bd9)
    static let y = Color.adaptive(dark: 0x3ccfbb, light: 0x087a6c)
    static let z = Color.adaptive(dark: 0xff8168, light: 0xc23f25)
}

/// The drawing that goes with a step of the isometric tests: the arrows of the requested point,
/// where they end and where the learner's piece put the point. Underneath, the sum term by term,
/// and in which of the two calculations the first difference showed up.
struct IsoPicture: View {
    @Environment(\.textScale) private var scale
    let point: [Double]
    /// The pair the learner's piece returned, when it returned a pair.
    let actual: [Double]?
    let language: AppLanguage
    let width: CGFloat

    /// What the test saved in the step: the requested point and what the piece returned.
    static func seen(_ snapshot: JSONValue?) -> (point: [Double], value: [Double]?)? {
        guard let point = snapshot?["point"]?.array?.compactMap(\.number), point.count == 3 else { return nil }
        let value = snapshot?["value"]?.array?.compactMap(\.number)
        return (point, value?.count == 2 ? value : nil)
    }

    private var arrows: [(name: String, step: CGPoint, color: Color)] {
        let half = 3.0.squareRoot() / 2
        return [
            ("X", CGPoint(x: point[0] * half, y: point[0] / 2), AxisPalette.x),
            ("Y", CGPoint(x: -point[1] * half, y: point[1] / 2), AxisPalette.y),
            ("Z", CGPoint(x: 0, y: -point[2]), AxisPalette.z),
        ]
    }

    private var expected: CGPoint {
        arrows.reduce(.zero) { CGPoint(x: $0.x + $1.step.x, y: $0.y + $1.step.y) }
    }

    private func number(_ value: Double, signed: Bool = false) -> String {
        let rounded = (value * 100).rounded() / 100
        let text = abs(rounded).formatted(.number.locale(language.locale).precision(.fractionLength(0...2)))
        // Between two terms the sign is the operation, with a space; in a lone value, it's part of
        // the number.
        return (rounded < 0 ? (signed ? "− " : "−") : signed ? "+ " : "") + text
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Canvas { context, size in draw(&context, size) }
                .frame(width: width, height: 150)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius))
            let steps = arrows.map(\.step)
            Text("u = " + number(steps[0].x) + " " + number(steps[1].x, signed: true) + " = " + number(expected.x))
            Text("v = " + number(steps[0].y) + " " + number(steps[1].y, signed: true) + " " + number(steps[2].y, signed: true) + " = " + number(expected.y))
            if let actual, actual.count == 2, let verdict {
                Text(language.t("Your piece gave (", "A sua peça deu (") + number(actual[0]) + language.t(", ", "; ") + number(actual[1]) + "). " + verdict)
                    .foregroundStyle(Theme.fail).fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4).monospacedDigit())
        .frame(width: width, alignment: .leading)
    }

    /// The first of the two calculations that diverged: u before v, as the function computes them.
    private var verdict: String? {
        guard let actual, actual.count == 2 else { return nil }
        if abs(actual[0] - expected.x) > 1e-6 {
            return language.t("The first difference is in u: the sideways parts of X and Y have opposite signs.",
                              "A primeira diferença está em u: as partes de X e de Y para os lados têm sinais opostos.")
        }
        if abs(actual[1] - expected.y) > 1e-6 {
            return language.t("u is right; the first difference is in v: X and Y go down, Z goes up.",
                              "u está certo; a primeira diferença está em v: X e Y descem, Z sobe.")
        }
        return nil
    }

    private func draw(_ context: inout GraphicsContext, _ size: CGSize) {
        // The arrow chain and the learner's point, framed together with the same scale on both axes.
        var chain = [CGPoint.zero]
        for arrow in arrows { chain.append(CGPoint(x: chain.last!.x + arrow.step.x, y: chain.last!.y + arrow.step.y)) }
        let mine = actual.flatMap { $0.count == 2 && $0.allSatisfy(\.isFinite) ? CGPoint(x: $0[0], y: $0[1]) : nil }
        let all = chain + (mine.map { [$0] } ?? [])
        let xs = all.map(\.x), ys = all.map(\.y)
        let span = max(xs.max()! - xs.min()!, ys.max()! - ys.min()!, 1)
        let scale = min((size.width - 44) / max(xs.max()! - xs.min()!, 1), (size.height - 40) / max(ys.max()! - ys.min()!, 1), 220 / span)
        let middle = CGPoint(x: (xs.max()! + xs.min()!) / 2, y: (ys.max()! + ys.min()!) / 2)
        func place(_ p: CGPoint) -> CGPoint {
            CGPoint(x: size.width / 2 + (p.x - middle.x) * scale, y: size.height / 2 + (p.y - middle.y) * scale)
        }

        let heart = CGPoint(x: chain.map(\.x).reduce(0, +) / 4, y: chain.map(\.y).reduce(0, +) / 4)
        for (index, arrow) in arrows.enumerated() where hypot(arrow.step.x, arrow.step.y) > 0 {
            let from = place(chain[index]), to = place(chain[index + 1])
            var line = Path()
            line.move(to: from)
            line.addLine(to: to)
            context.stroke(line, with: .color(arrow.color), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            let angle = atan2(to.y - from.y, to.x - from.x)
            var head = Path()
            head.move(to: to)
            head.addLine(to: CGPoint(x: to.x - 9 * cos(angle - 0.45), y: to.y - 9 * sin(angle - 0.45)))
            head.addLine(to: CGPoint(x: to.x - 9 * cos(angle + 0.45), y: to.y - 9 * sin(angle + 0.45)))
            head.closeSubpath()
            context.fill(head, with: .color(arrow.color))
            // The name sits outside the chain: inside it would land on the neighboring arrow.
            let inner = place(heart)
            let normal = CGPoint(x: -sin(angle), y: cos(angle))
            let outward = normal.x * ((from.x + to.x) / 2 - inner.x) + normal.y * ((from.y + to.y) / 2 - inner.y) >= 0
            let side = outward ? normal : CGPoint(x: -normal.x, y: -normal.y)
            context.draw(Text(arrow.name).font(.caption.weight(.semibold)).foregroundStyle(arrow.color),
                         at: CGPoint(x: (from.x + to.x) / 2 + side.x * 13, y: (from.y + to.y) / 2 + side.y * 13))
        }
        let origin = place(.zero), end = place(expected)
        context.fill(Path(ellipseIn: CGRect(x: origin.x - 2.5, y: origin.y - 2.5, width: 5, height: 5)), with: .color(Theme.secondary))
        context.stroke(Path(ellipseIn: CGRect(x: end.x - 7, y: end.y - 7, width: 14, height: 14)), with: .color(Theme.pass), lineWidth: 2)
        if let mine {
            let at = place(mine)
            context.fill(Path(ellipseIn: CGRect(x: at.x - 4.5, y: at.y - 4.5, width: 9, height: 9)), with: .color(Theme.fail))
        }
    }
}
