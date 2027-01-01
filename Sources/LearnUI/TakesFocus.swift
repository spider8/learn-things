import SwiftUI

public extension View {
    /// Gives the keyboard to a field as soon as it shows up. With VoiceOver on, a request made in
    /// `onAppear` comes before the field exists for the focus and is lost, with no second try: what
    /// was typed in ⌘K went into the editor underneath.
    func takesFocus(_ focused: FocusState<Bool>.Binding) -> some View {
        modifier(TakesFocus(focused: focused))
    }
}

/// A modifier of its own: with the `task` in the function, the release build doesn't link.
private struct TakesFocus: ViewModifier {
    let focused: FocusState<Bool>.Binding

    func body(content: Content) -> some View {
        content
            .onAppear { focused.wrappedValue = true }
            .task {
                for _ in 0..<30 {
                    try? await Task.sleep(for: .milliseconds(16))
                    if focused.wrappedValue || Task.isCancelled { return }
                    focused.wrappedValue = true
                }
            }
    }
}
