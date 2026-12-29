import LearnUI
import SwiftUI

/// Um deslizante em potências de dez. O valor de um `Slider` para o VoiceOver é o número do binding, e o
/// `accessibilityValue` só entra como descrição dele: aqui o binding é o expoente, e o leitor de tela diria
/// 1,7 no lugar de 50%. Para ele vai outro deslizante, com o número da tela, que anda um passo do expoente.
struct LogSlider: View {
    let label: String
    /// O número da tela e como ele se escreve.
    let value: Double
    let text: String
    @Binding var exponent: Double
    let range: ClosedRange<Double>
    /// O passo do expoente; `nil` num deslizante contínuo.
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
