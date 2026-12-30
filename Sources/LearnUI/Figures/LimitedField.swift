import LearnCore
import SwiftUI

/// O campo de uma figura que só lê até um teto: o que passa dele não fica no campo, e a conta aparece ao lado ou embaixo.
///
/// O que se digita vai para um rascunho, e a figura só recebe o que coube. Se ela recebesse tudo e o corte viesse no
/// `onChange`, faria uma vez a conta do texto inteiro: trezentas letras coladas na do GLR travavam o app. E cortar no `set`
/// do `Binding`, sem rascunho, deixa a sobra à vista, porque o valor guardado não muda e o SwiftUI não redesenha o campo.
package struct LimitedField<Field: View>: View {
    @Binding private var text: String
    /// O que está no campo quando não coube, até o quadro seguinte.
    @State private var draft: String?
    /// O texto que ficou no campo quando ele recusou uma letra. Outro texto, digitado ou de um exemplo, apaga o aviso.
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
        // Ao ganhar ou perder o foco, o campo devolve o próprio texto: isso não é digitar.
        guard typed != text else { return }
        let kept = limit.kept(typed)
        if kept != text { text = kept }
        draft = kept == typed ? nil : typed
        refusal = limit.refuses(typed) ? kept : nil
    }
}

/// Sem a conta, as letras que não entram pareciam um defeito do campo.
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
