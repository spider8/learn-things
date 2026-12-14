import AppKit
import LearnCore

/// As cores do código de um curso, no editor e nos blocos só de leitura. Cada curso monta a sua
/// com o próprio tema; as cores são as adaptáveis do tema, e acompanham a troca de aparência.
@MainActor
public struct EditorPalette {
    public let text: NSColor
    /// A cor de cada papel do realce.
    public let token: @MainActor (HighlightKind) -> NSColor
    /// O cursor e o número da linha em foco.
    public let accent: NSColor
    public let lineNumber: NSColor
    public let error: NSColor
    public let warning: NSColor
    /// Os fundos das linhas marcadas e da linha em foco.
    public let errorWash: NSColor
    public let warningWash: NSColor
    public let focusWash: NSColor
    /// Fundo do editor; sem ele, aparece o que está por trás.
    public let background: NSColor?
    /// Fundo da margem de números e o fio à direita dela.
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

    /// Uma tabulação ocupa quatro colunas, como a maioria dos editores mostra.
    static func paragraph(_ font: NSFont) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.tabStops = []
        style.defaultTabInterval = 4 * (" " as NSString).size(withAttributes: [.font: font]).width
        return style
    }

    /// Código colorido para mostrar fora do editor: soluções, exemplos, valores.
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
