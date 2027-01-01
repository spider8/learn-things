import LearnCore
import LearnUI
import PieceCore
import SwiftUI

// The screen pieces the piece courses share: the Overview shortcut card and the header of the work
// screens.

package struct ShortcutCard: View {
    @Environment(\.textScale) private var scale
    @State private var hovering = false
    let course: CourseID
    let symbol: String
    let title: String
    let text: String
    let prominent: Bool
    let action: () -> Void

    package init(course: CourseID, symbol: String, title: String, text: String, prominent: Bool = false, action: @escaping () -> Void) {
        self.course = course
        self.symbol = symbol
        self.title = title
        self.text = text
        self.prominent = prominent
        self.action = action
    }

    package var body: some View {
        let accent = prominent ? course.accessibleColor : Theme.link
        let baseFill = prominent ? course.color.opacity(hovering ? 0.14 : 0.09) : (hovering ? Theme.selection : Theme.fill)
        let border = prominent ? course.color.opacity(hovering ? 0.48 : 0.30) : (hovering ? Theme.tertiary.opacity(0.35) : Theme.hairline)
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: symbol)
                    .font(Theme.scaled(18, scale: scale, maxFactor: 1.3, weight: .semibold))
                    .foregroundStyle(accent)
                    // The symbol grows with the text, and so does its column: a wider one touched the title.
                    .frame(width: 26 * min(scale, 1.3), alignment: .center)
                    .padding(.top, 1)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.text)
                    Text(text)
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(hovering ? accent : Theme.tertiary)
                    .padding(.top, 4)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: prominent ? 76 : 96, maxHeight: .infinity, alignment: .topLeading)
            .background(baseFill, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).strokeBorder(border))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .motionSafeAnimation(.easeOut(duration: 0.15), value: hovering)
    }
}

/// Title and subtitle of the work screens, with an optional control on the right.
package struct ScreenHeader<Trailing: View>: View {
    @Environment(\.textScale) private var scale
    let title: String
    let subtitle: String
    /// The other subtitles this screen can have: the height of the tallest is reserved, and what
    /// comes below doesn't move.
    let reserving: [String]
    /// Below this width the title and the controls don't fit side by side.
    var stacksBelow: CGFloat = 0
    @ViewBuilder var trailing: Trailing

    package init(title: String, subtitle: String, reserving: [String] = [], stacksBelow: CGFloat = 0, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.reserving = reserving
        self.stacksBelow = stacksBelow
        self.trailing = trailing()
    }

    @State private var width = CGFloat.infinity
    @State private var titleWidth: CGFloat = 0
    /// The subtitle on a single line.
    @State private var subtitleWidth: CGFloat = 0
    /// Measured with the controls beside the title; stacked, they get smaller.
    @State private var trailingWidth: CGFloat = 0

    // The choice comes from the measured width, not from a ViewThatFits: on a screen that doesn't
    // scroll it measures the minimum height with one variant and draws the other, and the screen
    // outgrows the window. Besides `stacksBelow`, it stacks when the whole title and the controls
    // don't fit side by side: the English title is longer, and with a wider sidebar it was
    // truncated. And when the subtitle doesn't fit in three lines beside them; breaking between
    // words leaves slack at the end of each line, hence the 85%.
    package var body: some View {
        let beside = width - 16 - trailingWidth
        let stacked = width < stacksBelow || beside < titleWidth || beside * 3 * 0.85 < subtitleWidth
        Group {
            if stacked {
                VStack(alignment: .leading, spacing: 8) {
                    titles.frame(maxWidth: .infinity, alignment: .leading)
                    trailing.environment(\.headerIsStacked, true)
                }
            } else {
                // A single space between title and controls: it's the 16 in the `stacked` calculation.
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    titles.frame(maxWidth: .infinity, alignment: .leading)
                    trailing
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { trailingWidth = $0 }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background(alignment: .leading) {
            Text(title).font(Theme.screenTitle(scale)).fixedSize().hidden()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { titleWidth = $0 }
            ZStack {
                Text(subtitle).fixedSize()
                ForEach(reserving, id: \.self) { Text($0).fixedSize() }
            }
            .font(subtitleFont)
            .hidden()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { subtitleWidth = $0 }
        }
    }

    private var subtitleFont: Font { Theme.scaled(13, scale: scale, maxFactor: 1.4) }

    private var titles: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Theme.screenTitle(scale)).accessibilityAddTraits(.isHeader).foregroundStyle(Theme.text).lineLimit(1)
            ZStack(alignment: .topLeading) {
                ForEach(reserving, id: \.self) { Text($0).hidden().accessibilityHidden(true) }
                Text(subtitle).foregroundStyle(Theme.secondary).help(subtitle)
            }
            .font(subtitleFont)
            .lineLimit(3)
        }
    }
}

extension EnvironmentValues {
    /// The header controls are under the title, in a narrow column, and become small so that the
    /// screen fits in the window's minimum height.
    @Entry package var headerIsStacked = false
}

/// Whose piece is running now: the learner's, under construction or the reference one.
package enum PieceStatus {
    case mine
    /// The learner's too, but the editor's code is no longer what passed: the lab keeps the passing one.
    case mineEarlier
    case building, reference

    /// The lab runs the learner's piece.
    package var isMine: Bool { self == .mine || self == .mineEarlier }
}

extension PieceCourse {
    package func status(_ checkpoint: Checkpoint) -> PieceStatus {
        let saved = progress.progress(checkpoint.id)
        // The one that goes into the lab: working on the piece after solving it doesn't take it out of there.
        if let passing = saved.passingCode { return (saved.code ?? checkpoint.starter) == passing ? .mine : .mineEarlier }
        if let code = saved.code, code != checkpoint.starter { return .building }
        return .reference
    }
}

package struct StatusBadge: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let status: PieceStatus

    package init(status: PieceStatus) { self.status = status }

    package var body: some View {
        let (text, color): (String, Color) = switch status {
        case .mine: (lang.t("yours", "sua"), Theme.pass)
        case .mineEarlier: (lang.t("yours, earlier", "sua, anterior"), Theme.pass)
        case .building: (lang.t("in progress", "em construção"), Theme.warn)
        case .reference: (lang.t("reference", "referência"), Theme.secondary)
        }
        Text(text)
            .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.3, weight: .bold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .frame(minHeight: 18)
            .background(color.opacity(0.14), in: Capsule())
            .fixedSize()
    }
}
