import SwiftUI

/// A chave do macOS desenha o rótulo ao lado e o deixa fora do controle: o leitor de tela diz só "chave,
/// desligada". Esta leva o rótulo para dentro.
package struct NamedSwitchStyle: ToggleStyle {
    package func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration)
            .toggleStyle(.switch)
            .accessibilityLabel { _ in configuration.label }
    }
}

extension ToggleStyle where Self == NamedSwitchStyle {
    package static var namedSwitch: NamedSwitchStyle { NamedSwitchStyle() }
}
