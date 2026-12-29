import Foundation
import LearnCore

/// Peças de texto dos rastros das figuras: o que vira `<code>` nas mensagens de cada passo.
public enum TraceText {
    public static func code(_ text: some StringProtocol) -> String {
        let safe = text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        return "<code>\(safe)</code>"
    }

    /// `a`, `b` e `c`.
    public static func list(_ items: [String], language: AppLanguage) -> String {
        guard let last = items.last, items.count > 1 else { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + language.t(" and ", " e ") + last
    }
}
