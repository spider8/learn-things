import SwiftUI

/// The macOS switch draws the label beside it and leaves it out of the control: the screen reader
/// just says "switch, off". This one brings the label inside.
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
