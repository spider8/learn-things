import AppKit
import LearnCore

/// A course's code colors, in the editor and in read-only blocks. Each course builds its own from
/// its theme; the colors are the theme's adaptive ones, and follow appearance changes.
@MainActor
public struct EditorPalette {
    public let text: NSColor
    /// The color of each highlighting role.
    public let token: @MainActor (HighlightKind) -> NSColor
    /// The cursor and the number of the focused line.
    public let accent: NSColor
    public let lineNumber: NSColor
    public let error: NSColor
    public let warning: NSColor
    /// The backgrounds of marked lines and of the focused line.
    public let errorWash: NSColor
    public let warningWash: NSColor
    public let focusWash: NSColor
    /// Editor background; without it, whatever is behind shows through.
    public let background: NSColor?
    /// Background of the line number margin and the hairline to its right.
    public let gutter: NSColor?
    public let gutterEdge: NSColor?

    public init(text: NSColor, accent: NSColor, lineNumber: NSColor, error: NSColor, warning: NSColor,
                errorWash: NSColor? = nil, focusWash: NSColor? = nil,
                background: NSColor? = nil, gutter: NSColor? = nil, gutterEdge: NSColor? = nil,
                token: @escaping @MainActor (HighlightKind) -> NSColor) {
        self.text = text
        self.accent = accent
        self.lineNumber = lineNumber
        self.error = error
        self.warning = warning
        self.errorWash = errorWash ?? error.withAlphaComponent(0.16)
        warningWash = warning.withAlphaComponent(0.16)
        self.focusWash = focusWash ?? accent.withAlphaComponent(0.18)
        self.background = background
        self.gutter = gutter
        self.gutterEdge = gutterEdge
        self.token = token
    }

    func color(_ severity: LineMark.Severity) -> NSColor {
        severity == .error ? error : warning
    }

    func wash(_ severity: LineMark.Severity) -> NSColor {
        severity == .error ? errorWash : warningWash
    }

    public static func font(_ size: CGFloat, weight: NSFont.Weight = .regular) -> NSFont {
        NSFont.monospacedSystemFont(ofSize: size, weight: weight)
    }

    /// A tab takes four columns, as most editors show it.
    static func paragraph(_ font: NSFont) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.tabStops = []
        style.defaultTabInterval = 4 * (" " as NSString).size(withAttributes: [.font: font]).width
        return style
    }

    /// Colored code to show outside the editor: solutions, examples, values.
    public func attributed(_ code: String, spans: [HighlightSpan], size: CGFloat) -> AttributedString {
        let regular = Self.font(size)
        let semibold = Self.font(size, weight: .semibold)
        let italic = NSFontManager.shared.convert(regular, toHaveTrait: .italicFontMask)
        let ns = NSMutableAttributedString(string: code, attributes: [.foregroundColor: text, .font: regular])
        for span in spans where NSMaxRange(span.range) <= ns.length {
            ns.addAttribute(.foregroundColor, value: token(span.kind), range: span.range)
            if span.kind == .keyword {
                ns.addAttribute(.font, value: semibold, range: span.range)
            } else if span.kind == .comment {
                ns.addAttribute(.font, value: italic, range: span.range)
            }
        }
        return (try? AttributedString(ns, including: \.appKit)) ?? AttributedString(code)
    }
}
