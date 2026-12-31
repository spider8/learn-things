import LearnUI
import SwiftUI

/// A slider that only stops at measured values, with the name and value written above it.
struct StopSlider: View {
    @Environment(\.textScale) private var scale
    let name: String
    let value: String
    @Binding var stop: Int
    let count: Int

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                Text(name).foregroundStyle(Theme.secondary)
                Text(value).fontWeight(.semibold).monospacedDigit()
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            Slider(value: Binding(get: { Double(stop) }, set: { stop = Int($0.rounded()) }), in: 0...Double(max(1, count - 1)), step: 1)
                .labelsHidden()
                .figureControls()
                .frame(maxWidth: 360)
                .spoken(name, value) { up in stop = min(max(stop + (up ? 1 : -1), 0), max(1, count - 1)) }
        }
    }
}

extension View {
    /// A `Slider`'s value is the position, "3" instead of "10.000 clientes", and the text only goes
    /// into the description, which not every reader uses. In its place there's a plus and minus
    /// control, which has the text as its value.
    func spoken(_ name: String, _ value: String, move: @escaping (_ up: Bool) -> Void) -> some View {
        accessibilityRepresentation {
            Stepper(name) { move(true) } onDecrement: { move(false) }
                .accessibilityValue(value)
        }
    }
}
