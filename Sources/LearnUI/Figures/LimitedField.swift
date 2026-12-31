import LearnCore
import SwiftUI

/// The field of a figure that only reads up to a limit: what goes over doesn't stay in the field,
/// and the count shows beside or below it.
///
/// Typing goes into a draft, and the figure only gets what fit. If it got everything and the cut
/// came in `onChange`, it would compute over the whole text once: three hundred letters pasted into
/// the GLR one froze the app. And cutting in the `Binding`'s `set`, without a draft, leaves the
/// excess visible, because the stored value doesn't change and SwiftUI doesn't redraw the field.
package struct LimitedField<Field: View>: View {
    @Binding private var text: String
    /// What is in the field when it didn't fit, until the next frame.
    @State private var draft: String?
    /// The text left in the field when it refused a letter. Any other text, typed or from an
    /// example, clears the warning.
    @State private var refusal: String?
    private let limit: TypingLimit
    private let countsBeside: Bool
    private let field: (Binding<String>) -> Field

    package init(_ text: Binding<String>, upTo limit: TypingLimit, countsBeside: Bool = false, @ViewBuilder field: @escaping (Binding<String>) -> Field) {
        _text = text
        self.limit = limit
        self.countsBeside = countsBeside
        self.field = field
    }

    package var body: some View {
        let layout = countsBeside ? AnyLayout(HStackLayout(spacing: 6)) : AnyLayout(VStackLayout(alignment: .trailing, spacing: 2))
        layout {
            field(Binding(get: { draft ?? text }, set: type))
                .onChange(of: draft) { draft = nil }
            TypingNote(limit: limit, text: text, refused: refusal == text)
        }
    }

    private func type(_ typed: String) {
        // On gaining or losing focus, the field returns its own text: that isn't typing.
        guard typed != text else { return }
        let kept = limit.kept(typed)
        if kept != text { text = kept }
        draft = kept == typed ? nil : typed
        refusal = limit.refuses(typed) ? kept : nil
    }
}

/// Without the count, letters that don't go in looked like a bug in the field.
private struct TypingNote: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let limit: TypingLimit
    let text: String
    let refused: Bool

    var body: some View {
        let warns = refused || limit.isReached(text)
        Text(verbatim: limit.note(text, refused: refused, lang))
            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4).monospacedDigit())
            .foregroundStyle(warns ? Theme.warn : Theme.secondary)
            .fixedSize()
            .opacity(text.isEmpty && !refused ? 0 : 1)
            .accessibilityHidden(!warns)
    }
}
