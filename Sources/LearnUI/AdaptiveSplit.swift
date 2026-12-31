import AppKit
import LearnCore
import SwiftUI

/// An `AdaptiveSplit`'s screen type: those of the same type share the divider position, across the
/// ten courses.
public enum SplitScreen: String {
    case exercise, prediction, playground, playgroundInput, queryEditor

    /// No dot: `@AppStorage` doesn't see a key with a dot change.
    func key(side: Bool) -> String { "split-\(rawValue)-\(side ? "side" : "stacked")" }
}

/// How much of an `AdaptiveSplit`'s length goes to the first part.
public struct SplitShare {
    private let fraction: CGFloat
    /// The length the first part needs; `fraction` becomes the ceiling.
    private let ideal: CGFloat?
    let minFirst: CGFloat
    let minSecond: CGFloat

    public init(_ fraction: CGFloat, ideal: CGFloat? = nil, minFirst: CGFloat, minSecond: CGFloat) {
        self.fraction = fraction
        self.ideal = ideal
        self.minFirst = minFirst
        self.minSecond = minSecond
    }

    func first(of available: CGFloat, custom: CGFloat?) -> CGFloat {
        let wanted = custom.map { available * $0 } ?? min(ideal ?? .infinity, available * fraction)
        return min(max(wanted, minFirst), max(minFirst, available - minSecond))
    }
}

/// The editor and what it produces, with a draggable divider: one below the other or, when there is
/// width to spare (or height is lacking), side by side. The two parts are the same in both forms,
/// so widening the window doesn't lose the editor's cursor or scroll.
///
/// The divider stays where the learner leaves it, on every screen of the same type and of any
/// course, like the sidebar and the panel. Double-clicking it goes back to the default proportion,
/// which is each screen's own.
public struct AdaptiveSplit<First: View, Second: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    private let sideBySideFrom: CGFloat?
    private let stacked: SplitShare
    private let sideBySide: SplitShare
    private let first: First
    private let second: Second
    /// Fractions of the length; `nil` is the default proportion.
    @AppStorage private var savedStacked: Double?
    @AppStorage private var savedSide: Double?
    @State private var dragged: CGFloat?
    @State private var dragStart: CGFloat?
    @State private var hoveringDivider = false
    @State private var pushedCursor = false

    private let dividerSize: CGFloat = 9

    /// - screen: the screen type that shares the same divider position.
    /// - sideBySideFrom: the width, at text scale 1, at which the parts go side by side; 0 always
    ///   keeps them that way, and `nil`, never.
    public init(
        _ screen: SplitScreen,
        sideBySideFrom: CGFloat? = 1500,
        stacked: SplitShare = SplitShare(0.62, minFirst: 160, minSecond: 180),
        sideBySide: SplitShare = SplitShare(0.54, minFirst: 360, minSecond: 480),
        @ViewBuilder first: () -> First,
        @ViewBuilder second: () -> Second
    ) {
        _savedStacked = AppStorage(screen.key(side: false))
        _savedSide = AppStorage(screen.key(side: true))
        self.sideBySideFrom = sideBySideFrom
        self.stacked = stacked
        self.sideBySide = sideBySide
        self.first = first()
        self.second = second()
    }

    public var body: some View {
        GeometryReader { geo in
            let side = isSideBySide(geo.size)
            let length = (side ? geo.size.width : geo.size.height) - dividerSize
            let share = side ? sideBySide : stacked
            let available = max(length, share.minFirst + share.minSecond)
            let firstLength = share.first(of: available, custom: dragged ?? saved(side: side))
            let secondLength = max(length - firstLength, 0)
            let layout = side ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            layout {
                first
                    .frame(width: side ? firstLength : geo.size.width, height: side ? geo.size.height : firstLength)
                    .clipped()
                divider(side: side, share: share, available: available, current: firstLength)
                second
                    .frame(width: side ? secondLength : geo.size.width, height: side ? geo.size.height : secondLength)
                    .clipped()
            }
        }
        .onDisappear { setResizeCursor(nil) }
    }

    private func saved(side: Bool) -> CGFloat? {
        (side ? savedSide : savedStacked).map { CGFloat($0) }
    }

    private func save(_ fraction: CGFloat?, side: Bool) {
        if side { savedSide = fraction.map(Double.init) } else { savedStacked = fraction.map(Double.init) }
    }

    /// In a short, wide window, stacking leaves each part with few lines and spare room at the side.
    private func isSideBySide(_ size: CGSize) -> Bool {
        guard let sideBySideFrom else { return false }
        let threshold = sideBySideFrom * min(scale, 1.3)
        return size.width >= threshold || (size.height < 660 && size.width >= min(threshold, 1200 * min(scale, 1.3)))
    }

    private func divider(side: Bool, share: SplitShare, available: CGFloat, current: CGFloat) -> some View {
        ZStack {
            Rectangle().fill(Theme.hairline).frame(width: side ? 1 : nil, height: side ? nil : 1)
            Capsule()
                .fill(Theme.tertiary.opacity(hoveringDivider || dragStart != nil ? 0.85 : 0.45))
                .frame(width: side ? 4 : 36, height: side ? 36 : 4)
        }
        .frame(width: side ? dividerSize : nil, height: side ? nil : dividerSize)
        .frame(maxWidth: side ? nil : .infinity, maxHeight: side ? .infinity : nil)
        .background(Theme.panel.opacity(0.35))
        .contentShape(Rectangle())
        .onHover { hovering in
            hoveringDivider = hovering
            setResizeCursor(hovering || dragStart != nil ? (side ? .resizeLeftRight : .resizeUpDown) : nil)
        }
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { value in
                    let start = dragStart ?? current
                    dragStart = start
                    let moved = start + (side ? value.translation.width : value.translation.height)
                    dragged = share.first(of: available, custom: moved / available) / available
                }
                .onEnded { _ in
                    save(dragged, side: side)
                    dragged = nil
                    dragStart = nil
                    if !hoveringDivider { setResizeCursor(nil) }
                }
        )
        .onTapGesture(count: 2) {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                save(nil, side: side)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(lang.t("Divider between the editor and the results", "Divisória entre o editor e os resultados"))
        .accessibilityValue(Double(current / available).formatted(FloatingPointFormatStyle<Double>.Percent().precision(.fractionLength(0)).locale(lang.locale)))
        .accessibilityAdjustableAction { direction in
            let step: CGFloat = direction == .increment ? 0.05 : -0.05
            save(share.first(of: available, custom: current / available + step) / available, side: side)
        }
    }

    private func setResizeCursor(_ cursor: NSCursor?) {
        if let cursor, !pushedCursor {
            cursor.push()
            pushedCursor = true
        } else if cursor == nil, pushedCursor {
            NSCursor.pop()
            pushedCursor = false
        }
    }
}
