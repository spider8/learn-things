import LearnUI
import SwiftUI

/// A slider in powers of ten. The value of a `Slider` for VoiceOver is the binding's number, and
/// `accessibilityValue` only comes in as a description of it: here the binding is the exponent, and
/// the screen reader would say 1.7 instead of 50%. It gets another slider, with the number on
/// screen, that moves one exponent step.
struct LogSlider: View {
    let label: String
    /// The number on screen and how it is written.
    let value: Double
    let text: String
    @Binding var exponent: Double
    let range: ClosedRange<Double>
    /// The exponent step; `nil` for a continuous slider.
    var step: Double?

    var body: some View {
        slider
            .labelsHidden()
            .figureControls()
            .accessibilityRepresentation {
                Slider(value: Binding(get: { value }, set: { exponent = Self.moved(exponent, up: $0 > value, by: step ?? 0.1, in: range) }),
                       in: pow(10, range.lowerBound)...pow(10, range.upperBound))
                    .accessibilityLabel(label)
                    .accessibilityValue(text)
            }
    }

    @ViewBuilder private var slider: some View {
        if let step {
            Slider(value: $exponent, in: range, step: step)
        } else {
            Slider(value: $exponent, in: range)
        }
    }

    nonisolated static func moved(_ exponent: Double, up: Bool, by step: Double, in range: ClosedRange<Double>) -> Double {
        min(max(exponent + (up ? step : -step), range.lowerBound), range.upperBound)
    }
}
