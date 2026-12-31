import AppKit
import LearnCore
import SwiftUI

/// Where the reading is, and who holds it there when the page changes shape. The place is a row of
/// the page and the height on screen it was at. Who is in charge of scrolling, at each moment:
///
/// 1. A jump (`isJumping`): the page belongs to the app until it arrives, and then the place is
///    where it stopped. In the lazy stack, the row where
///    it stopped is pinned (`pin`) until it finishes: the examples above run at that moment, and
///    their output grows.
/// 2. The reader: the scroll changed and the rows are still where they were in the document. The
///    place becomes what they see.
/// 3. This class: the rows moved in the document, because the column, the font, the language or a
///    figure changed. The
///    page moves as far as the row moved, in the same layout pass, before the frame is drawn.
///
/// The third case is recognized by the rows, not by a width. The sidebar and the panel are glass
/// over the scroll view, which is always the width of the window: opening or closing one of them
/// changes the text without changing its size.
///
/// Each drawn row has a marker, an `NSView` of its size, and the question is always asked of what
/// is visible, on the spot: SwiftUI doesn't report every time the visible rows change. SQL's lazy
/// stack (`bring`) only estimates the height of what it hasn't drawn, and the estimate changes on
/// every scroll: there only what the screen says in `resized` counts as a new shape, and getting
/// back takes a few passes, because the row may have left what is drawn.
@MainActor
public final class PagePlace {
    /// The visible rows changed.
    public var changed: ([String]) -> Void = { _ in }
    /// The reading is at another point. Not called while the page is settling.
    var anchored: (ReadingAnchor) -> Void = { _ in }
    /// The page has just settled after a change of column, font or language.
    var settled: () -> Void = {}
    /// Brings to the top a row that isn't drawn. `nil` in the column that draws them all.
    public var bring: ((String) -> Void)?
    /// During a jump, the jump is in charge.
    public var isJumping: () -> Bool = { false }

    public init() {}

    /// Per row, and the last one is the one that counts. A block replaced by another leaves the
    /// screen slowly, and until then the row has two markers, at different heights: SwiftUI only
    /// updates the one that is staying.
    private var markers: [String: [RowMarker.Marker]] = [:]
    private weak var scroll: NSScrollView?
    private var observers: [any NSObjectProtocol] = []
    private var anchor: ReadingAnchor?
    /// What the page was like the last time the place was known.
    private var known: Shape?
    /// The width of each row: if none changed, the text didn't wrap differently.
    private var widths: [String: CGFloat] = [:]
    /// In the lazy stack, where the row ended up when the page settled. Near the end it doesn't
    /// reach the requested spot: while nobody scrolls, the place is still the previous row.
    private var settledY: Double?
    /// The row the jump holds, and where.
    private var pinned: ReadingAnchor?
    private var visible: [String] = []
    private var holding: Task<Void, Never>?
    private var isScheduled = false
    private var isMoving = false
    /// How the place's row was written when it was read. `nil`, the text may be different.
    private var anchorLook: RowMarker.Look?
    /// Where the scroll was when the place was read or restored. AppKit later rounds it to a whole
    /// point, and that isn't the reader scrolling: reading again on every rounding would move the
    /// row a bit on every ⌘+.
    private var placedAt: CGFloat?
    /// The reader has just scrolled, and rows that came on screen may still have the frame from
    /// when they left it.
    private var isFresh = false
    /// How many times the font, the language or the column have changed: another change midway
    /// restarts the wait.
    private var changes = 0

    /// The page is still settling: nobody has read what goes by on screen.
    var isHolding: Bool { holding != nil }

    private struct Shape: Equatable {
        var page: CGSize
        var row: CGRect?
    }

    // MARK: - The markers

    fileprivate func add(_ marker: RowMarker.Marker) {
        if !markers[marker.row, default: []].contains(where: { $0 === marker }) { markers[marker.row, default: []].append(marker) }
        if let found = marker.enclosingScrollView, found !== scroll { watch(found) }
        schedule()
    }

    fileprivate func updated(_ marker: RowMarker.Marker) {
        guard let all = markers[marker.row], all.last !== marker, all.contains(where: { $0 === marker }) else { return }
        markers[marker.row] = all.filter { $0 !== marker } + [marker]
        schedule()
    }

    fileprivate func remove(_ marker: RowMarker.Marker) {
        markers[marker.row]?.removeAll { $0 === marker }
        if markers[marker.row]?.isEmpty == true { markers[marker.row] = nil }
        schedule()
    }

    private func watch(_ found: NSScrollView) {
        stopWatching()
        scroll = found
        let clip = found.contentView
        clip.postsBoundsChangedNotifications = true
        clip.postsFrameChangedNotifications = true
        found.documentView?.postsFrameChangedNotifications = true
        func observe(_ name: Notification.Name, _ object: NSView?, _ action: @escaping @MainActor (PagePlace) -> Void) {
            guard let object else { return }
            observers.append(NotificationCenter.default.addObserver(forName: name, object: object, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated { if let self { action(self) } }
            })
        }
        observe(NSView.boundsDidChangeNotification, clip) { $0.scrolled() }
        observe(NSView.frameDidChangeNotification, clip) { $0.reshaped() }
        observe(NSView.frameDidChangeNotification, found.documentView) { $0.reshaped() }
        observe(NSScrollView.willStartLiveScrollNotification, found) { $0.release() }
    }

    public func stopWatching() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        scroll = nil
        known = nil
        release()
    }

    // MARK: - The reading

    /// The page scrolled. With the rows where they were, it was the reader, or someone on their
    /// behalf: the place is read right away, before a shape change that comes right after puts it
    /// back where it was.
    private func scrolled() {
        guard !isMoving else { return }
        keepPinned()
        if bring == nil, !isJumping(), !isWherePlaced, let known, known == shape {
            readAnchor()
            isFresh = true
        }
        schedule()
    }

    /// The document or the scroll view's window changed size. At this instant the rows may still be
    /// in the old spot: the marker is notified when the layout pass reaches it, with everything
    /// placed and nothing drawn.
    private func reshaped() {
        if bring == nil { (anchor.flatMap { marker(of: $0.row) } ?? markers.values.first?.last)?.needsLayout = true }
        schedule()
    }

    fileprivate func laidOut() {
        bring == nil ? keep() : keepPinned()
    }

    private func keepPinned() {
        if let pinned, isJumping() { move(to: pinned, isSameText: true) }
    }

    /// Measures after the layout pass is over.
    private func schedule() {
        guard !isScheduled else { return }
        isScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            isScheduled = false
            guard bring == nil else { return holding == nil ? readLazily() : () }
            keep()
            if isFresh { readAnchor() }
            readVisible()
        }
    }

    /// The screen appeared, or a jump ended: the place is where the page is.
    public func refresh() {
        visible = []
        pinned = nil
        settledY = nil
        known = nil
        anchor = nil
        schedule()
    }

    private func readAnchor() {
        // Two cards side by side start at the same height: the tie can't be broken by a dictionary's order.
        let first = frames.filter { $0.y + $0.height > 1 }.min { ($0.y.rounded(), $0.row) < ($1.y.rounded(), $1.row) }
        guard let first else { return }
        anchor = first
        anchorLook = marker(of: first.row)?.look
        isFresh = false
        placedAt = scroll?.contentView.bounds.minY
        known = shape
        widths = rowWidths
        anchored(first)
    }

    private func readVisible() {
        let seen = frames.sorted { ($0.y.rounded(), $0.row) < ($1.y.rounded(), $1.row) }.filter { row in
            // A heading that is only starting to show at the bottom isn't where the reading is.
            let shown = min(row.y + row.height, viewport) - max(row.y, 0)
            return shown > 0 && shown >= min(row.height, viewport) / 2
        }.map(\.row)
        guard !seen.isEmpty, seen != visible else { return }
        visible = seen
        changed(seen)
    }

    private func readLazily() {
        guard scroll != nil else { return }
        if isPastTheEnd { return hold() }
        if !isJumping(), !isWhereItSettled {
            settledY = nil
            readAnchor()
        }
        readVisible()
    }

    private var isWherePlaced: Bool {
        guard let placedAt, let scroll else { return false }
        return abs(scroll.contentView.bounds.minY - placedAt) < 1
    }

    private var isWhereItSettled: Bool {
        guard let settledY, let anchor, let now = frame(of: anchor.row) else { return false }
        return abs(now.y - settledY) < 1
    }

    private var viewport: CGFloat {
        guard let scroll else { return 0 }
        return scroll.contentView.bounds.height - scroll.contentView.contentInsets.top
    }

    private var shape: Shape? {
        guard let page = scroll?.documentView else { return nil }
        return Shape(page: page.frame.size, row: anchor.flatMap { marker(of: $0.row) }.map { $0.convert($0.bounds, to: page) })
    }

    private var rowWidths: [String: CGFloat] { markers.compactMapValues { $0.last?.bounds.width } }

    private func marker(of row: String) -> RowMarker.Marker? { markers[row]?.last }

    /// The drawn rows, where they are now. SwiftUI keeps one that left the screen hidden, with the
    /// frame from when it left: after a width change, it claims to be where another one is now.
    private var frames: [ReadingAnchor] { markers.keys.compactMap(frame(of:)) }

    private func frame(of row: String) -> ReadingAnchor? {
        guard let scroll, let marker = marker(of: row), marker.window != nil, marker.enclosingScrollView === scroll,
              !marker.isHiddenOrHasHiddenAncestor, marker.bounds.height > 0 else { return nil }
        let clip = scroll.contentView
        let frame = marker.convert(marker.bounds, to: clip)
        return ReadingAnchor(row: row, y: frame.minY - clip.bounds.minY - clip.contentInsets.top, height: frame.height)
    }

    /// The lazy stack stopped past the end of the content, with a blank column. The scroll view's
    /// rubber banding doesn't go that far.
    private var isPastTheEnd: Bool {
        guard let scroll, let page = scroll.documentView else { return false }
        let clip = scroll.contentView
        return page.frame.height > 0 && clip.bounds.minY + clip.contentInsets.top > page.frame.height - 64
    }

    // MARK: - Holding

    /// The font, the language or the column changed: the page stays on the row it was on.
    public func resized() {
        changes += 1
        bring == nil ? waitForQuiet() : hold()
    }

    /// Reopens the page on the row where the reading stopped, with today's column and text.
    func resume(at saved: ReadingAnchor) {
        anchor = saved
        // The text may have changed since then: for what had already partly gone by, the same
        // fraction applies.
        anchorLook = nil
        isFresh = false
        known = nil
        settledY = nil
        bring == nil ? schedule() : hold()
    }

    /// In the column that draws everything: if the rows moved, the page moves as far as the top one did.
    private func keep() {
        guard !isJumping(), let now = shape, now != known else { return }
        guard let anchor, frame(of: anchor.row) != nil else { return readAnchor() }
        let look = marker(of: anchor.row)?.look, isReflow = rowWidths != widths
        // The page is the same size and the text is the same: the row didn't move, only its frame was stale.
        if isFresh, now.page == known?.page, look == anchorLook { return readAnchor() }
        isFresh = false
        move(to: anchor, isSameText: look == anchorLook)
        known = shape
        if isReflow { waitForQuiet() }
    }

    /// The place doesn't depend on this, which only tells when the page stopped changing.
    private func waitForQuiet() {
        holding?.cancel()
        holding = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled, let self else { return }
            holding = nil
            widths = rowWidths
            settled()
        }
    }

    /// In the lazy stack: puts the row back at the height it was at, measuring again until the page
    /// stops changing.
    private func hold() {
        guard holding == nil, anchor != nil else { return }
        holding = Task { @MainActor [weak self] in
            var still = 0, changes: Int?
            for _ in 0..<80 where still < 8 {
                try? await Task.sleep(for: .milliseconds(still == 0 ? 16 : 50))
                guard !Task.isCancelled, let self, !isJumping() else { break }
                // Another change midway, such as the panel opening or another ⌘+: the place is the same.
                if changes != self.changes { changes = self.changes; still = 0 }
                still = bringBack() ? still + 1 : 0
            }
            guard !Task.isCancelled, let self else { return }
            holding = nil
            if !isJumping() { settledY = anchor.flatMap { self.frame(of: $0.row)?.y } }
            settled()
            schedule()
        }
    }

    private func bringBack() -> Bool {
        guard let anchor else { return true }
        // Past the end, a row's frame doesn't count.
        guard !isPastTheEnd, frame(of: anchor.row) != nil else {
            bring?(anchor.row)
            return false
        }
        return move(to: anchor, isSameText: false)
    }

    /// Whether the row is already where it was. If not, moves the rest of the way.
    @discardableResult private func move(to anchor: ReadingAnchor, isSameText: Bool) -> Bool {
        guard let scroll, let page = scroll.documentView, let now = frame(of: anchor.row) else { return true }
        // For what is taller than the screen and had partly gone by, the same fraction applies; for
        // a figure that grew in place, the same distance.
        let wanted: CGFloat = anchor.y >= 0 ? min(anchor.y, viewport / 2)
            : isSameText ? max(anchor.y, 1 - now.height) : anchor.y * now.height / anchor.height
        let clip = scroll.contentView
        let top = -clip.contentInsets.top, end = max(top, page.frame.height - clip.bounds.height)
        let target = min(max(clip.bounds.minY + now.y - wanted, top), end)
        placedAt = target
        guard abs(target - clip.bounds.minY) >= 1 else { return true }
        isMoving = true
        clip.scroll(to: NSPoint(x: clip.bounds.minX, y: target))
        scroll.reflectScrolledClipView(clip)
        isMoving = false
        return false
    }

    /// The jump stopped on this row: until it finishes, any height change above it is subtracted
    /// before the frame is drawn. Near the end of the page the row doesn't reach the top, and then
    /// the jump is what carries it.
    public func pin(_ row: String) {
        pinned = frame(of: row).flatMap { $0.y < viewport / 2 ? $0 : nil }
    }

    /// The row is drawn at the top of the page. The `NSView` answers: SwiftUI's measurement already
    /// says it has arrived while the rows above are still going to grow.
    public func isAtTop(_ row: String) -> Bool {
        frame(of: row).map { abs($0.y) < 3 } ?? false
    }

    /// The pinned row is on screen, and the page doesn't depend on the jump's scrolling.
    public var isPinned: Bool { pinned.map { frame(of: $0.row) != nil } ?? false }

    /// The learner started scrolling, or is about to jump: the page is theirs.
    public func release() {
        settledY = nil
        pinned = nil
        guard bring != nil else { return }
        holding?.cancel()
        holding = nil
    }
}

/// A row's marker: draws nothing, takes no clicks and doesn't show up for accessibility.
public struct RowMarker: NSViewRepresentable {
    let row: String
    let place: PagePlace

    public init(row: String, place: PagePlace) {
        self.row = row
        self.place = place
    }

    /// What makes the row's text wrap differently.
    struct Look: Equatable {
        var width: CGFloat
        var scale: CGFloat
        var language: AppLanguage
    }

    public func makeNSView(context: Context) -> Marker { Marker(row: row, place: place) }
    public func updateNSView(_ view: Marker, context: Context) {
        view.scale = context.environment.textScale
        view.language = context.environment.appLanguage
        place.updated(view)
    }

    public final class Marker: NSView {
        public let row: String
        private weak var place: PagePlace?
        fileprivate var scale: CGFloat = 1
        fileprivate var language = AppLanguage.en
        fileprivate var look: Look { Look(width: bounds.width, scale: scale, language: language) }

        init(row: String, place: PagePlace) {
            self.row = row
            self.place = place
            super.init(frame: .zero)
            setAccessibilityElement(false)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

        override public func hitTest(_ point: NSPoint) -> NSView? { nil }

        override public func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window == nil { place?.remove(self) } else { place?.add(self) }
        }

        override public func layout() {
            super.layout()
            place?.laidOut()
        }
    }
}

extension EnvironmentValues {
    /// Who holds the open reading page, set by `tracksReading`.
    @Entry var pagePlace: PagePlace?
    /// The page segment a `MarkdownText` is in: each of its blocks is a row. Outside a reading, `nil`.
    @Entry var pageSegment: String?
}

public extension View {
    /// A row of the reading page: a block that isn't prose, the header, the footer.
    func pageRow(_ id: String) -> some View { modifier(PageRow(id: id)) }

    /// A prose segment of the reading page, in which each paragraph is a row.
    func pageSegment(_ id: String) -> some View { environment(\.pageSegment, id) }
}

private struct PageRow: ViewModifier {
    @Environment(\.pagePlace) private var place
    let id: String

    func body(content: Content) -> some View {
        content.background { if let place { RowMarker(row: id, place: place) } }
    }
}

/// A block of `MarkdownText`: it is only a row inside a segment of the reading page.
struct SegmentRow: ViewModifier {
    @Environment(\.pagePlace) private var place
    @Environment(\.pageSegment) private var segment
    let index: Int

    func body(content: Content) -> some View {
        content.background { if let place, let segment { RowMarker(row: "\(segment)/\(index)", place: place) } }
    }
}
