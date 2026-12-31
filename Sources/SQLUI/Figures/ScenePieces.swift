import LearnUI
import SwiftUI

// Pieces of the scenes in which each thing has a computed place, and moves from one place to
// another between steps.

/// The link between two pieces of a scene; the ends move along with them. It leaves and arrives
/// vertically, or horizontally with `sideways`.
struct Tie: Shape {
    var from: CGPoint
    var to: CGPoint
    var sideways = false

    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData> {
        get { .init(from.animatableData, to.animatableData) }
        set { from.animatableData = newValue.first; to.animatableData = newValue.second }
    }

    func path(in _: CGRect) -> Path {
        Path { path in
            path.move(to: from)
            if sideways {
                let middle = (from.x + to.x) / 2
                path.addCurve(to: to, control1: CGPoint(x: middle, y: from.y), control2: CGPoint(x: middle, y: to.y))
            } else {
                let middle = (from.y + to.y) / 2
                path.addCurve(to: to, control1: CGPoint(x: from.x, y: middle), control2: CGPoint(x: to.x, y: middle))
            }
        }
    }
}

/// A table row, a key or a number inside a scene.
struct SceneCell: View {
    /// - lit: it's the one the step talks about. - ghost: no longer here, or not arrived yet.
    enum Look { case plain, lit, ghost }
    @Environment(\.textScale) private var scale
    let text: String
    var tint = TokenPalette.identifier
    var look = Look.plain

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        Text(verbatim: text)
            .font(.system(size: max(11 * scale.figureScale, Theme.minimumSize), weight: look == .lit ? .bold : .medium, design: .monospaced))
            .foregroundStyle(look == .ghost ? Theme.tertiary : Theme.text)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(tint.opacity(look == .lit ? 0.38 : look == .ghost ? 0 : 0.14), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(look == .lit ? 1 : look == .ghost ? 0.3 : 0.45),
                                        style: StrokeStyle(lineWidth: look == .lit ? 1.5 : 1, dash: look == .ghost ? [3, 2.5] : [])))
    }
}

extension View {
    /// Places the shape in a rectangle of the scene, measured from the top corner.
    func framed(_ rect: CGRect, alignment: Alignment = .center) -> some View {
        frame(width: rect.width, height: rect.height, alignment: alignment)
            .position(x: rect.midX, y: rect.midY)
    }
}

/// An on/off toggle with the name of what it turns on, in the color it has in the scene.
struct FlagChip: View {
    @Environment(\.textScale) private var scale
    let name: String
    @Binding var isOn: Bool
    var tint = TokenPalette.identifier

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        Button { isOn.toggle() } label: {
            HStack(spacing: 5) {
                Image(systemName: isOn ? "checkmark.square.fill" : "square").foregroundStyle(isOn ? tint : Theme.tertiary)
                Text(verbatim: name).foregroundStyle(isOn ? Theme.text : Theme.secondary)
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
            .lineLimit(1)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(tint.opacity(isOn ? 0.16 : 0), in: shape)
            .overlay(shape.strokeBorder(isOn ? tint.opacity(0.55) : Theme.hairline))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(isOn ? "1" : "0")
    }
}
