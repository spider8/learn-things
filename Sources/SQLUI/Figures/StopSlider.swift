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
                .figureControls()
                .frame(maxWidth: 360)
                .spoken(name, value) { up in stop = min(max(stop + (up ? 1 : -1), 0), max(1, count - 1)) }
        }
    }
}

extension View {
    /// O valor de um `Slider` é a posição, "3" em vez de "10.000 clientes", e o texto só vai na descrição, que nem todo
    /// leitor usa. No lugar dele fica um controle de mais e menos, que tem o texto como valor.
    func spoken(_ name: String, _ value: String, move: @escaping (_ up: Bool) -> Void) -> some View {
        accessibilityRepresentation {
            Stepper(name) { move(true) } onDecrement: { move(false) }
                .accessibilityValue(value)
        }
    }
}
