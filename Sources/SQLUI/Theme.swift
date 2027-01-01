import AppKit
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// What is specific to the SQL theme; the shared part is in LearnUI's `Theme`.
extension Theme {
    /// Tint of the main buttons: follows the system accent color.
    static let accent = Color.accentColor
    /// Boxes inside a card (editor, result, plan): same background as the app's editor.
    static let well = Theme.panel
    /// Opaque track of bars and markers, under the filled part.
    static let track = Theme.progressTrack
    static let hover = Color(nsColor: .veil(0.06, highContrast: 0.12))
    /// Alternating rows of result tables.
    static let stripe = Color(nsColor: .veil(0.03, highContrast: 0.06))

    static func subheading(_ scale: CGFloat) -> Font { Theme.scaled(16, scale: scale, weight: .semibold) }
    /// Title of the work screens (exercise, labs), denser than the page one.
    static let screenTitle = Font.system(size: 22, weight: .bold)
    static func screenTitle(_ scale: CGFloat) -> Font { Theme.scaled(22, scale: scale, maxFactor: 1.45, weight: .bold) }

    /// The chapters' body text, in serif, and the leading as a fraction of the font size.
    static let readingSize: CGFloat = 17
    static let readingLeading: CGFloat = 0.42
    /// The guides' text: blocks at 1.0 of the font size, `<b>` in semibold, the bullet in the text's serif.
    static let richText = RichTextStyle(paragraphGap: 1.0, leading: readingLeading, itemGap: 0.4, bold: .semibold, sizedBullet: true)
}

extension View {
    /// Box inside a card: the editor, a result, a plan.
    func well(padding: CGFloat = 10) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: Theme.innerRadius, fill: Theme.well)
    }

    /// For running text inside a `wideBlock`: it wraps, so it isn't what widens the card. Only the
    /// grid, the code and the drawing ask for width.
    func asksNoWidth() -> some View {
        frame(idealWidth: Theme.measure, maxWidth: .infinity, alignment: .leading)
    }

    /// Frame of an editor inside a card: clipping and hairline, at the inner boxes' radius.
    func editorFrame() -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return clipShape(shape).overlay(shape.strokeBorder(Theme.hairline))
    }

    /// Tinted strip inside the content (hint, notice, verdict): a veil of the color and a hairline of it.
    func tinted(_ color: Color, radius: CGFloat = Theme.innerRadius) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(color.opacity(0.1), in: shape).overlay(shape.strokeBorder(color.opacity(0.3)))
    }
}

/// Content surface (example, exercise, result). In Liquid Glass the glass is for the control layer;
/// content uses subtle surfaces, with concentric corners.
struct Card<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
    }
}

/// Below a table or figure wider than the column: the edge gradient alone doesn't signal that
/// there's content hidden to the right.
struct ScrollSidewaysNote: View {
    @Environment(\.textScale) private var scale
    let text: String

    var body: some View {
        Label(text, systemImage: "arrow.right")
            .font(Theme.scaled(11, scale: scale))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Card with a title strip separated from the body by a hairline: example, exercise, question, lab
/// and figure.
struct TitledCard<Header: View, Content: View>: View {
    @ViewBuilder let header: Header
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .asksNoWidth()
                .padding(.horizontal, 16)
                .frame(minHeight: 42)
            Divider().overlay(Theme.hairline)
            content
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // While the card grows with animation, the new content already has its final size: without
        // clipping, the result shows outside the background for an instant.
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .card()
    }
}

/// Title and subtitle of the work screens, with an optional control on the right.
struct ScreenHeader<Trailing: View>: View {
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    let title: String
    let subtitle: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        // In a narrow column with large text the control moves down instead of squeezing the title.
        let stacks = pane.size.width < 620 * scale && Trailing.self != EmptyView.self
        let layout = stacks ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 16))
        layout {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(Theme.screenTitle(scale))
                    .accessibilityAddTraits(.isHeader)
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(title: String, subtitle: String) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// Empty state of a panel: symbol, title, a sentence and, if any, a small button.
struct EmptyState<Action: View>: View {
    @Environment(\.textScale) private var scale
    let symbol: String
    let title: String
    let message: String
    @ViewBuilder var action: Action

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(Theme.scaled(22, scale: scale, maxFactor: 1.3))
                .foregroundStyle(Theme.secondary)
                .padding(.bottom, 4)
                .accessibilityHidden(true)
            Text(title)
                .font(Theme.scaled(13, scale: scale, weight: .semibold))
                .foregroundStyle(Theme.text)
            Text(message)
                .font(Theme.scaled(12, scale: scale))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .frame(maxWidth: 320 * min(scale, 1.4))
            action.controlSize(.small).padding(.top, 6)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension EmptyState where Action == EmptyView {
    init(symbol: String, title: String, message: String) {
        self.init(symbol: symbol, title: title, message: message) { EmptyView() }
    }
}

/// What takes the results' place in the labs while PostgreSQL is starting, or when it didn't start.
struct DatabaseWaitingState: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let db: DatabaseService

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "cylinder.split.1x2")
                .font(Theme.scaled(22, scale: scale, maxFactor: 1.3))
                .foregroundStyle(Theme.secondary)
                .accessibilityHidden(true)
            Text(db.hasFailed ? lang.t("Database unavailable", "Banco indisponível") : lang.t("Preparing the database", "Preparando o banco"))
                .font(Theme.scaled(13, scale: scale, weight: .semibold))
                .foregroundStyle(Theme.text)
            Text(db.hasFailed ? db.notReadyText : db.statusText)
                .multilineTextAlignment(.center)
                .font(Theme.scaled(12, scale: scale))
                .foregroundStyle(Theme.secondary)
                .monospacedDigit()
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 120)
    }
}

/// Lays items out in rows, wrapping when the available width runs out.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for i in row.indices {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = [Row()]
        for i in subviews.indices {
            let size = subviews[i].sizeThatFits(.unspecified)
            let extra = rows[rows.count - 1].indices.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + extra > width, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            let gap: CGFloat = rows[rows.count - 1].indices.isEmpty ? 0 : spacing
            rows[rows.count - 1].indices.append(i)
            rows[rows.count - 1].width += size.width + gap
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows
    }
}

/// Numbers as the course's language writes them: 4,112 and 0.94 in English, 4.112 and 0,94 in Portuguese.
enum Numbers {
    static func integer(_ n: Int, language: AppLanguage = .en) -> String {
        language.number(n)
    }

    static func ms(_ value: Double, language: AppLanguage = .en) -> String {
        let digits = value < 10 ? 2 : (value < 100 ? 1 : 0)
        return value.formatted(.number.precision(.fractionLength(digits)).locale(language.locale)) + " ms"
    }
}

