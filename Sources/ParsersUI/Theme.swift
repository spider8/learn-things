import AppKit
import LearnCore
import LearnUI
import SwiftUI

/// What the Parsers theme has of its own; the common parts are in LearnUI's `Theme`.
extension Theme {
    /// The calc.gram blue at the top of the sidebar and of the app icon.
    static let brand = CourseID.parsers.color
    static let accent = Color.accentColor
    static let fillHover = selection
    /// Diagram stroke: tree edges, table grids, the outline of a dimmed card.
    static let edge = Color.adaptive(dark: 0x445068, light: 0xA3ABBB, darkHC: 0x8590A8, lightHC: 0x5B6478)
    /// Lines and arrows of the guide's figures.
    static let figureLine = Color.adaptive(dark: 0xC3CAD8, light: 0x3C4350, darkHC: 0xFFFFFF, lightHC: 0x000000)
    /// Opaque background of tree nodes and diagram boxes, under the category tint.
    static let node = Color.adaptive(dark: 0x141A26, light: 0xFFFFFF)
    /// Text over a fill in the `link` color.
    static let onLink = Color.adaptive(dark: 0x0A0E16, light: 0xFFFFFF)
    /// A sunken panel inside a card: input field, code block, subpanel.
    static let inset = Color(nsColor: .well(dark: 0.22, light: 0.04))
    /// Background of the marked lines in the editor: the error's and the one of the call chosen in the trace.
    static let failWash = Color(nsColor: .adaptive(dark: NSColor(hex: 0xFF847D, alpha: 0.18), light: NSColor(hex: 0xC4302B, alpha: 0.12)))
    static let linkWash = Color(nsColor: .adaptive(dark: NSColor(hex: 0x7DB2FF, alpha: 0.2), light: NSColor(hex: 0x0058C7, alpha: 0.12)))

    /// Blocks inside text or a card: code, editor, notices, subpanels.
    static let insetRadius = innerRadius

    /// The chapters' body text, in serif.
    static let bodySize: CGFloat = 17
    /// Extra line spacing and space between paragraphs, in fractions of the body size: at 17 pt
    /// they give lines every 28 pt and paragraphs separated by a little less than a line.
    static let leading: CGFloat = 0.42
    static let paragraphGap: CGFloat = 1.1
    /// The guides' text style: `<b>` in semibold and the list marker in the inherited font.
    static let richText = RichTextStyle(paragraphGap: paragraphGap, leading: leading, itemGap: leading, bold: .semibold, sizedBullet: false)
    /// Title of the work screens (exercise, grammar, bench).
    static let screenTitle = Font.system(size: 22, weight: .bold)
    static func screenTitle(_ scale: CGFloat) -> Font { scaled(22, scale: scale, maxFactor: 1.5, weight: .bold) }
    /// The margin on each side of a reading page: smaller when there isn't enough width for the content.
    static func pageMargin(_ scale: CGFloat, _ pane: Pane) -> CGFloat { scale >= 1.5 || pane.size.width < 640 ? 24 : 44 }
    /// Code output: tests, console, the Try it trace.
    static func mono(_ scale: CGFloat = 1) -> Font { .system(size: max(12 * scale, minimumSize), design: .monospaced) }
}

extension TokenPalette {
    /// The grammars' nonterminals, in the color of types.
    static let nonterminal = type
}

extension View {
    /// A sunken block inside a card or text.
    func inset(radius: CGFloat = Theme.insetRadius) -> some View {
        background(Theme.inset, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    /// A tinted notice (error, hint, highlight): a light fill of the color, with the blocks' radius.
    func tinted(_ color: Color, radius: CGFloat = Theme.insetRadius) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(color.opacity(0.1), in: shape).overlay(shape.strokeBorder(color.opacity(0.35)))
    }
}

/// The small line above the page title, in the section's color.
struct Eyebrow: View {
    @Environment(\.textScale) private var scale
    let text: String
    var color: Color = Theme.link

    init(_ text: String, color: Color = Theme.link) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text)
            .textCase(.uppercase)
            .font(Theme.label(11, scale: scale))
            .tracking(Theme.sectionTracking)
            .foregroundStyle(color)
    }
}

/// Empty state in the system style: symbol, title, a short sentence.
struct EmptyState: View {
    @Environment(\.textScale) private var scale
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(Theme.scaled(22, scale: scale, maxFactor: 1.3))
                .foregroundStyle(Theme.secondary)
                .padding(.bottom, 2)
                .accessibilityHidden(true)
            Text(title).font(Theme.cardTitle(scale)).foregroundStyle(Theme.text)
            Text(detail)
                .font(Theme.scaled(12, scale: scale))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .frame(maxWidth: 320 * min(scale, 1.3))
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The "On this page" outline in the reading panel.
struct PageOutline: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let title: String
    let entries: [(title: String, anchor: String)]
    let go: (String) -> Void

    var body: some View {
        let current = ReadingPlace.current(of: entries.map(\.anchor)) ?? "top"
        VStack(alignment: .leading, spacing: 9 * min(scale, 1.4)) {
            LabelText(app.t("On this page", "Nesta página"))
            entry(title, anchor: "top", current: current == "top")
            ForEach(entries, id: \.anchor) { entry($0.title, anchor: $0.anchor, current: $0.anchor == current) }
        }
    }

    private func entry(_ text: String, anchor: String, current: Bool) -> some View {
        Button { go(anchor) } label: {
            Text(text).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .font(Theme.scaled(13, scale: scale, weight: current ? .semibold : .regular))
        .foregroundStyle(current ? Theme.text : Theme.prose)
        .accessibilityAddTraits(current ? .isSelected : [])
    }
}

