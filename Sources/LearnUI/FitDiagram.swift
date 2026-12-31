import SwiftUI

/// How much to enlarge a fixed-size drawing (figure, tree, rails) for the available width and
/// height. Enlarging makes use of a large window; shrinking stops at a floor where the text can
/// still be read, and only past that does the drawing scroll.
public enum DiagramFit {
    /// - readable: the smallest scale at which the drawing's smallest text is 10 pt.
    public static func zoom(
        natural: CGSize, in space: CGSize, readable: CGFloat = 0.85, upTo limit: CGFloat = 1.6
    ) -> CGFloat {
        guard natural.width > 0, natural.height > 0, space.width > 0 else { return 1 }
        let byHeight = space.height > 0 ? space.height / natural.height : .infinity
        // Height limits the enlargement, but doesn't shrink below natural size: the page scrolls.
        let fit = min(space.width / natural.width, max(byHeight, 1))
        // Under 5% short, the drawing gives in: scrolling to show three points of margin looked
        // like something was hidden.
        if fit < readable, fit >= readable * 0.95 { return fit }
        return min(max(fit, readable), max(limit, readable))
    }
}

/// The code's font size in a box narrower than the longest line: it shrinks until it fits, and only
/// below the floor does the code scroll. A character diagram cut in half can't be read.
public enum CodeFit {
    /// - textWidth: the code's width at size `full`. - available: the box's width, without margins;
    ///   zero until it has been measured.
    public static func fontSize(full: CGFloat, textWidth: CGFloat, available: CGFloat) -> CGFloat {
        guard textWidth > available, available > 0 else { return full }
        // In quarter points, rounding down: the text width isn't exactly proportional to the font size.
        let fitted = (full * available / textWidth * 4).rounded(.down) / 4
        return min(max(fitted, Theme.minimumSize, full * 0.77), full)
    }
}

/// A drawing that redraws at the requested scale, with horizontal scrolling only below the reading
/// floor. `content` receives the scale and multiplies sizes and fonts by it, so the text comes out
/// sharp; a `scaleEffect` would blur it.
public struct FitDiagram<Content: View>: View {
    private let natural: CGSize
    private let maxHeight: CGFloat
    private let readable: CGFloat
    private let limit: CGFloat
    private let content: (CGFloat) -> Content
    @State private var width: CGFloat = 0

    public init(
        natural: CGSize, maxHeight: CGFloat = 0, readable: CGFloat = 0.85, upTo limit: CGFloat = 1.6,
        @ViewBuilder content: @escaping (CGFloat) -> Content
    ) {
        self.natural = natural
        self.maxHeight = maxHeight
        self.readable = readable
        self.limit = limit
        self.content = content
    }

    public var body: some View {
        let zoom = DiagramFit.zoom(natural: natural, in: CGSize(width: width, height: maxHeight), readable: readable, upTo: limit)
        let drawn = CGSize(width: natural.width * zoom, height: natural.height * zoom)
        VStack(spacing: 0) {
            // The ideal width is the natural one: it is what a `wideBlock` uses to grow.
            Color.clear.frame(idealWidth: natural.width, maxWidth: .infinity, minHeight: 0, maxHeight: 0)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            if width > 0, drawn.width > width + 1 {
                ScrollView(.horizontal) { content(zoom).frame(width: drawn.width, height: drawn.height) }
                    .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                    .horizontalScrollCue()
            } else if width > 0 {
                // Without the zero minimum, the drawing at the previous width holds the column open
                // when the window shrinks, and the measurement never goes down.
                content(zoom).frame(width: drawn.width, height: drawn.height)
                    .frame(minWidth: 0, idealWidth: natural.width, maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
