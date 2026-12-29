import LearnUI
import SwiftUI

/// Uma régua que só para nos valores medidos, com o nome e o valor escritos acima dela.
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
                .controlSize(.small)
                .frame(maxWidth: 360)
                .accessibilityLabel(name)
                .accessibilityValue(value)
        }
    }
}
