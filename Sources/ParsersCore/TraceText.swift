import Foundation
import LearnCore

/// Text pieces of the figure traces: what becomes `<code>` in each step's messages.
public enum TraceText {
    public static func code(_ text: some StringProtocol) -> String {
        let safe = text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        return "<code>\(safe)</code>"
    }

    /// `a`, `b` and `c`.
    public static func list(_ items: [String], language: AppLanguage) -> String {
        guard let last = items.last, items.count > 1 else { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + language.t(" and ", " e ") + last
    }
}
